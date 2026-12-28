#!/usr/bin/env python3
"""Write the street network of the game: roads.bin, next to the map chunks.

Traffic follows it and the fare loop measures routes on it. Streets, directions, lanes and
traffic lights are from OpenStreetMap. Passengers wait at generated places on real sidewalks.
Run it after bake.py, with the same options; it reads the finished chunks.

Example:
  python3 tools/osm/graph.py --extract tools/osm/extracts/neza.osm.gz \
      --relation 5606086 --lat 19.400065 --lon -99.028793 \
      --out game/data/world/neza --report docs/map_report.md

Data: (c) OpenStreetMap contributors, Open Database License 1.0.
"""
import argparse
import json
import math
import random
import struct
import zlib
from collections import defaultdict
from pathlib import Path

import numpy as np
from shapely import STRtree
from shapely.geometry import LineString, Point
from shapely.prepared import prep

from bake import CHUNK, MAGIC, VERSION, Baker, Near

# In the order of RoadGraph.Kind in the game.
KINDS = {"motorway": 0, "trunk": 0, "motorway_link": 1, "trunk_link": 1, "primary": 2, "primary_link": 1, "secondary": 3,
         "secondary_link": 1, "tertiary": 4, "tertiary_link": 1, "unclassified": 5, "residential": 5, "living_street": 6}
FAST, LINK = 0, 1
CLOSED = ("private", "no")
FIRST_PARODY = 23
STOP_EVERY = 95.0
MARK = "## The street network"


def read_chunk(path):
    """Header and layers of a chunk, with positions in map meters."""
    data = path.read_bytes()
    size = struct.unpack("<II", data[4:12])[1]
    payload = zlib.decompress(data[12:])
    assert len(payload) == size, path
    length = struct.unpack("<I", payload[:4])[0]
    header, blob = json.loads(payload[4:4 + length]), payload[4 + length:]
    layers = {}
    for name, (start, count, width) in header["layers"].items():
        layers[name] = np.frombuffer(blob[start:start + count], "<f4").reshape(-1, width).astype(float)
    return header, layers


