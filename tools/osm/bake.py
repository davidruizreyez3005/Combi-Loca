#!/usr/bin/env python3
"""Turn an OpenStreetMap extract into 250 m chunks for the game.

Streets, medians, parks, mapped buildings and names come from OpenStreetMap.
Houses, trees, poles, topes and potholes are generated decoration: OpenStreetMap
has very few of them here. No street is ever invented or moved.

Example:
  python3 tools/osm/bake.py --extract tools/osm/extracts/coyote.osm.gz \
      --lat 19.400065 --lon -99.028793 --chunks 3 --playable 500 \
      --out game/data/world/coyote --report docs/map_report_coyote.md

Data: (c) OpenStreetMap contributors, Open Database License 1.0.
"""
import argparse
import gzip
import json
import math
import random
import struct
import xml.etree.ElementTree as ET
import zlib
from collections import defaultdict
from pathlib import Path

import mapbox_earcut
import numpy as np
from shapely import STRtree
from shapely.affinity import translate
from shapely.geometry import LineString, MultiPoint, Point, Polygon, box
from shapely.geometry.polygon import orient
from shapely.ops import nearest_points, unary_union
from shapely.prepared import prep

from project import Projection

HERE = Path(__file__).parent
CHUNK = 250.0
MAGIC = b"NEZA"
VERSION = 1
CURB = 0.15
FLOOR = 2.75
# The same sun as game/scripts/render/toon.gd.
SUN = (-0.5, 0.74, 0.449)
WALL_HEIGHT = 9.0
FENCE_HEIGHT = 2.5
# Height of each flat layer, in meters.
# Kinds of plants, the last column of the "trees" layer.
SMALL_TREE, BIG_TREE, PALM, BUSH = range(4)
FLAT = {"walk": CURB, "grass": CURB, "path": CURB, "shadow_walk": CURB + 0.02, "shadow_road": 0.025}
# Vertical strips: bottom, top.
STRIPS = {"curb": (0.0, CURB), "fence": (CURB, FENCE_HEIGHT), "collision": (0.0, WALL_HEIGHT)}
OPEN_LAND = ("school", "kindergarten", "hospital", "marketplace")


def polygons(shape):
    """Every polygon inside any shapely result."""
    if shape.is_empty:
        return []
    if shape.geom_type == "Polygon":
        return [shape] if shape.area > 0.02 else []
    return [p for part in getattr(shape, "geoms", []) for p in polygons(part)]


def triangles(shape):
    """Flat triangles, clockwise seen from above, which Godot draws as facing up."""
    out = []
    for polygon in polygons(shape):
        rings = [np.array(r.coords)[:-1] for r in (polygon.exterior, *polygon.interiors)]
        points = np.concatenate(rings)
        index = mapbox_earcut.triangulate_float64(points, np.cumsum([len(r) for r in rings]).astype(np.uint32))
        tri = points[index].reshape(-1, 3, 2)
        a, b = tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]
        flip = a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0] < 0
        tri[flip] = tri[flip][:, ::-1]
        out.append(tri.reshape(-1, 2))
    return np.concatenate(out) if out else np.zeros((0, 2))


def ring_segments(shape, longest=60.0):
    """Outline pieces that run left to right as seen from outside the polygon."""
    for polygon in polygons(shape):
        polygon = orient(polygon, sign=-1.0)
        for ring in (polygon.exterior, *polygon.interiors):
            points = list(ring.coords)
            for a, b in zip(points, points[1:]):
                parts = max(1, math.ceil(math.dist(a, b) / longest))
                for i in range(parts):
                    yield (*(a[k] + (b[k] - a[k]) * i / parts for k in (0, 1)),
                           *(a[k] + (b[k] - a[k]) * (i + 1) / parts for k in (0, 1)))


