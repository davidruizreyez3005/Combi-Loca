"""Which colonia is where, from the addresses in INEGI's business directory.

OpenStreetMap has no colonias in the southern half of Nezahualcoyotl. The DENUE
(INEGI, 11/2026) gives the colonia of about 55,000 addresses. Every cell of a grid
takes the name that most of the addresses around it use. The directory was written
down by many people, so NAMES says which spellings are the same colonia.

    python3 tools/osm/colonias.py
"""
import collections
import csv
import gzip
import json
import math
import pathlib
import re
import unicodedata

import numpy as np
from scipy.ndimage import label
from scipy.spatial import cKDTree
from shapely.geometry import Point, Polygon
from shapely.prepared import prep

from project import Projection

HERE = pathlib.Path(__file__).parent
WORLD = HERE.parent.parent / "game/data/world/neza"
CELL = 25.0
NEAREST = 11  # addresses that vote
REACH = 170.0  # a cell with no address this near has no colonia
SMALLEST = 40  # cells; a smaller island joins the colonia around it

# Name shown in the game: the spellings that mean it (after clean()).
NAMES = {
    "Benito Juárez": r"B[EO][NB]ITO( JUAREZ( LA AURORA)?)?",
    "El Sol": r"(EL )?SOL",
    "La Perla": r"(LA )?PERLA",
    "Evolución": r"EVOLUCION",
    "Ampliación Evolución": r"AMPLIACION EVOLUCION",
    "Agua Azul": r"AGUA AZUL",
    "Pirules": r"(AGUA AZUL )?PIRULES( 1| AGUA AZUL)?",
    "Esperanza": r"(LA )?ESPERANZA",
    "Juárez Pantitlán": r"JUAREZ PANTITLAN",
    "Reforma": r"REFORMA",
    "Maravillas": r"(LAS )?MARAVILLAS",
    "Estado de México": r"ESTADO DE MEXICO",
    "Metropolitana 1a Sección": r"METROPOLITAN[AO] 1|1 METROPOLITANA",
    "Metropolitana 2a Sección": r"METROPOLITAN[AO] 2( SECC)?|2 METROPOLITANA",
    "Metropolitana 3a Sección": r"METROPOLITAN[AO] 3|(3|TERCER) METROPOLITANA",
    "José Vicente Villada": r"((GENERAL|GRAL) )?(JOSE )?VI[CV]ENTE (V|F)I ?LLADA",
    "Ampliación Vicente Villada": r"AMPLIACION (JOSE )?VICENTE VILLADA",
    "Campestre Guadalupana": r"CAMPESTRE GUADALUPANA",
    "Bosques de Aragón": r"BOSQUES( DE (ARAGON|AFRICA|ARGELIA))?|TANGER",
    "Valle de Aragón 1a Sección": r"VALLE DE ARAGON 1",
    "Valle de Aragón 2a Sección": r"VALLE DE ARAGON 2",
    "Las Águilas": r"LAS AGUILAS",
    "Ampliación Las Águilas": r"AMPLIACION LAS AGUILA[SR]",
    "Ciudad Lago": r"C[IU]+DAD LAGO",
    "Ampliación Ciudad Lago": r"AMPLIACION CIUDAD LAGO",
    "Loma Bonita": r"LOMA BONITA",
    "Plazas de Aragón": r"PLAZAS DE ARAGON|HACIENDAS? .*",
    "Raúl Romero": r"RAUL ROMERO",
    "Las Fuentes": r"LAS FUENTES|(AMPLIACION )?(RAUL )?ROMERO( LAS)? FUENTES",
    "Las Flores": r"(TAMAULIPAS )?(LAS )?FLORES",
    "El Palmar": r"(TAMAULIPAS )?(EL )?PALMAR",
    "Las Virgencitas": r"(TAMAULIPAS )?(LAS )?VIRGENCITAS?",
    "Tamaulipas": r"TAMAULIPAS",
    "Las Palmas": r"(LAS )?PALMAS",
    "Impulsora Popular Avícola": r"(LA )?IMPULSORA( POPULAR( AVICOLA)?)?",
    "Las Antenas": r"(LAS )?ANTENAS( IMPULSORA)?",
    "México 1a Sección": r"MEXICO 1|1 MEXICO",
    "México 2a Sección": r"MEXICO 2|2 MEXICO",
    "Vergel de Guadalupe": r"VERGEL DE GUADALUPE",
    "Jardines de Guadalupe": r"JARDINES DE GUADALUPE",
    "Prados de Aragón": r"PRADOS DE ARAGON",
    "Joyas de Aragón": r"JOYAS DE ARAGON",
    "Las Armas": r"LAS ARMAS",
    "Lázaro Cárdenas": r"LAZARO CARDENAS",
    "Manantiales": r"(LOS )?MANANTIALES",
    "Atlacomulco": r"ATLACOMULCO",
    "Pavón": r"PAVON",
    "San Lorenzo": r"SAN LORENZO",
    "Porfirio Díaz": r"PORFIRIO DIAZ",
    "Porvenir": r"(EL )?PORVENIR",
    "Los Olivos": r"LOS OLIVOS",
    "Nezahualcóyotl": r"NEZAHUALCOYOTL",
    "Rey Neza": r"REY NEZA(HUALCOYOTL)?",
    "Ciudad Jardín": r"(CIUDAD )?JARDIN( BICENTENARIO)?",
    "Nueva Santa Martha": r"NUEVA SANTA MARTHA",
    "Central": r"CENTRA[LN]",
    "El Barco": r"EL BARCO",
    "Constitución de 1857": r"CONSTITUCION DE 1857",
    "Modelo": r"MODELO",
    "Los Volcanes": r"LOS VOLCANES",
    "Jesús Romero": r"JESUS ROMERO",
    "Izcalli Nezahualcóyotl": r"IZCALLI NEZAHUALCOYOTL",
}


