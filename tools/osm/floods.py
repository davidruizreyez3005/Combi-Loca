"""Put the real flood zones of Nezahualcoyotl on the streets of the game.

floods.json has the 14 zones of the city's own risk atlas: four streets around each one, the
flooded area and the depth of the water. This finds the corners of those streets in roads.bin
(from OpenStreetMap), compares the area with the one of the atlas, and writes the outline of each
zone and the streets inside it. Run it after graph.py.

    python3 tools/osm/floods.py
"""
import itertools
import json
import math
import pathlib

import numpy as np

from tianguis import Streets, WORLD, words

HERE = pathlib.Path(__file__).parent
REPORT = HERE.parent.parent / "docs/floods.md"
NEAR = 2600.0
STRETCH = 560.0  # a street may end this far before the corner


class Line:
    """Pieces of one street that lie on one straight line."""
    def __init__(self, points):
        self.at = points.mean(axis=0)
        _, _, axes = np.linalg.svd(points - self.at, full_matrices=False)
        self.way = axes[0]
        along = (points - self.at) @ self.way
        self.low, self.high = along.min(), along.max()

    def meets(self, other):
        sides = np.array([self.way, -other.way]).T
        if abs(np.linalg.det(sides)) < 0.35:
            return None
        a, b = np.linalg.solve(sides, other.at - self.at)
        for line, spot in ((self, a), (other, b)):
            if spot < line.low - STRETCH or spot > line.high + STRETCH:
                return None
        return self.at + self.way * a


def lines_of(streets, names, at):
    """The same name can be on several streets. Each one is a line."""
    out = []
    for name in names:
        wanted = words(name)
        found = {}
        for i in np.flatnonzero(np.hypot(*(streets.middle - at).T) < NEAR):
            street = int(streets.edges[i][8])
            if street >= 0 and streets.words[street] == wanted:
                found[int(i)] = streets.lines[i]
        groups = []
        for i, line in found.items():
            ends = {int(n) for n in streets.edges[i][:2]}
            touching = [g for g in groups if g[0] & ends or min(np.hypot(*(p - q)) for p in line[[0, -1]] for q in g[2]) < 45.0]
            joined = [ends, [i], [line[0], line[-1]]]
            for g in touching:
                joined = [joined[0] | g[0], joined[1] + g[1], joined[2] + g[2]]
                groups.remove(g)
            groups.append(joined)
        for _, edges, _ in groups:
            points = np.concatenate([streets.lines[i] for i in edges])
            if np.ptp(points, axis=0).max() > 40.0:
                out.append(Line(points))
        if out:
            break
    return out


def area(corners):
    x, z = np.array(corners).T
    return 0.5 * abs(np.dot(x, np.roll(z, 1)) - np.dot(z, np.roll(x, 1)))


def inside(corners, points):
    points = np.atleast_2d(points)
    out = np.zeros(len(points), bool)
    for a, b in zip(corners, np.roll(corners, -1, axis=0)):
        cross = (a[1] > points[:, 1]) != (b[1] > points[:, 1])
        with np.errstate(divide="ignore", invalid="ignore"):
            x = (b[0] - a[0]) * (points[:, 1] - a[1]) / (b[1] - a[1]) + a[0]
        out ^= cross & (points[:, 0] < x)
    return out


def by_area(sides, missing, wanted):
    """The side without a street: parallel to the opposite one, where the area is right."""
    facing = sides[[1, 0, 3, 2][missing]]
    toward = np.array([[0, -1], [0, 1], [1, 0], [-1, 0]][missing], float)
    across = np.array([-facing.way[1], facing.way[0]])
    across *= np.sign(across @ toward)
    best, least = None, 0.1
    for far in range(60, 1500, 5):
        line = Line(np.array([facing.at + facing.way * (facing.low - 1200.0), facing.at + facing.way * (facing.high + 1200.0)]) + across * far)
        corners = meeting(sides[:missing] + [line] + sides[missing + 1:])
        if corners and abs(math.log(area(corners) / wanted)) < least:
            best, least = corners, abs(math.log(area(corners) / wanted))
    return best