class Baker:
    def __init__(self, args):
        self.args = args
        self.style = json.loads((HERE / "styles.json").read_text())
        self.projection = Projection(args.lat, args.lon)
        self.half = args.chunks * CHUNK
        self.region = box(-self.half, -self.half, self.half, self.half)
        self.rng = random.Random(57000)
        # chunk -> layer -> list of rows
        self.layers = defaultdict(lambda: defaultdict(list))
        self.names = defaultdict(list)
        self.signs = defaultdict(list)
        self.report = []
        self.landmarks = []
        self.read()

    # Reading -----------------------------------------------------------------

    def read(self):
        root = ET.fromstring(gzip.open(self.args.extract).read())
        tags = lambda e: {t.get("k"): t.get("v") for t in e.findall("tag")}
        self.nodes, self.node_tags = {}, {}
        for node in root.findall("node"):
            key = node.get("id")
            self.nodes[key] = self.projection.to_local(float(node.get("lat")), float(node.get("lon")))
            if found := tags(node):
                self.node_tags[key] = found
        self.roads, self.paths, self.areas = [], [], []
        use = defaultdict(int)
        for way in root.findall("way"):
            info = tags(way)
            refs = [n.get("ref") for n in way.findall("nd") if n.get("ref") in self.nodes]
            points = [self.nodes[r] for r in refs]
            if len(points) < 2:
                continue
            kind = info.get("highway")
            entry = {"id": way.get("id"), "tags": info, "refs": refs, "line": LineString(points)}
            if kind in self.style["road_width"] and info.get("area") != "yes":
                entry["kind"] = kind
                entry["width"] = self.road_width(info)
                self.roads.append(entry)
                for ref in set(refs):
                    use[ref] += 2
                use[refs[0]] -= 1
                use[refs[-1]] -= 1
            elif kind in self.style["path_width"]:
                entry["width"] = self.style["path_width"][kind]
                self.paths.append(entry)
            elif refs[0] == refs[-1] and len(points) >= 4 and kind is None:
                entry["shape"] = Polygon(points).buffer(0)
                self.areas.append(entry)
        self.fit_medians()
        # A crossing is a node where at least three road ends meet.
        self.junctions = [r for r, count in use.items() if count >= 3]

    def fit_medians(self):
        """Narrow the lanes of divided avenues, so the median keeps its real place."""
        named = [r for r in self.roads if r["tags"].get("name") and r["kind"] in ("primary", "secondary", "tertiary")]
        fitted = {}
        for road in named:
            for fraction in (0.2, 0.5, 0.8):
                p = road["line"].interpolate(fraction, normalized=True)
                d = self.direction(road["line"], fraction * road["line"].length)
                for other in named:
                    if other is road or other["tags"]["name"] != road["tags"]["name"]:
                        continue
                    gap = other["line"].distance(p)
                    e = self.direction(other["line"], other["line"].project(p))
                    if not 5.0 < gap < 40.0 or abs(d[0] * e[0] + d[1] * e[1]) < 0.95:
                        continue
                    # A strip that the map also draws as a park gets its real, wider look.
                    space = self.style["median_width"] if gap > 12 else 2.4
                    asphalt = (road["width"] + other["width"]) / 2
                    if asphalt > gap - space:
                        width = max(road["width"] * (gap - space) / asphalt, 5.4)
                        fitted[road["id"]] = min(width, fitted.get(road["id"], 99.0))
        for road in named:
            road["width"] = fitted.get(road["id"], road["width"])

    def road_width(self, info):
        if "width" in info:
            try:
                return float(info["width"].split()[0])
            except ValueError:
                pass
        kind = info["highway"]
        lane = self.style["lane_width"].get(kind)
        if lane and info.get("lanes", "").isdigit():
            return int(info["lanes"]) * lane + 0.6
        return self.style["road_width"][kind]

    # Output ------------------------------------------------------------------

    def key(self, x, z):
        inside = lambda v: min(max(math.floor(v / CHUNK), -self.args.chunks), self.args.chunks - 1)
        return inside(x), inside(z)

    def add(self, layer, x, z, row):
        self.layers[self.key(x, z)][layer].append(row)

    def add_flat(self, layer, shape):
        """Cut a shape at chunk borders and store its triangles."""
        for polygon in polygons(shape):
            west, north, east, south = polygon.bounds
            for i in range(math.floor(west / CHUNK), math.floor(east / CHUNK) + 1):
                for j in range(math.floor(north / CHUNK), math.floor(south / CHUNK) + 1):
                    if -self.args.chunks <= i < self.args.chunks and -self.args.chunks <= j < self.args.chunks:
                        part = polygon.intersection(box(i * CHUNK, j * CHUNK, (i + 1) * CHUNK, (j + 1) * CHUNK))
                        y = FLAT[layer]
                        self.layers[(i, j)][layer].extend([x, y, z] for x, z in triangles(part).tolist())

    def add_outline(self, layer, shape):
        """Store a vertical strip around a shape as triangles, with their normals."""
        low, high = STRIPS[layer]
        for x1, z1, x2, z2 in ring_segments(shape):
            x, z = (x1 + x2) / 2, (z1 + z2) / 2
            # Skip the cut at the edge of the map.
            if max(abs(x), abs(z)) < self.half - 0.05:
                corners = ((x1, low, z1), (x2, high, z2), (x2, low, z2), (x1, low, z1), (x1, high, z1), (x2, high, z2))
                for corner in corners:
                    self.add(layer, x, z, corner)
                if layer != "collision":
                    length = math.dist((x1, z1), (x2, z2)) or 1.0
                    for _ in corners:
                        self.add(layer + "_normals", x, z, (-(z2 - z1) / length, 0.0, (x2 - x1) / length))

    # Baking ------------------------------------------------------------------

    def bake(self):
        road = unary_union([r["line"].buffer(r["width"] / 2) for r in self.roads])
        # Rounded corners: grow and shrink the asphalt.
        radius = self.style["corner_radius"]
        rounded = road.buffer(radius).buffer(-radius)
        # Rounding also swallows narrow camellones, so give those back.
        lost = [p for p in polygons(rounded.difference(road)) if p.area > 25]
        self.road = rounded.difference(unary_union(lost)).buffer(0.01).simplify(0.06)
        # Slivers too thin to be a real curb become asphalt.
        slivers = [p for p in polygons(self.region.difference(self.road)) if p.buffer(-0.6).is_empty]
        self.road = unary_union([self.road, *(p.buffer(0.02) for p in slivers)])
        blocks = polygons(self.region.difference(self.road))
        parks = unary_union([a["shape"] for a in self.areas if a["tags"].get("leisure") == "park"])
        self.paths_shape = unary_union([p["line"].buffer(p["width"] / 2) for p in self.paths])
        self.buildings = [a for a in self.areas if "building" in a["tags"] and a["id"] not in self.style["landmarks"]
                          and a["shape"].intersects(self.region)]
        self.building_shape = unary_union([b["shape"] for b in self.buildings])
        self.open_land = unary_union([
            a["shape"] for a in self.areas if "building" not in a["tags"] and (
                a["tags"].get("amenity") in OPEN_LAND
                or a["tags"].get("leisure") in ("pitch", "stadium", "sports_centre"))])
        self.lots, self.walls, green, houses = [], [], [], []
        for block in blocks:
            if block.area < 6:
                green.append(block)
                continue
            is_park = block.intersection(parks).area > 0.35 * block.area
            is_median = block.buffer(-self.style["median_max_width"] / 2).is_empty and self.between_same_road(block)
            (green if is_park or is_median else houses).append(block)
        for block in green:
            self.bake_green(block)
        for block in houses:
            self.bake_block(block)
        for building in self.buildings:
            self.bake_building(building)
        self.bake_shadows(unary_union(blocks))
        self.bake_paint()
        # Where a pole can stand: just inside the curb.
        self.solid_ground = unary_union([b.buffer(-0.45) for b in blocks if b.area > 40])
        self.bake_street_things()
        self.bake_props()
        self.bake_signs()
        self.bake_landmarks()
        self.bake_edge()
        self.bake_names()
        self.write_report(blocks, green)

    def between_same_road(self, block):
        """True for the strip between the two directions of one avenue."""
        near = defaultdict(float)
        ring = block.exterior.buffer(1.0)
        for road in self.roads:
            if road["tags"].get("oneway") == "yes" or road["kind"] == "primary":
                name = road["tags"].get("name", road["id"])
                near[name] += road["line"].buffer(road["width"] / 2 + 0.5).intersection(ring).area
        return bool(near) and max(near.values()) > 0.6 * ring.area

    def bake_green(self, block):
        grass = block.buffer(-0.35)
        path = self.paths_shape.intersection(grass)
        self.add_flat("walk", block.difference(grass))
        self.add_flat("grass", grass.difference(path))
        self.add_flat("path", path)
        self.add_outline("curb", block)
        if any(block.contains(a["shape"].centroid) for a in self.areas if a["id"] in self.style["landmarks"]):
            self.plant_shrubs(block)
        elif self.half_thickness(block) < 5.0:
            self.plant_camellon(block)
        else:
            self.plant_park(block, path)

    def plant(self, x, z, size, kind):
        self.add("trees", x, z, (x, z, size, self.rng.random(), kind))

    def plant_park(self, block, path):
        room = block.buffer(-1.6).difference(path.buffer(1.0))
        if room.is_empty:
            return
        spacing = self.style["tree_spacing"]
        inside = prep(room)
        west, north, east, south = room.bounds
        for i in range(math.floor(west / spacing), math.ceil(east / spacing)):
            for j in range(math.floor(north / spacing), math.ceil(south / spacing)):
                x = (i + self.rng.uniform(0.15, 0.85)) * spacing
                z = (j + self.rng.uniform(0.15, 0.85)) * spacing
                if inside.contains(Point(x, z)) and self.region.contains(Point(x, z)):
                    kind = self.rng.choice((SMALL_TREE, BIG_TREE, BIG_TREE))
                    self.plant(x, z, self.rng.uniform(0.85, 1.2), kind)

    def plant_shrubs(self, block):
        """The island of a sculpture: low plants along the edge, so it stays visible."""
        edge = block.buffer(-2.2)
        if edge.is_empty:
            return
        ring = max(polygons(edge), key=lambda p: p.area).exterior
        for i in range(int(ring.length / 3.4)):
            if i % 5 != 4:
                p = ring.interpolate(i * 3.4)
                self.plant(p.x, p.y, self.rng.uniform(0.7, 1.1), BUSH)

    def plant_camellon(self, block):
        """A row of large trees and palms in the middle of a strip, with flowers between them."""
        ring = block.exterior.buffer(1.0)
        road = max(self.roads, key=lambda r: r["line"].buffer(r["width"] / 2 + 0.6).intersection(ring).area
                   if r["line"].distance(block) < 12 else 0.0)
        step = self.style["camellon_spacing"] / 2
        for i in range(int(road["line"].length / step)):
            p, d = road["line"].interpolate(i * step), self.direction(road["line"], i * step)
            across = LineString([(p.x - d[1] * 26, p.y + d[0] * 26), (p.x + d[1] * 26, p.y - d[0] * 26)])
            cut = across.intersection(block)
            if cut.is_empty or cut.geom_type != "LineString" or not 2.4 < cut.length < 14:
                continue
            middle = cut.interpolate(0.5, normalized=True)
            # Stay clear of the ends, where cars cross and need to see.
            if block.exterior.distance(middle) < cut.length * 0.4 or not self.region.contains(middle):
                continue
            if i % 2:
                self.plant(middle.x, middle.y, self.rng.uniform(0.9, 1.2), BUSH)
            else:
                self.plant(middle.x, middle.y, self.rng.uniform(0.9, 1.25), PALM if i % 4 else BIG_TREE)

    def bake_block(self, block):
        path = self.paths_shape.intersection(block)
        self.add_flat("walk", block.difference(path))
        self.add_flat("path", path)
        self.add_outline("curb", block)
        inner = block.buffer(-self.style["sidewalk"], join_style="mitre").difference(self.paths_shape.buffer(0.5))
        for part in polygons(inner):
            if part.area < 25:
                continue
            self.walls.append(part)
            self.add_outline("collision", part)
            self.add_outline("fence", part.buffer(-0.3, join_style="mitre"))
            self.fill_lots(part)

    def fill_lots(self, inner):
        """Place houses along the edges of a block, longest edges first."""
        outline = orient(inner.simplify(0.6), sign=-1.0)
        taken_by_map = unary_union([self.building_shape, self.open_land])
        free = inner.buffer(0.35).difference(taken_by_map)
        half_width = self.half_thickness(inner)
        depth_limit = min(self.style["lot_depth"] * 1.25, half_width)
        edges = []
        for ring in (outline.exterior, *outline.interiors):
            points = list(ring.coords)
            edges += [(a, b) for a, b in zip(points, points[1:]) if math.dist(a, b) > 5]
        placed = []
        for a, b in sorted(edges, key=lambda e: -math.dist(*e)):
            length = math.dist(a, b)
            along = ((b[0] - a[0]) / length, (b[1] - a[1]) / length)
            inward = (along[1], -along[0])  # The street is on the other side.
            if not inner.buffer(0.1).contains(Point((a[0] + b[0]) / 2 + inward[0], (a[1] + b[1]) / 2 + inward[1])):
                inward = (-inward[0], -inward[1])
            position = 0.0
            while position < length - 4.0:
                width = self.style["lot_width"] * self.rng.choice((0.9, 1.0, 1.0, 1.1, 1.3))
                if length - position - width < 5.0:
                    width = length - position
                if width > 13:
                    width /= 2
                step = width
                for depth in (depth_limit, depth_limit * 0.75, depth_limit * 0.5):
                    if depth < 5:
                        break
                    p = [(a[0] + along[0] * s + inward[0] * d, a[1] + along[1] * s + inward[1] * d)
                         for s, d in ((position, 0), (position + width, 0), (position + width, depth), (position, depth))]
                    lot = Polygon(p)
                    if free.contains(lot.buffer(-0.45)) and not any(lot.buffer(-0.3).intersects(o) for o in placed):
                        placed.append(lot)
                        self.add_lot(a, along, inward, position + width / 2, width, depth, lot)
                        break
                else:
                    step = 2.0
                position += step
        self.lots_placed = placed

    @staticmethod
    def half_thickness(shape):
        low, high = 0.0, 60.0
        for _ in range(9):
            middle = (low + high) / 2
            low, high = (low, middle) if shape.buffer(-middle).is_empty else (middle, high)
        return low

    def add_lot(self, a, along, inward, center, width, depth, shape):
        x, z = a[0] + along[0] * center, a[1] + along[1] * center
        # Rotation about Y that turns +Z toward the street.
        angle = math.atan2(-inward[0], -inward[1])
        roll = self.rng.random()
        floors = 2 if roll < 0.5 else 3 if roll < 0.9 else 4
        variant = self.rng.randrange(1 << 16)
        self.lots.append((shape, floors * FLOOR + 0.25))
        self.add("lots", x, z, (x, z, angle, width, depth, floors, variant))

    def bake_building(self, building):
        info, shape = building["tags"], building["shape"].simplify(0.1)
        try:
            height = float(info.get("height", "").split()[0])
        except (ValueError, IndexError):
            levels = info.get("building:levels", "")
            height = int(levels) * 3.0 if levels.isdigit() else 7.0 if shape.area > 900 else 5.8
        x, z = shape.representative_point().coords[0]
        if max(abs(x), abs(z)) > self.half:
            return
        open_roof = info.get("building") == "roof"
        color = self.rng.randrange(8)
        for piece in polygons(shape):
            for segment in ring_segments(piece, 40.0):
                self.add("building_walls", x, z, (*segment, height, color, 1.0 if open_roof else 0.0))
            for px, pz in triangles(piece):
                self.add("building_roofs", x, z, (px, height, pz))
            if not open_roof:
                self.add_outline("collision", piece)
                self.lots.append((piece, height))

    def bake_shadows(self, blocks):
        """Cartoon shadows: each footprint swept along the sun direction."""
        sweeps = []
        for shape, height in self.lots:
            dx, dz = -SUN[0] / SUN[1] * height, -SUN[2] / SUN[1] * height
            hull = shape.convex_hull
            sweeps.append(MultiPoint([*hull.exterior.coords, *translate(hull, dx, dz).exterior.coords]).convex_hull.buffer(0.03))
        solid = unary_union([s for s, _ in self.lots])
        shadow = unary_union(sweeps).intersection(self.region).difference(solid.buffer(-0.2)).simplify(0.08)
        self.add_flat("shadow_walk", shadow.intersection(blocks))
        self.add_flat("shadow_road", shadow.difference(blocks))

    def bake_paint(self):
        """Lane lines and zebra crossings, kept out of junctions."""
        clear = unary_union([Point(self.nodes[r]).buffer(9) for r in self.junctions])
        crossings = [Point(self.nodes[r]) for r, t in self.node_tags.items() if t.get("highway") == "crossing"]
        lines = [r["line"] for r in self.roads]
        tree = STRtree(lines)
        for point in crossings:
            road = self.roads[tree.nearest(point)]
            if road["line"].distance(point) > 1.0 or not self.region.contains(point):
                continue
            at = road["line"].project(point)
            direction = self.direction(road["line"], at)
            count = max(3, int(road["width"] / 1.2))
            for i in range(count):
                offset = (i + 0.5) * road["width"] / count - road["width"] / 2
                x, z = point.x - direction[1] * offset, point.y + direction[0] * offset
                self.add("paint", x, z, (x, z, math.atan2(-direction[0], -direction[1]), 0.6, 3.0))
        clear = unary_union([clear, *[c.buffer(4) for c in crossings]])
        inside = prep(clear)
        for road in self.roads:
            if road["kind"] in ("service", "residential", "living_street", "unclassified"):
                continue
            lanes = int(road["tags"].get("lanes", "2")) if road["tags"].get("lanes", "2").isdigit() else 2
            for lane in range(1, lanes):
                offset = lane * road["width"] / lanes - road["width"] / 2
                at = 3.0
                while at < road["line"].length - 3:
                    p, d = road["line"].interpolate(at), self.direction(road["line"], at)
                    x, z = p.x - d[1] * offset, p.y + d[0] * offset
                    if not inside.contains(p) and self.region.contains(Point(x, z)):
                        self.add("paint", x, z, (x, z, math.atan2(-d[0], -d[1]), 0.15, 2.4))
                    at += 7.0

    @staticmethod
    def direction(line, at):
        a, b = line.interpolate(max(at - 0.5, 0)), line.interpolate(min(at + 0.5, line.length))
        length = math.dist((a.x, a.y), (b.x, b.y)) or 1.0
        return (b.x - a.x) / length, (b.y - a.y) / length

    def bake_street_things(self):
        """Poles with wires, topes, potholes, paper flags and traffic lights."""
        busy = prep(unary_union([Point(self.nodes[r]).buffer(10) for r in self.junctions]))
        blocked = prep(self.road.buffer(0.15))
        others = STRtree([r["line"] for r in self.roads])
        for number, road in enumerate(self.roads):
            line = road["line"]
            if road["kind"] not in ("residential", "tertiary", "unclassified") or line.length < 25:
                continue
            last = None
            at = 6.0
            while at < line.length:
                p, d = line.interpolate(at), self.direction(line, at)
                offset = road["width"] / 2 + 0.55
                x, z = p.x - d[1] * offset, p.y + d[0] * offset
                if blocked.contains(Point(x, z)) or not self.region.contains(Point(x, z)):
                    at += 4.0
                    continue
                self.add("poles", x, z, (x, z, math.atan2(-d[0], -d[1]), 1.0 if self.rng.random() < 0.3 else 0.0))
                if last and math.dist(last, (x, z)) < 60:
                    self.add("wires", x, z, (*last, x, z))
                last = (x, z)
                at += self.style["pole_spacing"]
            if road["kind"] != "residential" or line.length < 90:
                continue
            for fraction in (0.33, 0.67):
                if self.rng.random() < 0.3:
                    self.add_across("topes", road, fraction, busy, others, number)
            if self.rng.random() < 0.12:
                self.add_across("flags", road, self.rng.uniform(0.4, 0.6), busy, others, number)
            for _ in range(int(line.length / 120)):
                if self.rng.random() < 0.35:
                    p = line.interpolate(self.rng.uniform(15, line.length - 15))
                    d = self.direction(line, line.project(p))
                    side = self.rng.uniform(-0.3, 0.3) * road["width"]
                    x, z = p.x - d[1] * side, p.y + d[0] * side
                    if not busy.contains(p) and self.region.contains(p):
                        self.add("potholes", x, z, (x, z, self.rng.uniform(0.55, 0.95)))
        for ref, info in self.node_tags.items():
            if info.get("highway") != "traffic_signals":
                continue
            point = Point(self.nodes[ref])
            road = self.roads[others.nearest(point)]
            d = self.direction(road["line"], road["line"].project(point))
            corner = nearest_points(self.solid_ground, point)[0]
            if self.region.contains(corner):
                self.add("signals", corner.x, corner.y, (corner.x, corner.y, math.atan2(-d[0], -d[1])))

    def bake_signs(self):
        """Street names on the corners."""
        meeting = defaultdict(dict)
        for road in self.roads:
            name = road["tags"].get("name")
            for ref in set(road["refs"]) if name else ():
                at = road["line"].project(Point(self.nodes[ref]))
                d = self.direction(road["line"], at)
                meeting[ref].setdefault(name, round(math.atan2(-d[0], -d[1]), 3))
        for ref in self.junctions:
            names = list(meeting[ref].items())[:2]
            corner = nearest_points(self.solid_ground, Point(self.nodes[ref]))[0]
            if len(names) == 2 and self.region.contains(corner):
                i, j = key = self.key(corner.x, corner.y)
                self.signs[key].append([round(corner.x - i * CHUNK, 2), round(corner.y - j * CHUNK, 2), names])

    def bake_props(self):
        """Parked vehicles and small things on the sidewalk. Pure decoration."""
        kinds = list(self.style["props"])
        busy = prep(unary_union([Point(self.nodes[r]).buffer(13) for r in self.junctions]))
        walk = prep(self.solid_ground)
        used = []
        self.prop_count = 0

        def put(kind, x, z, heading, y):
            width, length = self.style["props"][kind]
            if any(math.dist((x, z), u[:2]) < (length + u[2]) / 2 + 0.8 for u in used[-60:]):
                return
            used.append((x, z, length))
            self.prop_count += 1
            self.add("props", x, z, (x, z, heading, kinds.index(kind), y, width, length))

        for road in self.roads:
            if road["kind"] != "residential" or road["line"].length < 40:
                continue
            at = 14.0
            while at < road["line"].length - 14:
                p, d = road["line"].interpolate(at), self.direction(road["line"], at)
                side = self.rng.choice((-1, 1))
                heading = math.atan2(-d[0], -d[1]) + (math.pi if side < 0 else 0.0)
                roll = self.rng.random()
                if not busy.contains(p) and self.region.buffer(-3).contains(p):
                    if roll < 0.3:
                        offset = side * (road["width"] / 2 - 1.0)
                        kind = self.rng.choice(self.style["parked"])
                        x, z = p.x - d[1] * offset, p.y + d[0] * offset
                        put(kind, x, z, heading, 0.0)
                    elif roll < 0.48:
                        offset = side * (road["width"] / 2 + 1.35)
                        kind = self.rng.choice(self.style["on_sidewalk"])
                        x, z = p.x - d[1] * offset, p.y + d[0] * offset
                        # These face the street, so turn them a quarter.
                        if walk.contains(Point(x, z)):
                            put(kind, x, z, heading - math.pi / 2, CURB)
                at += self.rng.uniform(9, 17)

    def add_across(self, layer, road, fraction, busy, others, number):
        line = road["line"]
        p = line.interpolate(fraction, normalized=True)
        d = self.direction(line, fraction * line.length)
        near_other = any(i != number for i in others.query(p.buffer(9), predicate="intersects"))
        if not near_other and not busy.contains(p) and self.region.contains(p):
            self.add(layer, p.x, p.y, (p.x, p.y, math.atan2(-d[0], -d[1]), road["width"]))

    def bake_landmarks(self):
        for area in self.areas:
            if info := self.style["landmarks"].get(area["id"]):
                center = area["shape"].centroid
                self.landmarks.append({**info, "osm_way": int(area["id"]), "x": round(center.x, 2), "z": round(center.y, 2),
                                       "radius": round(math.sqrt(area["shape"].area / math.pi), 1)})

    def spawn(self):
        """A start on the road, about 110 m from the center and driving toward it."""
        best = None
        for road in self.roads:
            if road["tags"].get("oneway") != "yes" or road["kind"] not in ("primary", "secondary"):
                continue
            for step in range(int(road["line"].length / 5)):
                p = road["line"].interpolate(step * 5)
                d = self.direction(road["line"], step * 5)
                away = math.hypot(p.x, p.y)
                if away > 1 and -(p.x * d[0] + p.y * d[1]) / away > 0.9:
                    if best is None or abs(away - 110) < best[0]:
                        best = (abs(away - 110), [round(p.x, 1), round(p.y, 1), round(math.degrees(math.atan2(-d[0], -d[1])), 1)])
        return best[1]

    def bake_edge(self):
        """Barriers where streets leave the area you can drive in."""
        limit = self.args.playable
        edge = box(-limit, -limit, limit, limit).exterior
        for road in self.roads:
            crossing = road["line"].intersection(edge)
            for p in getattr(crossing, "geoms", [crossing]):
                if p.is_empty or p.geom_type != "Point":
                    continue
                d = self.direction(road["line"], road["line"].project(p))
                self.add("barriers", p.x, p.y, (p.x, p.y, math.atan2(-d[0], -d[1]), road["width"]))

    def bake_names(self):
        for road in self.roads:
            name = road["tags"].get("name")
            if not name:
                continue
            points = [(round(x, 1), round(z, 1)) for x, z in road["line"].simplify(0.5).coords]
            touched = {self.key(p.x, p.y) for i in range(int(road["line"].length / 20) + 2)
                       if self.region.buffer(1).contains(p := road["line"].interpolate(min(i * 20, road["line"].length)))}
            for key in touched:
                self.names[key].append([name, round(road["width"], 1), [v for point in points for v in point]])

    # Files -------------------------------------------------------------------

    def write(self):
        out = self.args.out
        out.mkdir(parents=True, exist_ok=True)
        for old in out.glob("chunk_*.bin"):
            old.unlink()
        chunks, total = [], 0
        for i in range(-self.args.chunks, self.args.chunks):
            for j in range(-self.args.chunks, self.args.chunks):
                header, blob = {"names": self.names[(i, j)], "signs": self.signs[(i, j)], "layers": {}}, b""
                for layer, rows in sorted(self.layers[(i, j)].items()):
                    if not rows:
                        continue
                    data = np.array(rows, dtype=np.float64)
                    # Positions are relative to the chunk corner, for precision.
                    if layer in FLAT or layer in STRIPS or layer == "building_roofs":
                        data[:, 0] -= i * CHUNK
                        data[:, 2] -= j * CHUNK
                    elif not layer.endswith("_normals"):
                        for column in (0, 2) if layer in ("wires", "building_walls") else (0,):
                            data[:, column] -= i * CHUNK
                            data[:, column + 1] -= j * CHUNK
                    raw = np.round(data, 3 if layer in ("lots", "paint") else 2).astype("<f4").tobytes()
                    header["layers"][layer] = [len(blob), len(raw), data.shape[1]]
                    blob += raw
                text = json.dumps(header, ensure_ascii=False, separators=(",", ":")).encode()
                text += b" " * (-len(text) % 4)
                payload = struct.pack("<I", len(text)) + text + blob
                packed = MAGIC + struct.pack("<II", VERSION, len(payload)) + zlib.compress(payload, 9)
                (out / f"chunk_{i}_{j}.bin").write_bytes(packed)
                chunks.append([i, j])
                total += len(packed)
        index = {
            "attribution": "© OpenStreetMap contributors, Open Database License (ODbL) 1.0",
            "origin": {"lat": self.args.lat, "lon": self.args.lon}, "chunk_size": CHUNK, "version": VERSION,
            "playable": self.args.playable, "spawn": self.spawn(),
            "prop_kinds": list(self.style["props"]), "landmarks": self.landmarks, "chunks": chunks,
        }
        (out / "index.json").write_text(json.dumps(index, ensure_ascii=False, indent="\t") + "\n")
        print(f"{len(chunks)} chunks, {total / 1024:.0f} KB")

    def write_report(self, blocks, green):
        count = lambda layer: sum(len(c[layer]) for c in self.layers.values())
        place = lambda x, z: "{:.5f}, {:.5f}".format(*self.projection.to_geo(x, z))
        lines = [
            "# Map report", "",
            "Written by `tools/osm/bake.py`. Do not edit it by hand.", "",
            "Data: © OpenStreetMap contributors, Open Database License 1.0.", "",
            "## From OpenStreetMap", "",
            f"- {len(self.roads)} pieces of street, {len({r['tags'].get('name') for r in self.roads} - {None})} different names",
            f"- {len(self.buildings)} mapped buildings",
            f"- {len(green)} camellones, parks and islands",
            f"- {count('signals')} traffic lights", "",
            "## Generated, not from the map", "",
            f"- {count('lots')} houses, along the real blocks",
            f"- {count('trees')} trees, palms and bushes, {count('poles')} poles, {count('topes')} topes, {count('potholes')} potholes",
            f"- {self.prop_count} parked vehicles and things on the sidewalk", "",
            "## Please verify", "",
            "Widths of streets are estimates: OpenStreetMap has no `width` value here. "
            f"Residential streets use {self.style['road_width']['residential']} m of asphalt and "
            f"{self.style['sidewalk']} m sidewalks.", "",
        ]
        wide = []
        for block in blocks:
            if block in green or not self.region.buffer(-1).contains(block):
                continue
            thickness = 2 * self.half_thickness(block)
            mapped = block.intersection(unary_union([self.building_shape, self.open_land])).area
            if thickness > self.style["wide_block"] and mapped < 0.2 * block.area:
                wide.append((block, thickness))
        lines += ["### Blocks that are too wide", "",
                  "A normal block here is about 39 m wide. These are much wider, so a street, school or park may be "
                  "missing in the map. What is really there?", ""]
        lines += ["| Center | Width | Streets around it |", "|---|---|---|"]
        for block, thickness in wide:
            center = block.representative_point()
            around = sorted({r["tags"]["name"] for r in self.roads
                             if "name" in r["tags"] and r["line"].distance(block) < r["width"] / 2 + 0.5
                             and r["line"].buffer(r["width"] / 2 + 1).intersection(block).area > 15})
            lines.append(f"| {place(center.x, center.y)} | {thickness:.0f} m | {', '.join(around)} |")
        lines += ["", "### Streets without a name", "", "| Kind | Position | OpenStreetMap way |", "|---|---|---|"]
        for road in self.roads:
            middle = road["line"].interpolate(0.5, normalized=True)
            if "name" not in road["tags"] and road["kind"] != "service" and self.region.contains(middle):
                note = "glorieta" if road["tags"].get("junction") else road["kind"]
                lines.append(f"| {note} | {place(middle.x, middle.y)} | {road['id']} |")
        self.args.report.write_text("\n".join(lines) + "\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--extract", type=Path, required=True)
    parser.add_argument("--lat", type=float, required=True)
    parser.add_argument("--lon", type=float, required=True)
    parser.add_argument("--chunks", type=int, required=True, help="chunks from the center to each side")
    parser.add_argument("--playable", type=float, required=True, help="meters from the center you can drive")
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--report", type=Path, required=True)
    baker = Baker(parser.parse_args())
    baker.bake()
    baker.write()
    return baker


if __name__ == "__main__":
    main()
