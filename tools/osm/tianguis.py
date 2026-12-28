"""Put the real tianguis of Nezahualcoyotl on the streets of the game.

tianguis.json has the list of the municipality: which day, on which street, from where to
where. This finds those streets in roads.bin (from OpenStreetMap) and writes the pieces of
street that each tianguis covers. Run it after graph.py.

    python3 tools/osm/tianguis.py
"""
import collections
import heapq
import json
import pathlib
import re
import unicodedata

import numpy as np

from graph import read_chunk
from project import Projection

HERE = pathlib.Path(__file__).parent
WORLD = HERE.parent.parent / "game/data/world/neza"
REPORT = HERE.parent.parent / "docs/tianguis.md"
REACH = 1400.0  # how far from the point of the list a street may be
LONGEST = 2300.0  # of one stretch, in meters
SHORT_WORDS = {"av", "avenida", "calle", "de", "del", "la", "las", "los", "el", "y", "calz", "calzada", "general", "gral", "dr", "doctor",
               "ing", "ingeniero", "licenciado", "lic", "presidente", "privada", "cerrada", "boulevard", "blvd", "lago", "laguna", "adolfo", "eje"}
NUMBERS = {"primera": "1", "segunda": "2", "tercera": "3", "cuarta": "4", "quinta": "5", "sexta": "6", "septima": "7", "octava": "8",
           "uno": "1", "dos": "2", "tres": "3", "cuatro": "4", "cinco": "5", "seis": "6", "siete": "7", "ocho": "8", "nueve": "9",
           "diez": "10", "once": "11", "doce": "12", "trece": "13", "catorce": "14", "quince": "15", "dieciseis": "16", "diecisiete": "17",
           "dieciocho": "18", "diecinueve": "19", "veinte": "20", "veintiuno": "21", "veintidos": "22", "veintitres": "23", "veinticuatro": "24"}
DAYS = ["domingo", "lunes", "martes", "miércoles", "jueves", "viernes", "sábado"]


def words(name):
    text = "".join(c for c in unicodedata.normalize("NFD", name.lower()) if not unicodedata.combining(c))
    text = re.sub(r"(\d+)\s?(a|ta|da|ra|ma|va)\b\.?", r"\1", text)
    out = [NUMBERS.get(word, word) for word in re.findall(r"[a-z0-9]+", text)]
    return frozenset(word for word in out if word not in SHORT_WORDS)


