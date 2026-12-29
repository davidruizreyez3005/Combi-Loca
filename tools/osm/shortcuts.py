#!/usr/bin/env python3
"""Find the shortcuts that the neighbors can open: real private streets and walkways of Neza.

OpenStreetMap marks many "cerradas" and private streets with access=private. They are on the map
of the game, but its routes leave them out. This finds the ones that join two public streets and
save a detour, checks in the finished chunks that nothing stands in the way, and writes them to
shortcuts.json. In the game a barrier closes them until the colonia respects the player.
Run it after graph.py and colonias.py, with the options of graph.py:

    python3 tools/osm/shortcuts.py --extract tools/osm/extracts/neza.osm.gz \\
        --relation 5606086 --lat 19.400065 --lon -99.028793 --out game/data/world/neza

Data: (c) OpenStreetMap contributors, Open Database License 1.0.
"""
import argparse
import heapq
import json
import math
from collections import defaultdict
from pathlib import Path

import numpy as np
from shapely import STRtree
from shapely.geometry import LineString, Point

from bake import CHUNK, Baker
from graph import CLOSED, read_chunk

HERE = Path(__file__).parent
REPORT = HERE.parent.parent / "docs/shortcuts.md"
KINDS = ("residential", "living_street", "unclassified", "service", "tertiary")
# Walkways between the blocks. People with a cart use them, and now also the player.
WALKS = ("pedestrian", "footway", "living_street", "path")
LEAST_SAVED = 110.0
SHORTEST, LONGEST = 35.0, 650.0
# Room for the widest vehicle, and a bit more.
CLEAR = 1.55
FARTHEST = 6000.0
APART = 60.0


class Public:
    """The streets that everybody may use, from roads.bin."""

    def __init__(self, world):
        self.header, layers = read_chunk(world / "roads.bin")
        self.points, self.nodes = layers["points"], layers["nodes"][:, :2]
        self.edges = layers["edges"]
        self.lines = [LineString(self.points[int(e[2]):int(e[2] + e[3])]) for e in self.edges]
        self.tree = STRtree(self.lines)
        self.out = defaultdict(list)
        for i, e in enumerate(self.edges):
            a, b, length = int(e[0]), int(e[1]), self.lines[i].length
            if e[4] > 0:
                self.out[a].append((b, length))
            if e[5] > 0:
                self.out[b].append((a, length))

    def spot(self, at):
        point = Point(at)
        i = int(self.tree.nearest(point))
        return i, self.lines[i].project(point), self.lines[i].distance(point)

    def name(self, edge):
        street = int(self.edges[edge][8])
        return self.header["names"][street] if street >= 0 else ""

    def distances(self, start):
        """Meters from a place on a street to every crossing, by the rules of the road."""
        edge, along, _ = start
        e, length = self.edges[edge], self.lines[edge].length
        best, todo = {}, []
        if e[4] > 0:
            todo.append((length - along, int(e[1])))
        if e[5] > 0:
            todo.append((along, int(e[0])))
        heapq.heapify(todo)
        while todo:
            far, node = heapq.heappop(todo)
            if node in best or far > FARTHEST:
                continue
            best[node] = far
            for other, more in self.out[node]:
                if other not in best:
                    heapq.heappush(todo, (far + more, other))
        return best

    def between(self, start, table, goal):
        edge, along, _ = goal
        e, length = self.edges[edge], self.lines[edge].length
        far = FARTHEST
        if e[4] > 0:
            far = min(far, table.get(int(e[0]), FARTHEST) + along)
        if e[5] > 0:
            far = min(far, table.get(int(e[1]), FARTHEST) + length - along)
        if edge == start[0]:
            step = along - start[1]
            if step >= 0 and e[4] > 0 or step <= 0 and e[5] > 0:
                far = min(far, abs(step))
        return far


def solids(world):
    """Everything in the chunks that a vehicle cannot drive through."""
    out, what = [], []
    for path in sorted(world.glob("chunk_*.bin")):
        i, j = (int(v) * CHUNK for v in path.stem.split("_")[1:])
        _, layers = read_chunk(path)
        for name in ("poles", "signals", "trees"):
            out += [Point(r[0] + i, r[1] + j).buffer(0.3) for r in layers.get(name, ())]
            what += (len(out) - len(what)) * [name]
        for r in layers.get("props", ()):
            out.append(Point(r[0] + i, r[1] + j).buffer(max(r[5], r[6]) / 2))
        what += (len(out) - len(what)) * ["props"]
        for name in ("collision", "fence", "bars", "sides", "plots", "bardas"):
            out += [LineString([(r[0] + i, r[1] + j), (r[2] + i, r[3] + j)]) for r in layers.get(name, ())]
        what += (len(out) - len(what)) * ["wall"]
        for r in layers.get("lots", ()):
            x, z, turn, width, depth = r[0] + i, r[1] + j, *r[2:5]
            right, behind = (math.cos(turn), -math.sin(turn)), (-math.sin(turn), -math.cos(turn))
            out.append(LineString([(x + right[0] * u + behind[0] * v, z + right[1] * u + behind[1] * v)
                                   for u, v in ((-width / 2, 0), (width / 2, 0), (width / 2, depth), (-width / 2, depth))]).convex_hull)
        what += (len(out) - len(what)) * ["lots"]
    return STRtree(out), what