def clean(name):
    text = "".join(c for c in unicodedata.normalize("NFD", name.upper()) if not unicodedata.combining(c))
    text = re.sub(r"[^A-Z0-9]+", " ", text).strip()
    text = re.sub(r"\b(1 ?(RA|ERA|A)|PRIMERA)\b", "1", text)
    text = re.sub(r"\b(2 ?(DA|A)|SEGUNDA)\b", "2", text)
    text = re.sub(r"\b(3 ?(RA|A)|TERCERA)\b", "3", text)
    return re.sub(r" SECC?ION\b", "", text)


def slug(name):
    return clean(name).lower().replace(" ", "_")


def main():
    names = list(NAMES)
    patterns = [re.compile(pattern) for pattern in NAMES.values()]
    project = Projection(19.400065, -99.028793)
    seen, unknown, counts = set(), collections.Counter(), collections.Counter()
    known = {}
    with gzip.open(HERE / "extracts/denue_colonias.csv.gz", "rt") as file:
        for row in csv.DictReader(file):
            text = clean(row["colonia"])
            if text not in known:
                known[text] = next((i for i, pattern in enumerate(patterns) if pattern.fullmatch(text)), -1)
            which = known[text]
            if which < 0:
                unknown[text] += 1
                continue
            x, z = project.to_local(float(row["lat"]), float(row["lon"]))
            counts[which] += 1
            # A market with 200 stalls has one vote, not 200.
            seen.add((round(x / 12), round(z / 12), which))
    seen = np.array(sorted(seen))
    points, votes = seen[:, :2] * 12.0, seen[:, 2]

    rings = json.loads((WORLD / "overview.json").read_text())["border"]
    border = Polygon(max(rings, key=len)) if isinstance(rings[0][0], list) \
        else max((Polygon(np.array(ring).reshape(-1, 2)) for ring in rings), key=lambda shape: shape.area)
    left, top, right, bottom = border.bounds
    x0, z0 = math.floor(left / CELL) * CELL, math.floor(top / CELL) * CELL
    wide, high = math.ceil((right - x0) / CELL), math.ceil((bottom - z0) / CELL)
    inside = prep(border)
    grid = np.full((high, wide), -1, int)
    centers = [(row, column) for row in range(high) for column in range(wide)
               if inside.contains(Point(x0 + (column + 0.5) * CELL, z0 + (row + 0.5) * CELL))]
    where = np.array([(x0 + (column + 0.5) * CELL, z0 + (row + 0.5) * CELL) for row, column in centers])
    distance, index = cKDTree(points).query(where, k=NEAREST)
    within = np.zeros((high, wide), bool)
    for (row, column), far, near in zip(centers, distance, index):
        within[row, column] = True
        if far[0] > REACH:
            continue
        score = collections.defaultdict(float)
        for d, i in zip(far, near):
            score[votes[i]] += 1.0 / (d + 25.0)
        grid[row, column] = max(score, key=score.get)

    # Two rounds of "do as the neighbors", then the islands go.
    for _ in range(3):
        old = grid.copy()
        for row, column in centers:
            if old[row, column] < 0:
                continue
            around = old[max(row - 1, 0):row + 2, max(column - 1, 0):column + 2].ravel()
            around = around[around >= 0]
            best = np.bincount(around)
            if best.max() >= 5:
                grid[row, column] = best.argmax()
    for _ in range(3):
        for which in range(len(names)):
            parts, many = label(grid == which)
            sizes = np.bincount(parts.ravel())
            for part in range(1, many + 1):
                if sizes[part] >= SMALLEST and (sizes[part] >= 0.25 * sizes[1:].max()):
                    continue
                cells = parts == part
                ring = np.zeros_like(cells)
                ring[1:] |= cells[:-1]; ring[:-1] |= cells[1:]; ring[:, 1:] |= cells[:, :-1]; ring[:, :-1] |= cells[:, 1:]
                around = grid[ring & ~cells]
                around = around[around >= 0]
                grid[cells] = np.bincount(around).argmax() if len(around) else -1

    listed, order = [], {}
    for which, name in enumerate(names):
        cells = np.argwhere(grid == which)
        if len(cells) < SMALLEST:
            print("  too small, left out:", name, len(cells), "cells,", counts[which], "addresses")
            grid[grid == which] = -1
            continue
        # The label goes to the point with the most colonia around it.
        tree = cKDTree(np.argwhere(grid != which))
        deep = tree.query(cells)[0]
        row, column = cells[deep.argmax()]
        order[which] = len(listed)
        listed.append({"id": slug(name), "name": name, "x": round(x0 + (column + 0.5) * CELL), "z": round(z0 + (row + 0.5) * CELL),
                       "hectares": round(len(cells) * CELL * CELL / 10000), "addresses": counts[which]})
    runs = []
    for row in grid:
        line, last, length = [], None, 0
        for value in [order.get(v, -1) for v in row] + [None]:
            if value != last and length:
                line += [length, last]
                length = 0
            last, length = value, length + 1
        runs.append(line)
    out = {"source": "Fuente: INEGI, DENUE 11/2026. Colonia areas computed by this project, not by INEGI.",
           "cell": CELL, "x": x0, "z": z0, "wide": wide, "high": high, "colonias": listed, "rows": runs}
    (WORLD / "colonias.json").write_text(json.dumps(out, ensure_ascii=False, separators=(",", ":")) + "\n")
    print(len(listed), "colonias,", round(100 * (grid >= 0).sum() / within.sum()), "% of the municipality has one")
    print("not used:", sum(unknown.values()), "addresses:", unknown.most_common(40))
    return grid, listed


if __name__ == "__main__":
    main()