class Streets:
    def __init__(self):
        header, layers = read_chunk(WORLD / "roads.bin")
        self.names = header["names"]
        self.words = [words(name) for name in self.names]
        self.points = layers["points"]
        self.nodes = layers["nodes"][:, :2]
        self.edges = layers["edges"]
        self.lines = [self.points[int(e[2]):int(e[2] + e[3])] for e in self.edges]
        self.middle = np.array([line[len(line) // 2] for line in self.lines])
        self.length = [float(np.hypot(*np.diff(line, axis=0).T).sum()) for line in self.lines]

    def called(self, name, at, reach=REACH):
        """Edges of the streets with this name near a place."""
        wanted = words(name)
        near = np.hypot(*(self.middle - at).T) < reach
        found = [i for i in np.flatnonzero(near) if self.edges[i][8] >= 0 and wanted <= self.words[int(self.edges[i][8])]]
        # "Calle 7" must not find "7 de Noviembre" when there is a street that is called only "7".
        exact = [i for i in found if self.words[int(self.edges[i][8])] == wanted]
        return exact or found

    def corners(self, edges, name, at):
        """Crossings of these edges with the street of that name. A divided avenue has two."""
        other = {int(n) for i in self.called(name.lstrip("~"), at, 3000.0 if name[0] == "~" else REACH) for n in self.edges[i][:2]}
        mine = {int(n) for i in edges for n in self.edges[i][:2]}
        if name[0] == "~" and other:
            spots = self.nodes[list(other)]
            away = {n: np.hypot(*(spots - self.nodes[n]).T).min() for n in mine if np.hypot(*(self.nodes[n] - at)) < 1100.0}
            return {min(away, key=away.get)} if away else set()
        direct = mine & other
        if direct or not other:
            return direct
        # The street may end a few meters before the other one.
        spots = self.nodes[list(other)]
        return {n for n in mine if np.hypot(*(spots - self.nodes[n]).T).min() < 32.0}

    def stretch(self, name, start, end, at):
        edges = self.called(name, at)
        if not edges:
            return None, "no street " + name
        ways = collections.defaultdict(list)
        for i in edges:
            a, b = int(self.edges[i][0]), int(self.edges[i][1])
            ways[a].append((b, i))
            ways[b].append((a, i))
        first, last = self.corners(edges, start, at), self.corners(edges, end, at)
        if not first or not last:
            return None, "%s: no corner with %s" % (name, start if not first else end)
        best = None
        for begin in first:
            cost, came, todo = {begin: 0.0}, {}, [(0.0, begin)]
            while todo:
                far, node = heapq.heappop(todo)
                if far > cost[node]:
                    continue
                for other, i in ways[node]:
                    total = far + self.length[i]
                    if total < cost.get(other, 1e9):
                        cost[other], came[other] = total, (node, i)
                        heapq.heappush(todo, (total, other))
            for finish in last & cost.keys():
                if finish == begin or cost[finish] < 40.0:
                    continue
                path, node = [], finish
                while node != begin:
                    node, i = came[node]
                    path.append(int(i))
                middle = self.middle[path].mean(axis=0)
                score = cost[finish] + 0.6 * float(np.hypot(*(middle - at)))
                if best is None or score < best[0]:
                    best = (score, path[::-1], cost[finish])
        if best is None:
            return None, "%s: %s and %s are not connected along it" % (name, start, end)
        if best[2] > LONGEST:
            return None, "%s: %.0f m is too long to be right" % (name, best[2])
        return best[1], ""


def main():
    data = json.loads((HERE / "tianguis.json").read_text())
    streets = Streets()
    project = Projection(19.400065, -99.028793)
    out, missing, rows = [], [], []
    for number, day, name, lat, lon, stretches in data["tianguis"]:
        at = np.array(project.to_local(lat, lon))
        edges, used = [], []
        for street, start, end in stretches:
            found, problem = streets.stretch(street, start, end, at)
            if found is None:
                missing.append((number, DAYS[day], name, problem))
                continue
            edges += [i for i in found if i not in edges]
            used.append(streets.names[int(streets.edges[found[0]][8])])
        if not edges:
            rows.append((number, DAYS[day], name, "not placed", 0))
            continue
        middle = streets.middle[edges]
        center = middle[np.hypot(*(middle - middle.mean(axis=0)).T).argmin()]
        long = sum(streets.length[i] for i in edges)
        out.append({"name": name, "day": day, "x": round(float(center[0]), 1), "z": round(float(center[1]), 1), "edges": edges})
        rows.append((number, DAYS[day], name, ", ".join(dict.fromkeys(used)), round(long)))
    (WORLD / "tianguis.json").write_text(json.dumps(
        {"source": data["source"], "tianguis": out}, ensure_ascii=False, separators=(",", ":")) + "\n")
    text = ["# Tianguis on the map", "", "Written by `tools/osm/tianguis.py`. Days and streets: " + data["source"], "",
            "%d of %d are in the game. The positions come from matching the street names with OpenStreetMap." % (len(out), len(rows)), "",
            "| No. | Day | Name | Streets in the game | Meters |", "|---|---|---|---|---|"]
    text += ["| %d | %s | %s | %s | %d |" % row for row in rows]
    text += ["", "## Stretches that were not found", "", "The game leaves these out. Please check the street names if you know the place.", ""]
    text += ["- No. %d, %s, %s: %s" % row for row in missing]
    REPORT.write_text("\n".join(text) + "\n")
    print(len(out), "of", len(rows), "placed;", len(missing), "stretches missing")
    for row in missing:
        print("  ", *row)
    print([(r[0], r[4]) for r in rows])


if __name__ == "__main__":
    main()