class Graph:
    def __init__(self, args):
        self.args = args
        self.baker = Baker(args)
        self.rng = random.Random(57057)
        self.names, self.name_index = [], {}
        self.split_roads()
        self.keep_connected()
        self.read_chunks()
        self.make_stops()
        self.make_places()

    def name(self, text):
        if text not in self.name_index:
            self.name_index[text] = len(self.names)
            self.names.append(text)
        return self.name_index[text]

    def split_roads(self):
        """One edge per piece of street between two crossings."""
        baker, drivable = self.baker, prep(self.baker.area.buffer(-2))
        used = [r for r in baker.roads if r["kind"] in KINDS and r["tags"].get("access") not in CLOSED]
        meet = defaultdict(int)
        for road in used:
            for i, ref in enumerate(road["refs"]):
                meet[ref] += 1 if i in (0, len(road["refs"]) - 1) else 2
        self.edges = []
        for road in used:
            refs, start = road["refs"], 0
            for i in range(1, len(refs)):
                last = i == len(refs) - 1
                if not last and meet[refs[i]] < 3:
                    continue
                piece = refs[start:i + 1]
                start = i
                line = LineString([baker.nodes[r] for r in piece])
                # A loop needs a crossing in the middle, or it would start and end at the same place.
                if piece[0] == piece[-1] and len(piece) > 3:
                    middle = len(piece) // 2
                    self.add_edge(road, piece[:middle + 1], drivable)
                    self.add_edge(road, piece[middle:], drivable)
                elif line.length > 0.5 and piece[0] != piece[-1]:
                    self.add_edge(road, piece, drivable)

    def add_edge(self, road, refs, drivable):
        line = LineString([self.baker.nodes[r] for r in refs])
        if not drivable.contains(line):
            return
        tags = road["tags"]
        lanes = int(tags["lanes"]) if tags.get("lanes", "").isdigit() else 0
        one_way = tags.get("oneway") in ("yes", "true", "1") or tags.get("junction") == "roundabout"
        # As many lanes as fit. Streets of the barrio are one shared lane between parked cars.
        fit = max(1, int((road["width"] + 0.4) / 3.0))
        if one_way:
            ahead, back = min(lanes or fit, fit), 0
        elif road["width"] < 7.4 or KINDS[road["kind"]] >= 5:
            ahead, back = 1, 1
        else:
            ahead = back = max(1, min(lanes or fit, fit) // 2)
        self.edges.append({"a": refs[0], "b": refs[-1], "line": line.simplify(0.25), "ahead": ahead, "back": back,
                           "kind": KINDS[road["kind"]], "width": road["width"], "name": tags.get("name", "")})

    def keep_connected(self):
        """Only streets from which you can reach every other street, and come back."""
        out, into = defaultdict(list), defaultdict(list)
        for i, edge in enumerate(self.edges):
            out[edge["a"]].append(edge["b"])
            into[edge["b"]].append(edge["a"])
            if edge["back"]:
                out[edge["b"]].append(edge["a"])
                into[edge["a"]].append(edge["b"])

        def reach(start, links):
            seen, todo = {start}, [start]
            while todo:
                for other in links[todo.pop()]:
                    if other not in seen:
                        seen.add(other)
                        todo.append(other)
            return seen

        # The north and the south join only through a real street outside the municipality, an annex in styles.json.
        self.part, tried = {}, set()
        for edge in sorted(self.edges, key=lambda e: (e["kind"] != 3, e["line"].distance(Point(0, 0)))):
            start = edge["a"]
            if start in tried or edge["kind"] != 3:
                continue
            found = reach(start, out) & reach(start, into)
            tried |= found
            if len(found) > 500:
                self.part.update(dict.fromkeys(found, len(set(self.part.values()))))
        keep = self.part
        before = sum(e["line"].length for e in self.edges)
        self.edges = [e for e in self.edges if keep.get(e["a"], -1) == keep.get(e["b"], -2)]
        self.lost = before - sum(e["line"].length for e in self.edges)
        refs = sorted({ref for e in self.edges for ref in (e["a"], e["b"])}, key=int)
        self.node_index = {ref: i for i, ref in enumerate(refs)}
        self.find_lights(refs)
        self.nodes = [(*self.baker.nodes[ref], float(ref in self.lights), float(self.part[ref])) for ref in refs]
        self.near = Near(self.edges, lambda e: e["line"])
        # Every carriageway is real asphalt, also those the graph leaves out.
        self.asphalt = Near(self.baker.roads, lambda r: r["line"])

    def find_lights(self, refs):
        """The map often draws a light a few meters before its crossing."""
        ways = defaultdict(int)
        for edge in self.edges:
            ways[edge["a"]] += 1
            ways[edge["b"]] += 1
        crossings = [r for r in refs if ways[r] >= 3]
        tree = STRtree([Point(self.baker.nodes[r]) for r in crossings])
        self.lights = set()
        for ref, tags in self.baker.node_tags.items():
            if tags.get("highway") == "traffic_signals":
                for i in tree.query(Point(self.baker.nodes[ref]).buffer(24), predicate="contains"):
                    self.lights.add(crossings[i])

    def read_chunks(self):
        """Everything that stands on the sidewalks, and the signs of the businesses."""
        solid, self.signs = [], []
        for path in sorted(self.args.out.glob("chunk_*.bin")):
            i, j = (int(v) * CHUNK for v in path.stem.split("_")[1:])
            header, layers = read_chunk(path)
            for name in ("poles", "signals", "trees", "people"):
                solid += [Point(r[0] + i, r[1] + j).buffer(0.55) for r in layers.get(name, ())]
            solid += [Point(s[0] + i, s[1] + j).buffer(0.5) for s in header["signs"]]
            for r in layers.get("props", ()):
                solid.append(Point(r[0] + i, r[1] + j).buffer(max(r[5], r[6]) / 2 + 0.3))
            for name in ("collision", "fence", "bars", "sides", "plots", "bardas"):
                solid += [LineString([(r[0] + i, r[1] + j), (r[2] + i, r[3] + j)]).buffer(0.45) for r in layers.get(name, ())]
            for r in layers.get("lots", ()):
                # A lot is its front and what is behind it.
                x, z, turn, width, depth = r[:5]
                right, behind = (math.cos(turn), -math.sin(turn)), (-math.sin(turn), -math.cos(turn))
                corners = [(x + i + right[0] * u + behind[0] * v, z + j + right[1] * u + behind[1] * v)
                           for u, v in ((-width / 2, 0), (width / 2, 0), (width / 2, depth), (-width / 2, depth))]
                solid.append(LineString([*corners, corners[0]]).convex_hull.buffer(0.35))
            for r in layers.get("places", ()):
                if r[3] >= FIRST_PARODY:
                    self.signs.append((r[0] + i, r[1] + j, int(r[3])))
        self.solid = STRtree(solid)
        print(f"{len(solid)} things on the sidewalks, {len(self.signs)} signs")

    def sidewalk(self, edge, at, side):
        """A free place for one person at the curb, with the direction to the street, or None."""
        line, d = edge["line"], self.baker.direction(edge["line"], at)
        p, away = line.interpolate(at), edge["width"] / 2 + 1.25
        x, z = p.x - d[1] * away * side, p.y + d[0] * away * side
        spot = Point(x, z)
        if len(self.solid.query(spot, predicate="intersects")):
            return None
        if any(r["line"].distance(spot) < r["width"] / 2 + 0.6 for r in self.asphalt.around(spot, 12)):
            return None
        return x, z, math.atan2(-d[1] * side, d[0] * side)  # A person faces -Z, toward the street.

    def cross_street(self, edge, at):
        """The closest other street with a name, to say 'corner with'."""
        ends = [edge["a"], edge["b"]]
        if at > edge["line"].length / 2:
            ends.reverse()
        for ref in ends:
            for other in self.near.around(Point(self.baker.nodes[ref]), 1.0):
                if ref in (other["a"], other["b"]) and other["name"] not in ("", edge["name"]):
                    return other["name"]
        return ""

    def make_stops(self):
        """Where people wait for a ride, and where they get off: x, z, turn, street, cross street."""
        self.stops, marks = [], self.baker.landmarks
        clear = [m["clear"].buffer(4) for m in marks]
        for edge in self.edges:
            length = edge["line"].length
            if edge["kind"] in (FAST, LINK) or length < 44 or not edge["name"]:
                continue
            count = max(1, int(length / STOP_EVERY))
            if edge["kind"] >= 5 and self.rng.random() < 0.55:
                continue
            for i in range(count):
                side = 1 if edge["back"] == 0 else self.rng.choice((-1, 1))
                for shift in (0, 5, -5, 9, -9):
                    at = length * (i + 0.5) / count + shift
                    if not 16 < at < length - 16:
                        continue
                    found = self.sidewalk(edge, at, side)
                    if found and not any(c.contains(Point(found[:2])) for c in clear):
                        cross = self.cross_street(edge, at)
                        self.stops.append((*found, self.name(edge["name"]), self.name(cross) if cross else -1))
                        break
        print(f"{len(self.stops)} stops")

    def make_places(self):
        """Businesses, public places and landmarks: x, z, turn, street, what it is.
        A number from 0 is a sign; below 0 it is a landmark of index.json."""
        self.places = []
        wanted = [(x, z, sign - FIRST_PARODY, 45.0) for x, z, sign in self.signs]
        index = json.loads((self.args.out / "index.json").read_text())
        wanted += [(m["stop"][0], m["stop"][1], -1 - i, 40.0) for i, m in enumerate(index["landmarks"])]
        for x, z, what, reach in wanted:
            point, best = Point(x, z), None
            for edge in self.near.around(point, reach):
                away = edge["line"].distance(point)
                if edge["kind"] in (FAST, LINK) or away > reach or edge["line"].length < 30 or not edge["name"] and what >= 0:
                    continue
                if best is None or away < best[0]:
                    best = (away, edge)
            if best is None:
                if what < 0:
                    raise SystemExit(f"No street for landmark {index['landmarks'][-1 - what]['id']}")
                continue
            edge = best[1]
            line = edge["line"]
            at, d = line.project(point), None
            for shift in (0, 4, -4, 8, -8, 12, -12, 17, -17, 22, -22):
                here = min(max(at + shift, 8.0), line.length - 8.0)
                d = self.baker.direction(line, here)
                p = line.interpolate(here)
                side = 1 if (x - p.x) * -d[1] + (z - p.y) * d[0] > 0 else -1
                if edge["back"] == 0 and what < 0:
                    side = 1
                found = self.sidewalk(edge, here, side) or (self.sidewalk(edge, here, -side) if what < 0 else None)
                if found:
                    self.places.append((*found, self.name(edge["name"]) if edge["name"] else -1, what))
                    break
            else:
                if what < 0:
                    raise SystemExit(f"No sidewalk for landmark {index['landmarks'][-1 - what]['id']}")
        print(f"{len(self.places)} places of {len(wanted)}")

    def write(self):
        points, edges = [], []
        for edge in self.edges:
            line = [(round(x, 2), round(z, 2)) for x, z in edge["line"].coords]
            edges.append((self.node_index[edge["a"]], self.node_index[edge["b"]], len(points), len(line), edge["ahead"], edge["back"],
                          edge["kind"], round(edge["width"], 2), self.name(edge["name"]) if edge["name"] else -1))
            points += line
        header, blob = {"names": self.names, "signs": self.baker.place_names, "layers": {}}, b""
        for name, rows in (("nodes", self.nodes), ("edges", edges), ("points", points), ("stops", self.stops), ("places", self.places)):
            data = np.array(rows, dtype=np.float64)
            raw = np.round(data, 3).astype("<f4").tobytes()
            header["layers"][name] = [len(blob), len(raw), data.shape[1]]
            blob += raw
        text = json.dumps(header, ensure_ascii=False, separators=(",", ":")).encode()
        text += b" " * (-len(text) % 4)
        payload = struct.pack("<I", len(text)) + text + blob
        packed = MAGIC + struct.pack("<II", VERSION, len(payload)) + zlib.compress(payload, 9)
        (self.args.out / "roads.bin").write_bytes(packed)
        print(f"{len(self.nodes)} nodes, {len(edges)} edges, {len(points)} points, {len(packed) / 1024:.0f} KB")

    def write_report(self):
        length = lambda test: sum(e["line"].length for e in self.edges if test(e)) / 1000
        parts = len(set(self.part.values()))
        lines = [MARK, "", "Written by `tools/osm/graph.py`. Traffic and routes use it.", "",
                 "- One network: you can drive from any street to any other. The north and the south join on 1 km of Periférico, outside the municipality"
                 if parts == 1 else f"- {parts} separate networks",
                 f"- {len(self.edges)} pieces of street, {length(lambda e: True):.0f} km, {len(self.nodes)} crossings and ends",
                 f"- {length(lambda e: e['back'] == 0):.0f} km are one-way in the map",
                 f"- {sum(1 for n in self.nodes if n[2])} crossings have traffic lights",
                 f"- {self.lost / 1000:.0f} km are left out, because in the map you cannot get there and back. Private streets, "
                 "alleys and bus lanes are left out too. You can drive on all of them, but there is no traffic.",
                 f"- {len(self.stops)} generated places where passengers wait or get off, and {len(self.places)} at businesses, "
                 "public places and landmarks", ""]
        old = self.args.report.read_text().split(MARK)[0].rstrip()
        self.args.report.write_text(old + "\n\n" + "\n".join(lines))


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--extract", type=Path, required=True)
    parser.add_argument("--lat", type=float, required=True)
    parser.add_argument("--lon", type=float, required=True)
    parser.add_argument("--relation", type=int, required=True, help="OpenStreetMap relation of the municipality")
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--report", type=Path, required=True)
    graph = Graph(parser.parse_args())
    graph.write()
    graph.write_report()


if __name__ == "__main__":
    main()