def meeting(sides):
    north, south, east, west = sides
    corners = [north.meets(west), north.meets(east), south.meets(east), south.meets(west)]
    return None if any(c is None for c in corners) or area(corners) < 1000.0 else corners


def outline(streets, zone, at):
    missing = zone["sides"].index(None) if None in zone["sides"] else -1
    sides = [[None] if names is None else lines_of(streets, names, at) for names in zone["sides"]]
    for names, lines in zip(zone["sides"], sides):
        if not lines:
            return None, "no street called " + " or ".join(names)
    best, least = None, 1e9
    for chosen in itertools.product(*sides):
        corners = by_area(list(chosen), missing, zone["area"]) if missing >= 0 else meeting(chosen)
        if not corners:
            continue
        off = abs(math.log(area(corners) / zone["area"]))
        # With a side placed by the area, the area says nothing: take what is closest to the colonia.
        score = float(np.hypot(*(np.mean(corners, axis=0) - at))) / 1000.0 if missing >= 0 else off
        if off < 0.75 and score < least:
            best, least = corners, score
    return (np.array(best), "") if best else (None, "the four streets do not enclose an area like the one of the atlas")


def wet(corners, line):
    """At least half of the street is inside."""
    steps = np.linspace(line[:-1], line[1:], 9).reshape(-1, 2)
    return inside(corners, steps).mean() >= 0.5


def main():
    data = json.loads((HERE / "floods.json").read_text())
    colonias = {c["id"]: c for c in json.loads((WORLD / "colonias.json").read_text())["colonias"]}
    streets = Streets()
    out, rows, missing = [], [], []
    for zone in data["zones"]:
        near = colonias[zone["near"]]
        corners, problem = outline(streets, zone, np.array([near["x"], near["z"]], float))
        if corners is None:
            missing.append((zone["number"], zone["name"], problem))
            continue
        edges = [i for i in range(len(streets.lines)) if np.hypot(*(streets.middle[i] - corners.mean(axis=0))) < 1500.0 and wet(corners, streets.lines[i])]
        size = area(corners)
        out.append({"name": zone["name"], "depth": zone["depth"], "outline": [[round(float(v)) for v in c] for c in corners],
                    "edges": edges})
        rows.append((zone["number"], zone["name"], zone["depth"] * 100, zone["area"], size, size / zone["area"] * 100, len(edges)))
    (WORLD / "floods.json").write_text(json.dumps({"source": data["source"], "zones": out}, ensure_ascii=False, separators=(",", ":")) + "\n")
    text = ["# Flood zones on the map", "", "Written by `tools/osm/floods.py`. Zones, streets, areas and depths: " + data["source"], "",
            "%d of %d are in the game. The outlines come from finding the four streets of each zone in OpenStreetMap. The area is a" % (len(out), len(data["zones"])),
            "check: when it is close to the one of the atlas, the right streets were found.", "",
            "| No. | Zone | Depth on the street | Area in the atlas, m² | Area in the game, m² | | Streets |", "|---|---|---|---|---|---|---|"]
    text += ["| %d | %s | %.0f cm | %d | %.0f | %.0f %% | %d |" % row for row in rows]
    text += ["", "## To verify", "", "In these zones the text of the atlas, its map and OpenStreetMap do not say the same.", ""]
    text += ["- No. %d, %s: %s" % (z["number"], z["name"], z["doubt"]) for z in data["zones"] if "doubt" in z]
    if missing:
        text += ["", "## Zones that were not found", "", "The game leaves these out. Please check the street names if you know the place.", ""]
        text += ["- No. %d, %s: %s" % row for row in missing]
    REPORT.write_text("\n".join(text) + "\n")
    print("\n".join(text[8:]))


if __name__ == "__main__":
    main()