def colonia_of(data):
    grid = []
    for row in data["rows"]:
        line = []
        for many, which in zip(row[::2], row[1::2]):
            line += [which] * int(many)
        grid.append(line)

    def find(at):
        x, y = int((at[0] - data["x"]) // data["cell"]), int((at[1] - data["z"]) // data["cell"])
        return grid[y][x] if 0 <= y < len(grid) and 0 <= x < len(grid[y]) else -1
    return find


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--extract", type=Path, required=True)
    parser.add_argument("--lat", type=float, required=True)
    parser.add_argument("--lon", type=float, required=True)
    parser.add_argument("--relation", type=int, required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--report", type=Path, default=REPORT)
    args = parser.parse_args()
    baker, public = Baker(args), Public(args.out)
    colonias = json.loads((args.out / "colonias.json").read_text())
    colonia = colonia_of(colonias)
    private = [r for r in baker.roads if r["tags"].get("access") in CLOSED and r["kind"] in KINDS]
    private += [r for r in baker.paths if r["tags"].get("highway") in WALKS and r["tags"].get("footway") not in ("crossing", "sidewalk")]
    links, wide, called, kinds = defaultdict(list), {}, {}, {}
    for road in private:
        for a, b in zip(road["refs"], road["refs"][1:]):
            far = math.dist(baker.nodes[a], baker.nodes[b])
            links[a].append((b, far))
            links[b].append((a, far))
            wide[a, b] = wide[b, a] = road["width"]
            called[a, b] = called[b, a] = road["tags"].get("name", "")
            kinds[a, b] = kinds[b, a] = road["tags"]["highway"] in WALKS[:2] + WALKS[3:]
    # Where a private street touches a public one.
    spots = {}
    for ref in links:
        spot = public.spot(baker.nodes[ref])
        if spot[2] < 0.6:
            spots[ref] = spot
    print(len(private), "private streets,", len(spots), "entrances")
    found = []
    for start, spot in spots.items():
        table = None
        best, before, todo = {}, {}, [(0.0, start, None)]
        while todo:
            far, ref, last = heapq.heappop(todo)
            if ref in best or far > LONGEST:
                continue
            best[ref], before[ref] = far, last
            if ref != start and ref in spots:
                if far >= SHORTEST:
                    table = table or public.distances(spot)
                    around = public.between(spot, table, spots[ref])
                    if around - far >= LEAST_SAVED and around < FARTHEST:
                        path = [ref]
                        while before[path[-1]] is not None:
                            path.append(before[path[-1]])
                        found.append((around - far, far, path[::-1]))
                continue
            for other, more in links[ref]:
                heapq.heappush(todo, (far + more, other, ref))
    print(len(found), "ways through")
    # What it saves in the better direction.
    pairs = {}
    for way in sorted(found, key=lambda w: w[0]):
        pairs[min(way[2][0], way[2][-1]), max(way[2][0], way[2][-1])] = way
    ways = list(pairs.values())
    print(len(ways), "different ones")
    blocked, (tree, what) = defaultdict(int), solids(args.out)
    out, used = [], []
    for saved, far, path in sorted(ways, key=lambda w: -w[0]):
        line = LineString([baker.nodes[r] for r in path])
        if any(line.distance(other) < APART for other in used):
            continue
        middle = line.interpolate(0.5, normalized=True)
        where = colonia((middle.x, middle.y))
        if where < 0:
            continue
        hits = tree.query(line.simplify(0.3).buffer(CLEAR), predicate="intersects")
        if len(hits):
            blocked["+".join(sorted({what[i] for i in hits}))] += 1
            continue
        used.append(line)
        names = [called[a, b] for a, b in zip(path, path[1:]) if called[a, b]]
        name = max(set(names), key=names.count) if names else ""
        ends = [public.name(spots[path[0]][0]), public.name(spots[path[-1]][0])]
        width = min(wide[a, b] for a, b in zip(path, path[1:]))
        out.append({"colonia": where, "name": name, "ends": ends, "saved": round(saved), "width": round(width, 1), "walk": any(kinds.get((a, b)) for a, b in zip(path, path[1:])),
                    "points": [[round(v, 1) for v in p] for p in line.simplify(0.25).coords]})
    print("blocked:", dict(blocked))
    print(len(out), "left")
    (args.out / "shortcuts.json").write_text(json.dumps({"source": "OpenStreetMap contributors, ODbL 1.0", "shortcuts": out}, ensure_ascii=False, separators=(",", ":")) + "\n")
    names = [c["name"] for c in colonias["colonias"]]
    text = ["# Shortcuts of the neighbors", "", "Written by `tools/osm/shortcuts.py`. These are private streets (`access=private`) and walkways of OpenStreetMap that join",
            "two public streets. The barrier in the game is invented; the way through is not. The last number is the detour that it saves.", "",
            "| Colonia | Street | From | To | Length, m | Saves, m |", "|---|---|---|---|---|---|"]
    for way in sorted(out, key=lambda w: (names[w["colonia"]], -w["saved"])):
        text.append("| %s | %s | %s | %s | %.0f | %d |" % (names[way["colonia"]], way["name"] or "without a name", way["ends"][0] or "-", way["ends"][1] or "-",
                                                         LineString(way["points"]).length, way["saved"]))
    args.report.write_text("\n".join(text) + "\n")


if __name__ == "__main__":
    main()
