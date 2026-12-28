#!/usr/bin/env python3
"""Turn an OpenStreetMap extract into 250 m chunks for the game.

Streets, medians, parks, mapped buildings and names come from OpenStreetMap.
Houses, trees, poles, topes and potholes are generated decoration: OpenStreetMap
has very few of them here. No street is ever invented or moved.

Example:
  python3 tools/osm/bake.py --extract tools/osm/extracts/neza.osm.gz \
      --relation 5606086 --lat 19.400065 --lon -99.028793 \
      --out game/data/world/neza --report docs/map_report.md

Data: (c) OpenStreetMap contributors, Open Database License 1.0.
"""
import argparse
import gzip
import json
import math
import multiprocessing
import os
import random
import re
import struct
import xml.etree.ElementTree as ET
import zlib
from collections import Counter, defaultdict
from pathlib import Path

import mapbox_earcut
import numpy as np
from shapely import STRtree, clip_by_rect
from shapely.affinity import translate
from shapely.geometry import LineString, MultiPoint, Point, Polygon, box
from shapely.geometry.polygon import orient
from shapely.ops import nearest_points, polygonize, unary_union
from shapely.prepared import prep

from project import Projection

HERE = Path(__file__).parent
CHUNK = 250.0
TILE = 500.0
MAGIC = b"NEZA"
VERSION = 2
CURB = 0.15
FLOOR = 2.75
# The same sun as game/scripts/render/toon.gd.
SUN = (-0.5, 0.74, 0.449)
WALL_HEIGHT = 9.0
FENCE_HEIGHT = 2.5
# Kinds of plants, the last column of the "trees" layer.
SMALL_TREE, BIG_TREE, PALM, BUSH = range(4)
# Scenery past the border, so the city does not end at a wall.
MARGIN = 300.0
# Height of each flat layer, in meters.
FLAT = {"water": CURB, "walk": CURB, "grass": CURB, "path": CURB, "shadow_walk": CURB + 0.02, "shadow_road": 0.025}
# Vertical strips, stored as segments. ChunkBuilder knows their heights.
STRIPS = ("curb", "fence", "collision", "edge", "bardas", "big_signs", "bars", "sides", "plots")
# Streets with a business in almost every building.
BUSY_STREETS = ("primary", "secondary", "trunk", "tertiary")
SHOP = 10  # Added to the floors of a house that is a business. Twice when the map says which one.
# Public places that come from outlines in the map. Businesses have their own file.
PUBLIC = ("school", "kindergarten", "college", "hospital", "police", "library", "fire_station", "place_of_worship",
          "community_centre", "townhall", "theatre", "arts_centre")
ON_WALL, ON_POLE, FLAT_ON_WALL = 0.0, 1.0, 2.0  # How a sign of a place hangs.
# How the wall of a mapped building looks, the seventh column of "building_walls". WallKit draws them.
BLIND, OPEN_ROOF, HOME, SCHOOL, MARKET, WAREHOUSE, CHURCH, NICHES = range(8)
WALL_OF = {
    SCHOOL: ("school", "kindergarten", "college", "university", "hospital", "clinic", "public", "civic", "government", "office", "dormitory"),
    MARKET: ("retail", "commercial", "supermarket", "kiosk", "shop", "marketplace", "mall", "service", "fuel"),
    WAREHOUSE: ("industrial", "warehouse", "hangar", "factory", "garage", "garages", "shed", "train_station", "transportation", "sports_hall", "sports_centre", "stadium", "grandstand"),
    CHURCH: ("church", "cathedral", "chapel", "religious", "place_of_worship", "temple", "monastery"),
}
# Land without generated houses, because something else is really there.
OPEN_LAND = {
    "amenity": ("school", "kindergarten", "hospital", "marketplace", "university", "college", "grave_yard", "parking", "clinic", "bus_station"),
    "leisure": ("park", "garden", "pitch", "stadium", "sports_centre", "golf_course", "playground", "track", "nature_reserve", "water_park", "recreation_ground"),
    "landuse": ("cemetery", "greenfield", "brownfield", "industrial", "recreation_ground", "retail", "commercial", "landfill",
                "grass", "forest", "meadow", "farmland", "basin", "railway", "military", "religious", "education", "construction"),
    "natural": ("scrub", "water", "wetland", "grassland", "wood"),
}
# Places without a wall: you can drive across their parking lots.
NO_WALL = {"amenity": ("parking", "university", "college", "bus_station"), "landuse": ("retail", "commercial"), "leisure": ("sports_centre", "stadium")}
GREEN = {
    "amenity": ("university", "college"),
    "leisure": ("park", "garden", "pitch", "golf_course", "stadium", "nature_reserve"),
    "landuse": ("greenfield", "cemetery", "recreation_ground", "grass", "forest", "meadow", "farmland"),
    "natural": ("scrub", "wetland", "grassland", "wood"),
}


def tagged(area, kinds):
    return any(area["tags"].get(key) in values for key, values in kinds.items())


class Near:
    """Find shapes near another shape without looking at the whole city."""

    def __init__(self, items, shape=lambda item: item):
        self.items = list(items)
        self.shapes = [shape(item) for item in self.items]
        self.tree = STRtree(self.shapes)

    def around(self, shape, distance=0.0):
        where = shape.buffer(distance).envelope if distance else shape
        return [self.items[i] for i in sorted(self.tree.query(where))]

    def union(self, shape):
        return unary_union([self.shapes[i] for i in sorted(self.tree.query(shape))])

    def closest(self, point):
        return self.items[self.tree.nearest(point)]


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


CITY = None


def run_tile(tile):
    return CITY.tile_of_asphalt(tile)


def run_batch(batch):
    """Runs in a copy of the program. Each item has its own dice, so a change in one
    place does not reshuffle the rest of the city."""
    work, jobs = batch
    CITY.layers, CITY.lots, CITY.prop_count = defaultdict(lambda: defaultdict(list)), [], 0
    for index in jobs:
        CITY.rng = random.Random(f"{work} {CITY.dice(work, index)}")
        getattr(CITY, work)(index)
    return {key: dict(found) for key, found in CITY.layers.items()}, CITY.lots, CITY.prop_count


class Baker:
    def __init__(self, args):
        self.args = args
        self.style = json.loads((HERE / "styles.json").read_text())
        self.projection = Projection(args.lat, args.lon)
        self.rng = random.Random(57000)
        # chunk -> layer -> list of rows
        self.layers = defaultdict(lambda: defaultdict(list))
        self.names = defaultdict(list)
        self.signs = defaultdict(list)
        self.landmarks = []
        self.read()
        self.read_places()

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
        self.read_border(root)
        view = prep(self.region.buffer(60))
        lines = {}
        use = defaultdict(int)
        for way in root.findall("way"):
            info = tags(way)
            refs = [n.get("ref") for n in way.findall("nd") if n.get("ref") in self.nodes]
            points = [self.nodes[r] for r in refs]
            if len(points) < 2:
                continue
            line = LineString(points)
            lines[way.get("id")] = line
            if not view.intersects(line):
                continue
            kind = info.get("highway")
            entry = {"id": way.get("id"), "tags": info, "refs": refs, "line": line}
            if kind in self.style["road_width"] and info.get("area") != "yes" and info.get("tunnel") != "yes":
                entry["kind"] = kind
                entry["width"] = self.road_width(info)
                self.roads.append(entry)
                for ref in dict.fromkeys(refs):
                    use[ref] += 2
                use[refs[0]] -= 1
                use[refs[-1]] -= 1
            elif kind in self.style["path_width"]:
                entry["width"] = self.style["path_width"][kind]
                self.paths.append(entry)
            elif refs[0] == refs[-1] and len(points) >= 4 and kind is None:
                entry["shape"] = Polygon(points).buffer(0)
                self.areas.append(entry)
        for relation in root.findall("relation"):
            info = tags(relation)
            parts = {role: [lines[m.get("ref")] for m in relation.findall("member") if m.get("ref") in lines and m.get("role") == role]
                     for role in ("outer", "inner")}
            if info.get("type") == "multipolygon" and parts["outer"]:
                shape = unary_union(list(polygonize(unary_union(parts["outer"]))))
                shape = shape.difference(unary_union(list(polygonize(unary_union(parts["inner"])))))
                if view.intersects(shape):
                    self.areas.append({"id": "r" + relation.get("id"), "tags": info, "refs": [], "shape": shape})
        self.near_roads = Near(self.roads, lambda road: road["line"])
        self.fit_medians()
        self.read_landmarks()
        # A crossing is a node where at least three road ends meet.
        self.junctions = [r for r, count in use.items() if count >= 3]

    def read_places(self):
        """Businesses and public places, each with the number of a parody sign."""
        table = json.loads((HERE / "places.json").read_text())
        self.place_names, self.place_people = [s[0] for s in table["signs"]], table["people"]
        brands = [(re.compile(pattern, re.I), sign) for pattern, sign in table["brands"]]
        found = []
        source = self.args.extract.with_name(self.args.extract.name.replace(".osm", "_places.osm"))
        for item in ET.fromstring(gzip.open(source).read()) if source.exists() else ():
            info = {t.get("k"): t.get("v") for t in item.findall("tag")}
            center = item.find("center") if item.find("center") is not None else item
            kind = next((info[k] for k in ("amenity", "shop", "tourism", "office", "craft") if info.get(k, "yes") != "yes"), "")
            if center.get("lat"):
                found.append((item.get("id"), kind.split(";")[0], info, Point(self.projection.to_local(float(center.get("lat")), float(center.get("lon")))), None))
        for area in self.areas:
            if (kind := area["tags"].get("amenity")) in PUBLIC:
                found.append((area["id"], kind, area["tags"], area["shape"].representative_point(), area["shape"]))
        self.places = []
        for key, kind, info, point, shape in found:
            if not self.border.contains(point) or any(m["clear"].contains(point) for m in self.landmarks):
                continue
            rng = random.Random(f"place {key}")
            name = info.get("brand") or info.get("name") or ""
            sign = next((s for pattern, s in brands if pattern.search(name)), None)
            if sign is None and kind in table["kinds"]:
                sign = rng.choice(table["kinds"][kind])
            # Often one place is in the map twice, as a point and as an outline.
            if sign is not None and not any(p["sign"] == sign and p["at"].distance(point) < 20 for p in self.places):
                self.places.append({"id": key, "kind": kind, "sign": sign, "at": point, "shape": shape, "size": 12.0 if kind in ("supermarket", "department_store", "cinema", "mall") else 6.5})
        self.places.sort(key=lambda p: (-p["size"], p["id"]))

    def read_border(self, root):
        """The municipality is where you can drive. Around it there is only scenery."""
        border = next(e for e in root.findall("relation") if e.get("id") == str(self.args.relation))
        wanted = {m.get("ref") for m in border.findall("member") if m.get("type") == "way" and m.get("role") != "inner"}
        lines = [LineString([self.nodes[n.get("ref")] for n in way.findall("nd")])
                 for way in root.findall("way") if way.get("id") in wanted]
        self.border = max(polygonize(unary_union(lines)), key=lambda p: p.area)
        # Streets on the border belong to both sides, so all of them can be driven.
        self.area = self.border.buffer(18)
        # Real streets outside that lead to a landmark next door, or join the north and the south.
        for extra in self.style["annexes"]:
            ids = {str(way) for way in extra.get("ways", ())}
            lines = [LineString([self.nodes[n.get("ref")] for n in way.findall("nd")]) for way in root.findall("way")
                     if way.get("id") in ids
                     or any(t.get("k") == "name" and t.get("v") == extra.get("street") for t in way.findall("tag"))]
            more = [line.buffer(extra["side"]) for line in lines]
            if "at" in extra:
                more.append(Point(extra["at"]).buffer(extra["radius"]))
            self.area = max(polygons(unary_union([self.area, *more]).buffer(8).buffer(-8)), key=lambda p: p.area)
        self.area = self.area.simplify(3)
        self.region = Polygon(self.area.buffer(MARGIN).simplify(5).exterior)

    def read_landmarks(self):
        """Real places with their own model. "at" is x and z in the map; "face" is a compass heading."""
        shapes = {a["id"]: a["shape"] for a in self.areas}
        for info in self.style["landmarks"]:
            shape = shapes.get(str(info.get("way")))
            center = shape.centroid if shape is not None else Point(info["at"])
            x, z = info.get("at", (center.x, center.y))
            turn = math.radians(info["face"])
            face = (math.sin(turn), -math.cos(turn))
            if radius := info.get("clear"):
                clear = Point(x, z).buffer(radius)
            else:
                clear = shape.buffer(4)
            front = Point(x + face[0] * info.get("front", 10), z + face[1] * info.get("front", 10))
            roads = [r for r in self.near_roads.around(front, 150) if r["kind"] not in ("service", "track", "busway")]
            road = min(roads, key=lambda r: r["line"].distance(front))
            # A little before the landmark, so it is in view.
            at = max(road["line"].project(front) - info.get("before", 35), min(4.0, road["line"].length / 2))
            stop, d = road["line"].interpolate(at), self.direction(road["line"], at)
            self.landmarks.append({
                "id": info["id"], "x": round(x, 2), "z": round(z, 2), "turn": round(math.atan2(face[0], face[1]), 4),
                "stop": info.get("stop") or [round(stop.x, 1), round(stop.y, 1), round(math.degrees(math.atan2(-d[0], -d[1])), 1)],
                "clear": clear, "way": str(info.get("way")), "keep": info.get("keep_building", False),
                # Only bushes and a few small palms grow here, so that the landmark can be seen from the street.
                "view": Point(x, z).buffer(max(info.get("view", 0), 0.1)).union(clear)})
            # The model brings its own pool, so the pond of the map is not drawn as well.
            if dry := info.get("dry"):
                around = Point(x, z).buffer(dry)
                self.areas = [a for a in self.areas if a["tags"].get("natural") != "water" or not around.contains(a["shape"].centroid)]
        # Paved ground of a model, where not even bushes grow, and concrete under the monuments.
        self.floors, pads = [], []
        for mark, info in zip(self.landmarks, self.style["landmarks"]):
            if "floor" in info:
                self.floors.append(self.ground_of(mark, *(size + 2.4 for size in info["floor"])))
            # A radius, or rectangles as [width, depth, x, z] with x and z like in the model.
            pad = info.get("pad", [])
            pads.extend([Point(mark["x"], mark["z"]).buffer(pad, 10)] if not isinstance(pad, list) else [self.ground_of(mark, *part) for part in pad])
        self.near_pads = Near(pads)
        self.islands = [Point(info["at"]) for info in self.style["landmarks"] if info.get("island")]
        # "open" outlines are real open ground around a landmark, so no houses are generated there.
        self.clear = unary_union([mark["clear"] for mark in self.landmarks]
                                 + [Polygon(info["open"]) for info in self.style["landmarks"] if "open" in info])

    @staticmethod
    def ground_of(mark, wide, long, x=0.0, z=0.0):
        """A rectangle on the ground around a landmark, turned like it."""
        c, s, wide, long = math.cos(mark["turn"]), math.sin(mark["turn"]), wide / 2, long / 2
        corners = ((x - wide, z - long), (x + wide, z - long), (x + wide, z + long), (x - wide, z + long))
        return Polygon([(mark["x"] + u * c + v * s, mark["z"] - u * s + v * c) for u, v in corners])

    def fit_medians(self):
        """Narrow the lanes of divided avenues, so the median keeps its real place."""
        named = [r for r in self.roads if r["tags"].get("name") and r["kind"] in ("trunk", "primary", "secondary", "tertiary")]
        near = Near(named, lambda road: road["line"])
        fitted = {}
        for road in named:
            for fraction in (0.2, 0.5, 0.8):
                p = road["line"].interpolate(fraction, normalized=True)
                d = self.direction(road["line"], fraction * road["line"].length)
                for other in near.around(p, 41):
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

    @staticmethod
    def key(x, z):
        return math.floor(x / CHUNK), math.floor(z / CHUNK)

    def add(self, layer, x, z, row):
        self.layers[self.key(x, z)][layer].append(row)

    def add_flat(self, layer, shape):
        """Cut a shape at chunk borders and store its triangles."""
        for polygon in polygons(shape):
            west, north, east, south = polygon.bounds
            for i in range(math.floor(west / CHUNK), math.floor(east / CHUNK) + 1):
                for j in range(math.floor(north / CHUNK), math.floor(south / CHUNK) + 1):
                    part = polygon.intersection(box(i * CHUNK, j * CHUNK, (i + 1) * CHUNK, (j + 1) * CHUNK))
                    y = FLAT[layer]
                    self.layers[(i, j)][layer].extend([x, y, z] for x, z in triangles(part).tolist())

    def add_outline(self, layer, shape):
        """Store the outline of a shape as segments, left to right seen from outside."""
        for x1, z1, x2, z2 in ring_segments(shape):
            middle = Point((x1 + x2) / 2, (z1 + z2) / 2)
            if self.inside.contains(middle):  # Skip the cut at the end of the scenery.
                self.add(layer, middle.x, middle.y, (x1, z1, x2, z2))

    def workers(self):
        global CITY
        CITY = self
        return multiprocessing.get_context("fork").Pool(os.cpu_count())

    def dice(self, work, index):
        """Where or what an item is, not its number, because a new street changes the numbers of all the others."""
        if work == "bake_any_block":
            spot = self.blocks[index].representative_point()
            return round(spot.x), round(spot.y)
        if work == "bake_building":
            return self.buildings[index]["id"]
        if work == "bake_road":
            return self.roads[index]["id"]
        return self.loose_keys[index] if work == "tidy" else self.keys[index]

    def spread(self, work, jobs):
        """Do the same work for many items on all processors, and join the results."""
        size = max(1, len(jobs) // 160)
        batches = [(work, jobs[i:i + size]) for i in range(0, len(jobs), size)]
        with self.workers() as pool:
            for layers, lots, count in pool.imap(run_batch, batches):
                for key, found in layers.items():
                    for layer, rows in found.items():
                        self.layers[key][layer].extend(rows)
                self.lots += lots
                self.prop_count += count

    # Baking ------------------------------------------------------------------

    def bake(self):
        self.lots, self.prop_count, self.shrunk = [], 0, {}
        self.inside = prep(self.region.buffer(-0.5))
        west, north, east, south = (math.floor(v / TILE) for v in self.region.bounds)
        tiles = [(i, j) for i in range(west, east + 1) for j in range(north, south + 1)]
        with self.workers() as pool:
            asphalt = [p for found in pool.imap(run_tile, tiles, 4) for p in polygons(found)]
        self.near_asphalt = Near(asphalt)
        self.road = unary_union(asphalt)
        self.blocks = [p for p in polygons(self.region.difference(self.road)) if not p.buffer(-0.6).is_empty]
        self.near_blocks = Near(self.blocks)
        self.near_paths = Near([p["line"].buffer(p["width"] / 2) for p in self.paths])
        self.near_parks = Near([a["shape"] for a in self.areas if a["tags"].get("leisure") == "park"])
        self.near_green = Near([a["shape"] for a in self.areas if tagged(a, GREEN)])
        self.near_water = Near([a["shape"] for a in self.areas if a["tags"].get("natural") == "water"])
        replaced = {mark["way"] for mark in self.landmarks if not mark["keep"]}
        self.buildings = [a for a in self.areas if "building" in a["tags"] and a["id"] not in replaced
                          and self.region.contains(a["shape"]) and not self.replaced(a["shape"])]
        self.plan_stations()
        self.plan_platforms()
        self.near_buildings = Near([b["shape"] for b in self.buildings] + [p[0] for p in self.platforms])
        self.near_open = Near([a["shape"] for a in self.areas if "building" not in a["tags"] and tagged(a, OPEN_LAND)])
        self.near_kinds = {kind: Near([a["shape"] for a in self.areas if "building" not in a["tags"] and a["tags"].get("amenity") in names])
                           for kind, names in WALL_OF.items() if kind != CHURCH}
        self.near_graves = Near([a["shape"] for a in self.areas if a["tags"].get("landuse") == "cemetery"])
        self.near_markets = Near([b["shape"] for b in self.buildings if self.look_of(b["tags"], b["shape"]) == MARKET])
        # The inside of a campus or a cemetery is open too. A fence goes around it.
        open_ways = {str(way) for way in self.style["no_wall"]}
        self.near_no_wall = Near([a["shape"] for a in self.areas if "building" not in a["tags"] and tagged(a, NO_WALL) or a["id"] in open_ways])
        self.kinds = [self.kind_of_block(block) for block in self.blocks]
        self.others = STRtree([r["line"] for r in self.roads])
        self.busy = {size: prep(unary_union([Point(self.nodes[r]).buffer(size) for r in self.junctions])) for size in (10, 13)}
        self.drivable = prep(self.area.buffer(-3))
        self.views = Near([mark["view"] for mark in self.landmarks])
        self.marks = Near([*[mark["clear"] for mark in self.landmarks], *polygons(self.station_ground)])
        self.near_places = Near(self.places, lambda p: p["at"])
        print(f"{len(self.blocks)} blocks, {len(self.roads)} streets, {len(self.buildings)} mapped buildings")
        self.spread("bake_any_block", range(len(self.blocks)))
        self.spread("bake_building", range(len(self.buildings)))
        self.spread("bake_road", range(len(self.roads)))
        self.near_lots = Near(self.lots, lambda lot: lot[0])
        west, north, east, south = (math.floor(v / CHUNK) for v in self.region.bounds)
        self.keys = [(i, j) for i in range(west, east + 1) for j in range(north, south + 1)
                     if self.region.intersects(box(i * CHUNK, j * CHUNK, (i + 1) * CHUNK, (j + 1) * CHUNK))]
        self.spread("bake_shadows", range(len(self.keys)))
        self.bake_paint()
        self.bake_corners()
        self.bake_places()
        self.bake_fences()
        self.bake_edge()
        self.bake_names()
        self.tidy_all()
        self.write_report()

    def plan_stations(self):
        """Room for the gas stations, before the houses take it: open to the street, 16 m wide."""
        solid = Near([b["shape"] for b in self.buildings if b["tags"]["building"] != "roof"])
        green = Near([b for b in self.blocks if self.kind_of_block(b) == "green"])
        self.stations, grounds = [], []
        streets = Near([r for r in self.roads if r["kind"] not in ("service", "track", "busway")], lambda r: r["line"])
        for place in [p for p in self.places if p["kind"] == "fuel"]:
            point, best = place["at"], None
            if any(ground.distance(point) < 12 for ground in grounds):
                self.places.remove(place)  # Mapped twice: the roof and the whole ground.
                continue
            for road in streets.around(point, 45):
                line, curb = road["line"], road["width"] / 2 + 0.2
                for shift in (0, 5, -5, 10, -10, 15, -15, 20, -20):
                    at = line.project(point) + shift
                    if not 9 < at < line.length - 9:
                        continue
                    p, d = line.interpolate(at), self.direction(line, at)
                    side = 1 if (point.x - p.x) * -d[1] + (point.y - p.y) * d[0] > 0 else -1
                    out = (-d[1] * side, d[0] * side)
                    spot = lambda along, away, p=p, d=d, out=out: (p.x + d[0] * along + out[0] * away, p.y + d[1] * along + out[1] * away)
                    ground = Polygon([spot(-8, curb), spot(8, curb), spot(8, curb + 14), spot(-8, curb + 14)])
                    away = Point(spot(0, curb + 8)).distance(point)
                    if best is not None and away >= best[0] or away > 40:
                        continue
                    if (self.near_asphalt.union(ground).intersection(ground).area > 6 or solid.union(ground).intersects(ground)
                            or green.union(ground).intersects(ground) or not self.inside.contains(ground)
                            or any(ground.intersects(o) for o in grounds) or any(m["clear"].intersects(ground) for m in self.landmarks)):
                        continue
                    best = (away, ground, spot, math.atan2(-out[0], -out[1]), curb)
            if best is None:
                continue  # It gets a sign on a pole instead.
            _, ground, spot, turn, curb = best
            self.places.remove(place)
            grounds.append(ground)
            self.stations.append((place, spot(0, curb + 8), spot(7.5, curb + 1.0), spot(0, curb + 3.4), turn))
        self.station_ground = unary_union(grounds)
        self.clear = unary_union([self.clear, self.station_ground.buffer(0.8, join_style="mitre")])
        self.buildings = [b for b in self.buildings if b["shape"].intersection(self.station_ground).area < 1.0]
        print(f"{len(self.stations)} gas stations")

    def plan_platforms(self):
        """The long platforms of the bus line. In the map they are plain buildings next to the bus lane."""
        lanes = Near([r for r in self.roads if r["kind"] == "busway"], lambda r: r["line"])
        self.platforms, others = [], []
        for building in self.buildings:
            shape, center = building["shape"], building["shape"].centroid
            corners = list(shape.minimum_rotated_rectangle.exterior.coords)
            sides = sorted([(math.dist(a, b), a, b) for a, b in zip(corners[:2], corners[1:3])])
            near = lanes.around(center, 14) if 3.8 < sides[0][0] < 5.8 and 46 < sides[1][0] < 50 else []
            if not near:
                others.append(building)
                continue
            line = min(near, key=lambda r: r["line"].distance(center))["line"]
            lane = line.interpolate(line.project(center))
            _, a, b = sides[1]
            out = ((b[1] - a[1]) / sides[1][0], (a[0] - b[0]) / sides[1][0])
            if out[0] * (lane.x - center.x) + out[1] * (lane.y - center.y) < 0:
                out = (-out[0], -out[1])
            self.platforms.append((shape, center.x, center.y, math.atan2(-out[1], out[0])))
        self.buildings = others
        print(f"{len(self.platforms)} platforms of the bus line")

    def bake_places(self):
        """Signs with parody names where OpenStreetMap has a business or a public place."""
        self.place_count, self.pole_signs = Counter(), defaultdict(list)
        for shape, x, z, turn in self.platforms:
            if self.inside.contains(shape.centroid):
                self.put("mexibus", x, z, turn, CURB)
        for place, center, pole, front, turn in self.stations:
            self.put("gas_station", *center, turn, CURB)
            self.add_place(place, *pole, turn + math.pi / 2, 3.4, 5.6, ON_POLE)
            self.add_place(place, *front, turn, 3.5, 4.66, FLAT_ON_WALL)
            self.place_count[place["sign"]] -= 1
        houses = [(key, i, row) for key, layers in self.layers.items() for i, row in enumerate(layers.get("lots", ()))]
        fronts = Near(houses, lambda h: Point(h[2][0], h[2][1]))
        walls = Near([b for b in self.buildings if b["tags"]["building"] != "roof"], lambda b: b["shape"])
        used, slots = set(), {}
        for place in self.places:
            point = place["at"]
            inside = [b for b in walls.around(point, 6) if b["shape"].distance(point) < 4]
            if inside:
                building = min(inside, key=lambda b: b["shape"].distance(point))
                key = (building["id"], place["size"])
                if key not in slots:
                    slots[key] = self.wall_slots(building, place["size"])
                free = [s for s in slots[key] if all(math.dist(s[:2], o) > (place["size"] + 7) / 2 for o in slots.get(building["id"], ()))]
                if free:
                    slot = min(free, key=lambda s: math.dist(s[:2], (point.x, point.y)) + 3 * s[5])
                    slots.setdefault(building["id"], []).append(slot[:2])
                    self.add_place(place, *slot[:5], ON_WALL)
                    continue
            near = [h for h in fronts.around(point, 28) if h[:2] not in used] if place["shape"] is None else []
            if near:
                key, i, row = min(near, key=lambda h: math.dist(h[2][:2], (point.x, point.y)))
                used.add((key, i))
                x, z, turn, width, depth, floors, variant = row
                self.layers[key]["lots"][i] = (x, z, turn, width, depth, SHOP * 2 + min(max(int(floors) % SHOP, 2), 4), variant)
                self.add_place(place, x, z, turn, min(width - 0.5, 7.6), 2.95, ON_WALL)
                continue
            # No wall to hang it on, so it gets a post at the curb.
            edge = nearest_points(self.near_roads.closest(point)["line"], place["shape"] or point)[1]
            road = self.near_roads.closest(edge)["line"]
            d = self.direction(road, road.project(edge))
            for shift in (0, 4, -4, 8, -8, 12, -12):
                corner = self.curb_near(Point(edge.x + d[0] * shift, edge.y + d[1] * shift))
                if corner is not None and self.room_for_post(corner) and corner.distance(edge) < 40:
                    break
            else:
                self.place_count["none"] += 1
                continue
            road = self.near_roads.closest(corner)
            d = self.direction(road["line"], road["line"].project(corner))
            self.add_place(place, corner.x, corner.y, math.atan2(d[0], d[1]), 2.6, 3.9, ON_POLE)

    def room_for_post(self, at):
        """True when no other post, light or building is close."""
        if self.in_building(at.x, at.y) or self.marks.around(at, 3.0):
            return False
        i, j = self.key(at.x, at.y)
        posts = [r[:2] for kind in ("poles", "signals") for r in self.layers[(i, j)].get(kind, ())]
        posts += [(i * CHUNK + s[0], j * CHUNK + s[1]) for s in self.signs[(i, j)]] + self.pole_signs[(i, j)]
        return all(math.dist(p, (at.x, at.y)) > 2.6 for p in posts)

    def add_place(self, place, x, z, turn, width, low, hang):
        self.place_count[place["sign"]] += 1
        self.add("places", x, z, (x, z, turn, place["sign"], width, low, hang))
        if hang == ON_POLE:
            self.pole_signs[self.key(x, z)].append((x, z))
        who = self.place_people.get(place["kind"])
        if who and hang == ON_WALL:
            px, pz = x + math.sin(turn) * 0.9 + math.cos(turn) * 1.6, z + math.cos(turn) * 0.9 - math.sin(turn) * 1.6
            if not self.on_asphalt(px, pz):
                self.add("people", px, pz, (px, pz, turn + math.pi, self.style["people"].index(who), 0.0))

    def wall_slots(self, building, size):
        """Places for a sign on a mapped building, best on the walls that look at a street."""
        height, found = self.height_of(building), []
        for piece in polygons(building["shape"].simplify(0.1)):
            for segment in ring_segments(piece, 1000.0):
                a, b = segment[:2], segment[2:]
                length = math.dist(a, b)
                width = min(size, length - 0.6, (height - 2.9) * 3.6)
                if width < 2.4:
                    continue
                d = ((b[0] - a[0]) / length, (b[1] - a[1]) / length)
                count = max(1, int(length / (size + 0.8)))
                for i in range(count):
                    x, z = (a[k] + d[k] * length * (i + 0.5) / count for k in (0, 1))
                    out = (-d[1], d[0])
                    # Another building right in front would hide it.
                    if any(s.contains(Point(x + out[0] * 1.6, z + out[1] * 1.6)) for s in self.near_buildings.around(Point(x, z), 3)):
                        continue
                    street = self.near_asphalt.union(Point(x, z).buffer(30))
                    away = min(street.distance(Point(x + out[0], z + out[1])) if not street.is_empty else 30.0, 30.0)
                    low = height - 0.5 - width / 4 if size > 7 else min(3.0, height - 0.4 - width / 4)
                    found.append((x, z, math.atan2(out[0], out[1]), width, low, away))
        return found

    @staticmethod
    def height_of(building):
        info = building["tags"]
        try:
            return float(info.get("height", "").split()[0])
        except (ValueError, IndexError):
            levels = info.get("building:levels", "")
            return min(int(levels), 30) * 3.0 if levels.isdigit() and int(levels) > 0 else 7.0 if building["shape"].simplify(0.1).area > 900 else 5.8

    def replaced(self, shape):
        """True for a mapped building that a landmark model already shows."""
        return any(shape.intersection(mark["clear"]).area > 0.3 * shape.area for mark in self.landmarks if not mark["keep"])

    def tile_of_asphalt(self, tile):
        """The streets of one square, with rounded corners. The whole city at once is slow."""
        i, j = tile
        square = box(i * TILE, j * TILE, (i + 1) * TILE, (j + 1) * TILE)
        wide = square.buffer(20, join_style="mitre")
        near = self.near_roads.around(wide.buffer(20, join_style="mitre"))
        road = unary_union([r["line"].buffer(r["width"] / 2) for r in near]).intersection(wide)
        # Rounded corners: grow and shrink the asphalt.
        radius = self.style["corner_radius"]
        rounded = road.buffer(radius).buffer(-radius)
        # Rounding also swallows narrow camellones, so give those back.
        lost = [p for p in polygons(rounded.difference(road)) if p.area > 25]
        return rounded.difference(unary_union(lost)).buffer(0.01).simplify(0.06).intersection(square)

    def on_avenue(self, x, z, out, reach=16.0):
        """True when a wall at x, z looks at a street full of businesses."""
        view = LineString([(x + out[0], z + out[1]), (x + out[0] * reach, z + out[1] * reach)])
        return any(r["kind"] in BUSY_STREETS and r["line"].buffer(r["width"] / 2).intersects(view)
                   for r in self.near_roads.around(view, 14))

    def bake_fences(self):
        """Steel fences around real outlines, open where a street goes through."""
        shapes = {a["id"]: a["shape"] for a in self.areas}
        self.fences = []
        for info in self.style["fences"]:
            line = shapes[str(info["way"])].buffer(-info["in"], join_style="mitre").simplify(0.5).boundary
            closed = [self.near_asphalt.union(line.envelope).buffer(1.2), self.near_buildings.union(line.envelope).buffer(0.3),
                      self.near_paths.union(line.envelope).buffer(1.0)]
            for mark in self.landmarks:
                face = (math.sin(mark["turn"]), math.cos(mark["turn"]))
                if mark["way"] == str(info["way"]):
                    # The main gate, in front of the entrance.
                    closed.append(LineString([(mark["x"], mark["z"]), (mark["x"] + face[0] * 130, mark["z"] + face[1] * 130)]).buffer(info["gate"] / 2))
                elif mark["clear"].intersects(line):
                    closed.append(mark["clear"].buffer(8))
            left = line.difference(unary_union(closed)).intersection(self.area)
            for part in getattr(left, "geoms", [left]):
                if part.is_empty or part.length < 2.5:
                    continue
                self.fences.append(part)
                points = list(part.coords)
                for a, b in zip(points, points[1:]):
                    steps = max(1, math.ceil(math.dist(a, b) / 30))
                    for i in range(steps):
                        p, q = ([a[k] + (b[k] - a[k]) * t / steps for k in (0, 1)] for t in (i, i + 1))
                        self.add("bars", (p[0] + q[0]) / 2, (p[1] + q[1]) / 2, (*p, *q, info["color"]))

    def bake_bardas(self, part, lots):
        """The free walls of schools, plots and factories, and the ads painted on the long ones."""
        free = part.buffer(-0.3, join_style="mitre").boundary.difference(unary_union(lots).buffer(0.8) if lots else Point(0, 0))
        free = free.difference(self.near_buildings.union(part).buffer(0.4))
        for line in getattr(free, "geoms", [free]):
            points = list(line.coords)
            for a, b in zip(points, points[1:]):
                length = math.dist(a, b)
                if length < 2.5:
                    continue
                d = ((b[0] - a[0]) / length, (b[1] - a[1]) / length)
                middle = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
                # Left to right as seen from the street, which is on the outside.
                if part.contains(Point(middle[0] - d[1] * 0.8, middle[1] + d[0] * 0.8)):
                    a, d = b, (-d[0], -d[1])
                count = int(length / 13) or 1
                for i in range(count):
                    at = (i + 0.5) * length / count
                    x, z = a[0] + d[0] * at, a[1] + d[1] * at
                    half = length / count / 2
                    self.add("plots", x, z, (x - d[0] * half, z - d[1] * half, x + d[0] * half, z + d[1] * half))
                    if length >= 10 and self.rng.random() < 0.45 and not self.marks.around(Point(x, z), 6.0):
                        self.add("bardas", x, z, (x - d[0] * 4.24, z - d[1] * 4.24, x + d[0] * 4.24, z + d[1] * 4.24, self.rng.randrange(60)))

    def tidy_all(self):
        """Take out everything that overlaps something else, one square at a time."""
        self.fixed = {key: [r[:2] for kind in ("poles", "signals") for r in layers.get(kind, ())]
                      + [(key[0] * CHUNK + s[0], key[1] * CHUNK + s[1]) for s in self.signs.get(key, ())] + self.pole_signs.get(key, []) for key, layers in self.layers.items()}
        self.loose = {}
        kinds = ("props", "trees", "people")
        for key, layers in self.layers.items():
            self.loose[key] = {kind: layers.pop(kind) for kind in kinds if kind in layers}
        self.loose_keys = sorted(self.loose)
        before = {kind: sum(len(l.get(kind, ())) for l in self.loose.values()) for kind in kinds}
        self.prop_count = 0
        self.spread("tidy", range(len(self.loose_keys)))
        self.removed = {kind: before[kind] - sum(len(l.get(kind, ())) for l in self.layers.values()) for kind in kinds}
        print("overlaps removed:", self.removed)
        gas = list(self.style["props"]).index("gas_station")
        roofs = sum(row[3] == gas for layers in self.layers.values() for row in layers.get("props", ()))
        if roofs != len(self.stations):
            raise SystemExit(f"Only {roofs} of {len(self.stations)} gas stations have a roof")

    def tidy(self, index):
        key = self.loose_keys[index]
        loose = self.loose[key]
        square = box(key[0] * CHUNK, key[1] * CHUNK, (key[0] + 1) * CHUNK, (key[1] + 1) * CHUNK)
        sizes = list(self.style["props"].values())
        houses = [shape for shape, _ in self.near_lots.around(square, 6)]
        taken = [Point(row[0], row[1]).buffer(0.35, 4) for row in self.fixed.get(key, ())]
        taken += [fence.buffer(0.3) for fence in self.fences if fence.intersects(square)]
        walls = STRtree(houses)
        blocked = lambda tree, items, shape: any(items[i].intersection(shape).area > 0.02 for i in tree.query(shape, predicate="intersects"))
        placed = list(taken)
        tree = STRtree(placed)
        fresh = []
        # Big things first: a bush never wins against a kiosk.
        for row in sorted(loose.get("props", ()), key=lambda r: -r[5] * r[6]):
            width, length = sizes[int(row[3])]
            c, s = math.cos(row[2]), math.sin(row[2])
            shape = Polygon([(row[0] + u * c + v * s, row[1] - u * s + v * c)
                             for u, v in ((-width / 2, -length / 2), (width / 2, -length / 2), (width / 2, length / 2), (-width / 2, length / 2))])
            if blocked(walls, houses, shape) or blocked(tree, placed, shape) or any(shape.intersects(o) for o in fresh if o.distance(shape) < 0.05):
                continue
            fresh.append(shape)
            self.add("props", row[0], row[1], row)
            self.prop_count += 1
        placed += fresh
        tree, trunks = STRtree(placed), []
        for row in loose.get("trees", ()):
            x, z, size, shade, kind = row
            crown = {SMALL_TREE: 1.5, BIG_TREE: 2.85 * size, PALM: 2.9 * size, BUSH: 1.25 * size}[kind]
            trunk = Point(x, z).buffer(1.25 * size if kind == BUSH else 0.5, 4)
            if blocked(tree, placed, trunk):
                continue
            if kind == BIG_TREE and blocked(walls, houses, Point(x, z).buffer(crown, 4)):
                kind, crown = SMALL_TREE, 1.5  # A small one may still fit.
            if blocked(walls, houses, Point(x, z).buffer(crown, 4)):
                continue
            trunks.append(trunk)
            self.add("trees", x, z, (x, z, size, shade, kind))
        placed += trunks
        tree = STRtree(placed)
        for x, z, heading, kind, walk in loose.get("people", ()):
            spot = Point(x, z).buffer(0.75 if self.style["people"][int(kind)] == "quinceanera" else 0.4, 4)
            if blocked(walls, houses, spot) or blocked(tree, placed, spot):
                continue
            if walk:
                path = LineString([(x, z), (x - math.sin(heading) * walk, z - math.cos(heading) * walk)]).buffer(0.45)
                if blocked(walls, houses, path) or blocked(tree, placed, path) or self.near_asphalt.union(path).intersects(path):
                    walk = 0.0
            self.add("people", x, z, (x, z, heading, kind, walk))

    def on_asphalt(self, x, z):
        point = Point(x, z)
        return any(shape.distance(point) < 0.15 for shape in self.near_asphalt.around(point, 0.2))

    def in_building(self, x, z, distance=0.6):
        """Some mapped buildings reach the curb. Nothing should stand inside them."""
        point = Point(x, z)
        return any(shape.distance(point) < distance for shape in self.near_buildings.around(point, distance + 0.1))

    def kind_of_block(self, block):
        if block.area < 6 or any(block.contains(p) for p in self.islands):
            return "green"
        if block.intersection(self.near_parks.union(block)).area > 0.35 * block.area:
            return "green"
        thin = block.buffer(-self.style["median_max_width"] / 2).is_empty
        return "green" if thin and self.between_same_road(block) else "houses"

    def bake_any_block(self, index):
        block = self.blocks[index]
        if self.kinds[index] == "green":
            self.bake_green(block)
        else:
            self.bake_block(block)

    def between_same_road(self, block):
        """True for the strip between the two directions of one avenue."""
        near = defaultdict(float)
        ring = block.exterior.buffer(1.0)
        for road in self.near_roads.around(block, 16):
            if road["tags"].get("oneway") == "yes" or road["kind"] == "primary":
                name = road["tags"].get("name", road["id"])
                near[name] += road["line"].buffer(road["width"] / 2 + 0.5).intersection(ring).area
        return bool(near) and max(near.values()) > 0.6 * ring.area

    def bake_green(self, block):
        grass = block.buffer(-0.35).difference(self.near_pads.union(block))
        path = self.near_paths.union(grass).intersection(grass)
        self.add_flat("walk", block.difference(grass))
        water = self.near_water.union(grass).intersection(grass)
        self.add_flat("grass", grass.difference(path).difference(water))
        self.add_flat("water", water.difference(path))
        self.add_flat("path", path)
        self.add_outline("curb", block)
        if block.area < 2500 and self.marks.around(block):
            self.plant_shrubs(block)
        elif self.half_thickness(block) < 5.0:
            self.plant_camellon(block)
        elif self.half_thickness(block) < 15.0 and self.between_same_road(block):
            self.plant_wide_camellon(block, unary_union([path.buffer(1.0), water.buffer(1.0), self.near_buildings.union(block).buffer(3.0)]))
        else:
            self.plant_park(block, unary_union([path.buffer(1.0), water.buffer(1.0), self.near_buildings.union(block).buffer(2.0)]))

    def plant(self, x, z, size, kind):
        spot = Point(x, z)
        if any(floor.contains(spot) for floor in self.floors):
            return
        if kind != BUSH and self.marks.around(spot, 3.0):
            return
        if kind != BUSH and self.views.around(spot, 0.5):
            if self.rng.random() > 0.3:
                return
            size, kind = 0.5, PALM
        self.add("trees", x, z, (x, z, size, self.rng.random(), kind))

    def plant_park(self, block, taken):
        room = block.buffer(-1.6).difference(taken)
        if room.is_empty:
            return
        room = self.furnish(room)
        spacing = self.style["tree_spacing"] * (1.0 if block.area < 30000 else 1.6)
        inside = prep(room)
        west, north, east, south = room.bounds
        for i in range(math.floor(west / spacing), math.ceil(east / spacing)):
            for j in range(math.floor(north / spacing), math.ceil(south / spacing)):
                x = (i + self.rng.uniform(0.15, 0.85)) * spacing
                z = (j + self.rng.uniform(0.15, 0.85)) * spacing
                if inside.contains(Point(x, z)) and self.inside.contains(Point(x, z)):
                    kind = self.rng.choice((SMALL_TREE, BIG_TREE, BIG_TREE))
                    self.plant(x, z, self.rng.uniform(0.85, 1.2), kind)

    def furnish(self, room):
        """Markets, a kiosk and street parties in parks and wide camellones. Decoration."""
        box_ = room.minimum_rotated_rectangle
        if box_.geom_type != "Polygon":
            return room
        c = list(box_.exterior.coords)
        a, b = max(((c[i], c[i + 1]) for i in range(2)), key=lambda e: math.dist(*e))
        length = math.dist(a, b)
        along = ((b[0] - a[0]) / length, (b[1] - a[1]) / length)
        middle = box_.centroid
        taken = []
        for step in range(-int(length / 2 / 34), int(length / 2 / 34) + 1):
            x, z = middle.x + along[0] * step * 34, middle.y + along[1] * step * 34
            name = self.rng.choice(("market", "market", "party", "kiosk", None, None, None, None))
            if name is None or not self.drivable.contains(Point(x, z)) or self.marks.around(Point(x, z), 12.0):
                continue
            scene = self.style["scenes"][name]
            if not room.contains(Point(x, z).buffer(scene["radius"])):
                continue
            # Front toward a long side of the park.
            side = self.rng.choice((-1, 1))
            out = (-along[1] * side, along[0] * side)
            right = (out[1], -out[0])
            for kind, u, v, turn in scene["things"]:
                px, pz = x + right[0] * u + out[0] * v, z + right[1] * u + out[1] * v
                heading = math.atan2(out[0], out[1]) + math.radians(turn)
                if kind in self.style["props"]:
                    self.put(kind, px, pz, heading, CURB)
                else:
                    self.add("people", px, pz, (px, pz, heading, self.style["people"].index(kind), 0.0))
            taken.append(Point(x, z).buffer(scene["radius"] + 1.0))
        return room.difference(unary_union(taken))

    def put(self, kind, x, z, heading, y):
        width, length = self.style["props"][kind]
        self.prop_count += 1
        self.add("props", x, z, (x, z, heading, list(self.style["props"]).index(kind), y, width, length))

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
        """A row of palms in the middle of a strip, with flowers and lamps between them."""
        ring = block.exterior.buffer(1.0)
        near = self.near_roads.around(block, 12)
        if not near:
            return
        road = max(near, key=lambda r: r["line"].buffer(r["width"] / 2 + 0.6).intersection(ring).area)
        step = self.style["camellon_spacing"] / 2
        for i in range(int(road["line"].length / step)):
            p, d = road["line"].interpolate(i * step), self.direction(road["line"], i * step)
            across = LineString([(p.x - d[1] * 26, p.y + d[0] * 26), (p.x + d[1] * 26, p.y - d[0] * 26)])
            cut = across.intersection(block)
            if cut.is_empty or cut.geom_type != "LineString" or not 2.4 < cut.length < 14:
                continue
            middle = cut.interpolate(0.5, normalized=True)
            # Stay clear of the ends, where cars cross and need to see.
            if block.exterior.distance(middle) < cut.length * 0.4 or not self.inside.contains(middle):
                continue
            if i % 6 == 3 and road["kind"] in BUSY_STREETS:
                self.put("street_lamp", middle.x, middle.y, math.atan2(-d[0], -d[1]), CURB)
            elif i % 2:
                self.plant(middle.x, middle.y, self.rng.uniform(0.9, 1.2), BUSH)
            else:
                self.plant(middle.x, middle.y, self.rng.uniform(0.9, 1.25), PALM)

    def plant_wide_camellon(self, block, taken):
        """A camellón as wide as a park: a row of palms along each side, and scenes between them."""
        ring = block.buffer(-2.6)
        for part in polygons(ring):
            count = int(part.exterior.length / self.style["camellon_spacing"])
            for i in range(count):
                p = part.exterior.interpolate((i + 0.5) * part.exterior.length / count)
                if taken.contains(p) or not self.inside.contains(p):
                    continue
                if i % 5 == 4:
                    edge = nearest_points(block.exterior, p)[0]
                    self.put("street_lamp", p.x, p.y, math.atan2(-(edge.y - p.y), edge.x - p.x), CURB)
                else:
                    self.plant(p.x, p.y, self.rng.uniform(0.85, 1.25), PALM)
        room = block.buffer(-5.0).difference(taken)
        if not room.is_empty:
            room = self.furnish(room)
            inside = prep(room)
            west, north, east, south = room.bounds
            for _ in range(int(room.area / 60)):
                x, z = self.rng.uniform(west, east), self.rng.uniform(north, south)
                if inside.contains(Point(x, z)):
                    self.plant(x, z, self.rng.uniform(0.8, 1.2), self.rng.choice((BUSH, BUSH, PALM)))

    def bake_block(self, block):
        paths = self.near_paths.union(block)
        path = paths.intersection(block)
        open_ground = self.near_open.union(block)
        edge = block.buffer(-0.35)
        water = self.near_water.union(block).intersection(edge)
        pads = self.near_pads.union(block)
        path = path.difference(pads)
        green = self.near_green.union(block).intersection(edge).difference(water).difference(path).difference(pads)
        self.add_flat("walk", block.difference(path).difference(green).difference(water))
        self.add_flat("grass", green)
        self.add_flat("water", water)
        self.add_flat("path", path)
        self.add_outline("curb", block)
        inner = block.buffer(-self.style["sidewalk"], join_style="mitre").difference(paths.buffer(0.5))
        inner = inner.difference(self.clear)
        # Customers must get in, so there is no wall in front of shops and markets.
        inner = inner.difference(self.near_markets.union(block).buffer(6, join_style="mitre"))
        taken = unary_union([self.near_buildings.union(block), open_ground])
        for part in polygons(inner):
            if part.area < 25:
                continue
            if self.near_no_wall.union(part).intersection(part).area > 0.4 * part.area:
                continue
            self.add_outline("collision", part)
            self.add_outline("fence", part.buffer(-0.3, join_style="mitre"))
            self.bake_bardas(part, self.fill_lots(part, taken))

    def fill_lots(self, inner, taken):
        """Place houses along the edges of a block, longest edges first."""
        outline = orient(inner.simplify(0.6), sign=-1.0)
        free = inner.buffer(0.35).difference(taken)
        if free.is_empty:
            return []
        prepared, wide = prep(free), prep(inner.buffer(0.1))
        half_width = self.half_thickness(inner)
        depth_limit = min(self.style["lot_depth"] * 1.25, half_width)
        edges = []
        for ring in (outline.exterior, *outline.interiors):
            points = list(ring.coords)
            edges += [(a, b) for a, b in zip(points, points[1:]) if math.dist(a, b) > 5]
        placed, self.fresh = [], []
        for a, b in sorted(edges, key=lambda e: -math.dist(*e)):
            length = math.dist(a, b)
            along = ((b[0] - a[0]) / length, (b[1] - a[1]) / length)
            inward = (along[1], -along[0])  # The street is on the other side.
            if not wide.contains(Point((a[0] + b[0]) / 2 + inward[0], (a[1] + b[1]) / 2 + inward[1])):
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
                    small = lot.buffer(-0.3)
                    if prepared.contains(lot.buffer(-0.45)) and not any(small.intersects(o) for o in placed):
                        placed.append(lot)
                        self.add_lot(a, along, inward, position + width / 2, width, depth, lot)
                        break
                else:
                    step = 2.0
                position += step
        for lot, floors, variant in self.fresh:
            self.bake_sides(inner, lot, floors, variant, placed)
        return placed

    def bake_sides(self, inner, lot, floors, variant, placed):
        """The side walls of a house that can be seen from the street: at corners and next to open plots."""
        p = list(lot.exterior.coords)[:4]
        for front, back, other in ((p[0], p[3], p[1]), (p[1], p[2], p[0])):
            depth, width = math.dist(front, back), math.dist(front, other)
            out = ((front[0] - other[0]) / width, (front[1] - other[1]) / width)
            spots = [Point(front[0] + (back[0] - front[0]) * t + out[0] * 0.8, front[1] + (back[1] - front[1]) * t + out[1] * 0.8) for t in (0.12, 0.5)]
            if any(o is not lot and any(o.contains(s) for s in spots) for o in placed) or any(self.near_buildings.union(s).contains(s) for s in spots):
                continue
            street = not inner.contains(Point(spots[1].x + out[0] * 1.5, spots[1].y + out[1] * 1.5))
            # Left to right as seen from outside.
            d = ((back[0] - front[0]) / depth, (back[1] - front[1]) / depth)
            a, b = (front, back) if -d[1] * out[0] + d[0] * out[1] > 0 else (back, front)
            self.add("sides", *lot.centroid.coords[0], (*a, *b, floors, variant, 1.0 if street else 0.0))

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
        self.fresh.append((shape, floors, variant))
        if self.rng.random() < 0.8 and self.on_avenue(x, z, (-inward[0], -inward[1])):
            floors += SHOP
        self.add("lots", x, z, (x, z, angle, width, depth, floors, variant))

    def bake_building(self, index):
        building = self.buildings[index]
        info, shape = building["tags"], building["shape"].simplify(0.1)
        height = self.height_of(building)
        # The map says which businesses are in here, so no invented sign.
        known = any(p["shape"] is None and building["shape"].distance(p["at"]) < 4 for p in self.near_places.around(building["shape"], 4))
        x, z = shape.representative_point().coords[0]
        open_roof = info.get("building") == "roof"
        color = self.rng.randrange(8)
        look = OPEN_ROOF if open_roof else self.look_of(info, shape)
        if look == NICHES:
            height = 4.0
        for piece in polygons(shape):
            for segment in ring_segments(piece, 40.0):
                a, b = segment[:2], segment[2:]
                length = math.dist(a, b)
                d = ((b[0] - a[0]) / max(length, 0.01), (b[1] - a[1]) / max(length, 0.01))
                middle = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
                beside = Point(middle[0] - d[1] * 1.2, middle[1] + d[0] * 1.2)
                blind = not open_roof and self.near_buildings.union(beside).contains(beside)
                row = [*segment, height, color, BLIND if blind else look, 0.0]
                self.add("building_walls", x, z, row)
                if open_roof or known or length < 9 or height < 5 or look in (SCHOOL, CHURCH, NICHES) or info.get("building") == "house":
                    continue
                # A sign over the windows of every big wall that looks at an avenue.
                if self.on_avenue(*middle, (-d[1], d[0]), 22.0):
                    half = min(length * 0.42, 6.0, (height - 0.6) * 0.62)
                    row[7] = half  # Windows leave room for the sign.
                    low = height - 0.55 - half * 0.5
                    self.add("big_signs", x, z, (middle[0] - d[0] * half, middle[1] - d[1] * half, middle[0] + d[0] * half,
                                                 middle[1] + d[1] * half, self.rng.randrange(1 << 12), low))
            for px, pz in triangles(piece):
                self.add("building_roofs", x, z, (px, height, pz))
            if not open_roof:
                self.add_outline("collision", piece)
                self.lots.append((piece, height))

    def look_of(self, info, shape):
        """The kind of wall, from the tags of the building or of the land around it."""
        if self.near_graves.union(shape).contains(shape.representative_point()):
            return NICHES
        names = [info.get(k) for k in ("building", "amenity", "office")] + (["shop"] if "shop" in info else [])
        for kind, known in WALL_OF.items():
            if any(name in known for name in names):
                return kind
        middle = shape.representative_point()
        for kind, near in self.near_kinds.items():
            if near.union(middle).contains(middle):
                return kind
        return WAREHOUSE if shape.area > 900 and "building:levels" not in info else HOME

    def bake_shadows(self, index):
        """Cartoon shadows: each footprint swept along the sun direction."""
        i, j = self.keys[index]
        square = (i * CHUNK, j * CHUNK, (i + 1) * CHUNK, (j + 1) * CHUNK)
        sweeps, solid = [], []
        for shape, height in self.near_lots.around(box(*square), 40):
            height = min(height, 24.0)
            dx, dz = -SUN[0] / SUN[1] * height, -SUN[2] / SUN[1] * height
            hull = shape.convex_hull
            sweeps.append(MultiPoint([*hull.exterior.coords, *translate(hull, dx, dz).exterior.coords]).convex_hull.buffer(0.03))
            solid.append(shape)
        shadow = clip_by_rect(unary_union(sweeps).buffer(0), *square).intersection(self.region)
        shadow = shadow.difference(unary_union(solid).buffer(-0.2)).simplify(0.08)
        blocks = self.near_blocks.union(box(*square))
        self.add_flat("shadow_walk", shadow.intersection(blocks))
        self.add_flat("shadow_road", shadow.difference(blocks))

    def bake_paint(self):
        """Lane lines and zebra crossings, kept out of junctions."""
        clear = unary_union([Point(self.nodes[r]).buffer(9) for r in self.junctions])
        crossings = [Point(self.nodes[r]) for r, t in self.node_tags.items() if t.get("highway") == "crossing"]
        for point in crossings:
            road = self.near_roads.closest(point)
            if road["line"].distance(point) > 1.0 or not self.inside.contains(point):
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
            if road["kind"] in ("service", "residential", "living_street", "unclassified", "track", "busway"):
                continue
            lanes = int(road["tags"].get("lanes", "2")) if road["tags"].get("lanes", "2").isdigit() else 2
            for lane in range(1, lanes):
                offset = lane * road["width"] / lanes - road["width"] / 2
                at = 3.0
                while at < road["line"].length - 3:
                    p, d = road["line"].interpolate(at), self.direction(road["line"], at)
                    x, z = p.x - d[1] * offset, p.y + d[0] * offset
                    if not inside.contains(p) and self.inside.contains(Point(x, z)):
                        self.add("paint", x, z, (x, z, math.atan2(-d[0], -d[1]), 0.15, 2.4))
                    at += 7.0

    @staticmethod
    def direction(line, at):
        a, b = line.interpolate(max(at - 0.5, 0)), line.interpolate(min(at + 0.5, line.length))
        length = math.dist((a.x, a.y), (b.x, b.y)) or 1.0
        return (b.x - a.x) / length, (b.y - a.y) / length

    def bake_road(self, index):
        self.bake_street_things(index)
        self.bake_props(index)

    def bake_street_things(self, number):
        """Poles with wires, topes, potholes and paper flags."""
        road = self.roads[number]
        line = road["line"]
        if road["kind"] not in ("residential", "tertiary", "unclassified", "living_street") or line.length < 25:
            return
        last = None
        at = 6.0
        while at < line.length:
            p, d = line.interpolate(at), self.direction(line, at)
            offset = road["width"] / 2 + 0.55
            x, z = p.x - d[1] * offset, p.y + d[0] * offset
            if self.on_asphalt(x, z) or self.in_building(x, z, 0.3) or not self.inside.contains(Point(x, z)):
                at += 4.0
                continue
            self.add("poles", x, z, (x, z, math.atan2(-d[0], -d[1]), 1.0 if self.rng.random() < 0.3 else 0.0))
            if last and math.dist(last, (x, z)) < 60:
                self.add("wires", x, z, (*last, x, z))
            last = (x, z)
            at += self.style["pole_spacing"]
        if road["kind"] != "residential" or line.length < 90:
            return
        for fraction in (0.33, 0.67):
            if self.rng.random() < 0.3:
                self.add_across("topes", road, fraction, number)
        if self.rng.random() < 0.12:
            self.add_across("flags", road, self.rng.uniform(0.4, 0.6), number)
        for _ in range(int(line.length / 120)):
            if self.rng.random() < 0.35:
                p = line.interpolate(self.rng.uniform(15, line.length - 15))
                d = self.direction(line, line.project(p))
                side = self.rng.uniform(-0.3, 0.3) * road["width"]
                x, z = p.x - d[1] * side, p.y + d[0] * side
                if not self.busy[10].contains(p) and self.inside.contains(p):
                    self.add("potholes", x, z, (x, z, self.rng.uniform(0.55, 0.95)))

    def curb_near(self, point):
        """Where a post can stand near a point: just inside the closest curb."""
        found = []
        for block in self.near_blocks.around(point, 40):
            if block.area > 40:
                if id(block) not in self.shrunk:
                    self.shrunk[id(block)] = block.buffer(-0.45)
                ground = self.shrunk[id(block)]
                if not ground.is_empty:
                    found.append(nearest_points(ground, point)[0])
        return min(found, key=point.distance, default=None)

    def bake_corners(self):
        """Traffic lights, bus stops and street names, all from the map."""
        for ref, info in self.node_tags.items():
            kind = info.get("highway")
            point = Point(self.nodes[ref])
            if kind not in ("traffic_signals", "bus_stop") or not self.inside.contains(point):
                continue
            road = self.near_roads.closest(point)
            d = self.direction(road["line"], road["line"].project(point))
            corner = self.curb_near(point)
            if corner is None:
                continue
            if kind == "traffic_signals":
                turn = math.atan2(-d[0], -d[1])
                # The arm reaches toward local -X, so turn it over the street.
                middle = nearest_points(road["line"], corner)[0]
                if (middle.x - corner.x) * -math.cos(turn) + (middle.y - corner.y) * math.sin(turn) < 0:
                    turn += math.pi
                self.add("signals", corner.x, corner.y, (corner.x, corner.y, turn))
            else:
                # Move it to the closest curb, facing the street.
                asphalt = self.near_asphalt.union(corner.buffer(30))
                near = nearest_points(asphalt, corner)[0]
                away = near.distance(corner)
                if away < 0.05:
                    continue
                out = ((near.x - corner.x) / away, (near.y - corner.y) / away)
                corner = Point(near.x - out[0] * 0.6, near.y - out[1] * 0.6)
                if self.in_building(corner.x - out[0] * 0.5, corner.y - out[1] * 0.5, 1.0):
                    continue
                self.put("bus_stop", corner.x - out[0] * 0.5, corner.y - out[1] * 0.5, math.atan2(*out), CURB)
        meeting = defaultdict(dict)
        for road in self.roads:
            name = road["tags"].get("name")
            for ref in dict.fromkeys(road["refs"]) if name else ():
                at = road["line"].project(Point(self.nodes[ref]))
                d = self.direction(road["line"], at)
                meeting[ref].setdefault(name, round(math.atan2(-d[0], -d[1]), 3))
        for ref in self.junctions:
            names = list(meeting[ref].items())[:2]
            if len(names) < 2 or not self.inside.contains(Point(self.nodes[ref])):
                continue
            corner = self.curb_near(Point(self.nodes[ref]))
            if corner is not None:
                i, j = key = self.key(corner.x, corner.y)
                self.signs[key].append([round(corner.x - i * CHUNK, 2), round(corner.y - j * CHUNK, 2), names])

    def bake_props(self, number):
        """Parked vehicles, stalls, things on the sidewalk, and people. Decoration."""
        road = self.roads[number]
        line = road["line"]
        quiet = road["kind"] in ("residential", "living_street")
        if not quiet and road["kind"] not in ("tertiary", "secondary", "primary") or line.length < 40:
            return
        at, last = 14.0, -99.0
        while at < line.length - 14:
            p, d = line.interpolate(at), self.direction(line, at)
            side = self.rng.choice((-1, 1))
            # Traffic keeps to the right, and so do parked cars.
            heading = math.atan2(-d[0], -d[1]) + (math.pi if side < 0 else 0.0)
            roll = self.rng.random()
            if not self.busy[13].contains(p) and self.drivable.contains(p) and not self.marks.around(p, 12.0):
                curb = road["width"] / 2
                place = lambda offset: (p.x - d[1] * offset * side, p.y + d[0] * offset * side)
                on_walk = lambda x, z: not self.on_asphalt(x, z) and not self.in_building(x, z) and self.inside.contains(Point(x, z))
                if quiet and roll < 0.34 and road["width"] > 6 and at - last > 9:
                    kind = self.rng.choice(self.style["parked"])
                    width = self.style["props"][kind][0]
                    turn = math.pi / 2 if kind in self.style["stands"] else 0.0
                    deep = self.style["props"][kind][1] if turn else width
                    self.put(kind, *place(curb - deep / 2 - 0.1), heading - turn, 0.0)
                    last = at
                elif quiet and roll < 0.48:
                    kind = self.rng.choice(self.style["on_sidewalk"])
                    x, z = place(curb + 1.35)
                    if on_walk(x, z):  # These face the street, so turn them a quarter.
                        self.put(kind, x, z, heading - math.pi / 2, CURB)
                elif not quiet and roll < 0.05:
                    x, z = place(curb + 1.0)
                    if on_walk(x, z):  # The sign faces along the street.
                        self.put("totem", x, z, heading, CURB)
                elif roll < 0.8:
                    x, z = place(curb + 1.35)
                    if on_walk(x, z):
                        kind = self.style["people"].index(self.rng.choice(self.style["walkers"]))
                        self.add("people", x, z, (x, z, heading, kind, self.rng.choice((0.0, 5.0, 7.0))))
            at += self.rng.uniform(9, 17)

    def add_across(self, layer, road, fraction, number):
        line = road["line"]
        p = line.interpolate(fraction, normalized=True)
        d = self.direction(line, fraction * line.length)
        near_other = any(i != number for i in self.others.query(p.buffer(9), predicate="intersects"))
        if not near_other and not self.busy[10].contains(p) and self.inside.contains(p):
            self.add(layer, p.x, p.y, (p.x, p.y, math.atan2(-d[0], -d[1]), road["width"]))

    def spawn(self):
        """A start on the road, about 110 m from the center and driving toward it."""
        best = None
        for road in self.near_roads.around(Point(0, 0), 200):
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
        edge = self.area.exterior
        self.add_outline("edge", self.area)
        for road in self.roads:
            if road["kind"] == "service" or not road["line"].intersects(edge):
                continue
            crossing = road["line"].intersection(edge)
            for p in getattr(crossing, "geoms", [crossing]):
                if p.geom_type == "Point" and not p.is_empty:
                    d = self.direction(road["line"], road["line"].project(p))
                    self.add("barriers", p.x, p.y, (p.x, p.y, math.atan2(-d[0], -d[1]), road["width"]))

    def bake_names(self):
        for road in self.roads:
            name = road["tags"].get("name")
            if not name:
                continue
            points = [(round(x, 1), round(z, 1)) for x, z in road["line"].simplify(0.5).coords]
            steps = [road["line"].interpolate(min(i * 20, road["line"].length)) for i in range(int(road["line"].length / 20) + 2)]
            for key in dict.fromkeys(self.key(p.x, p.y) for p in steps if self.inside.contains(p)):
                self.names[key].append([name, round(road["width"], 1), [v for point in points for v in point]])

    # Files -------------------------------------------------------------------

    def write(self):
        out = self.args.out
        out.mkdir(parents=True, exist_ok=True)
        for old in out.glob("chunk_*.bin"):
            old.unlink()
        chunks, total = [], 0
        for i, j in self.keys:
            header, blob = {"names": self.names[(i, j)], "signs": self.signs[(i, j)], "layers": {}}, b""
            for layer, rows in sorted(self.layers[(i, j)].items()):
                if not rows:
                    continue
                data = np.array(rows, dtype=np.float64)
                # Positions are relative to the chunk corner, for precision.
                if layer in FLAT or layer == "building_roofs":
                    data[:, 0] -= i * CHUNK
                    data[:, 2] -= j * CHUNK
                else:
                    for column in (0, 2) if layer in ("wires", "building_walls", *STRIPS) else (0,):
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
            "spawn": self.spawn(),
            "prop_kinds": list(self.style["props"]), "people_kinds": self.style["people"],
            "landmarks": [{k: mark[k] for k in ("id", "x", "z", "turn", "stop")} for mark in self.landmarks], "chunks": chunks,
        }
        (out / "index.json").write_text(json.dumps(index, ensure_ascii=False, separators=(",", ":")) + "\n")
        self.write_overview()
        print(f"{len(chunks)} chunks, {total / 1024:.0f} KB")

    def write_overview(self):
        """Simple outlines for the map screen: the municipality, the big green areas and the water."""
        def outlines(shapes, smallest):
            out = []
            for shape in polygons(unary_union([s.buffer(0) for s in shapes]).intersection(self.border)):
                line = Polygon(shape.exterior).buffer(6).buffer(-6).simplify(6)
                for part in polygons(line):
                    if part.area > smallest:
                        out.append([round(v) for point in list(part.exterior.coords)[:-1] for v in point])
            return out
        areas = [a for a in self.areas if "building" not in a["tags"]]
        data = {
            "attribution": "© OpenStreetMap contributors, Open Database License (ODbL) 1.0",
            "border": outlines([self.border], 0),
            "green": outlines([a["shape"] for a in areas if tagged(a, GREEN)], 2500),
            "water": outlines([a["shape"] for a in areas if a["tags"].get("natural") == "water"], 800),
        }
        (self.args.out / "overview.json").write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n")

    def write_report(self):
        count = lambda layer: sum(len(c[layer]) for c in self.layers.values() if layer in c)
        place = lambda x, z: "{:.5f}, {:.5f}".format(*self.projection.to_geo(x, z))
        area = prep(self.area)
        roads = [r for r in self.roads if area.contains(r["line"].interpolate(0.5, normalized=True))]
        lines = [
            "# Map report", "",
            "Written by `tools/osm/bake.py`. Do not edit it by hand.", "",
            "Data: © OpenStreetMap contributors, Open Database License 1.0.", "",
            "## From OpenStreetMap", "",
            f"- The municipality: {self.border.area / 1e6:.1f} km²",
            f"- {sum(r['line'].length for r in roads) / 1000:.0f} km of streets, {len({r['tags'].get('name') for r in roads} - {None})} different names",
            f"- {len(self.buildings)} mapped buildings, {self.kinds.count('green')} camellones, parks and islands",
            f"- {count('signals')} traffic lights", "",
            "## Businesses and public places", "",
            "The positions are from OpenStreetMap. The names are parodies from `tools/osm/places.json`. Small businesses never "
            "show their real name. Something without a building in the map is on the closest house, up to 28 m away.", "",
            "| Sign in the game | How many |", "|---|---|",
            *[f"| {self.place_names[s - 23]} | {n} |" for s, n in self.place_count.most_common() if s != "none" and s >= 23],
            f"| Invented local shops | {sum(n for s, n in self.place_count.items() if s != 'none' and s < 23)} |", "",
            f"{len(self.stations)} gas stations have a roof and pumps. {self.place_count['none']} places had no room for a sign.", "",
            "## Generated, not from the map", "",
            f"- {count('lots')} houses, along the real blocks",
            f"- {count('trees')} trees, palms and bushes, {count('poles')} poles, {count('topes')} topes, {count('potholes')} potholes",
            f"- {self.prop_count} parked vehicles, stalls and things on the sidewalk, {count('people')} people", "",
            "These numbers include a strip of scenery 300 m wide outside the municipality.", "",
            "## Please verify", "",
            f"Widths of streets are estimates. {sum('width' in r['tags'] for r in roads)} of {len(roads)} pieces of street have a "
            f"width in OpenStreetMap. The others use {self.style['road_width']['residential']} m of asphalt for residential "
            f"streets, and {self.style['sidewalk']} m sidewalks.", "",
            f"{sum(r['tags'].get('bridge', 'no') != 'no' for r in roads)} pieces of street are bridges. The game draws them on the ground for now.", "",
            "### Blocks that are too wide", "",
            "A normal block is about 40 m wide. These are much wider and the map has nothing inside, so a street, school or "
            "park may be missing. What is really there? The 25 largest:", "",
            "| Center | Width | Streets around it |", "|---|---|---|"]
        wide = []
        for block, kind in zip(self.blocks, self.kinds):
            if kind == "green" or block.area < 4000 or not area.contains(block):
                continue
            thickness = 2 * self.half_thickness(block)
            if thickness > self.style["wide_block"]:
                mapped = block.intersection(unary_union([self.near_buildings.union(block), self.near_open.union(block)])).area
                if mapped < 0.2 * block.area:
                    wide.append((thickness, block))
        for thickness, block in sorted(wide, key=lambda w: -w[1].area)[:25]:
            center = block.representative_point()
            around = sorted({r["tags"]["name"] for r in self.near_roads.around(block, 12) if "name" in r["tags"]
                             and r["line"].buffer(r["width"] / 2 + 1).intersection(block).area > 15})
            more = f" and {len(around) - 5} more" if len(around) > 5 else ""
            lines.append(f"| {place(center.x, center.y)} | {thickness:.0f} m | {', '.join(around[:5])}{more} |")
        nameless = [r for r in roads if not r["tags"].get("name") and r["kind"] not in ("service", "track", "busway") and r["line"].length > 60]
        lines += ["", "### Streets without a name", "",
                  f"{len(nameless)} pieces longer than 60 m have no name in the map. The 40 longest:", "",
                  "| Kind | Position | Length | OpenStreetMap way |", "|---|---|---|---|"]
        for road in sorted(nameless, key=lambda r: -r["line"].length)[:40]:
            p = road["line"].interpolate(0.5, normalized=True)
            lines.append(f"| {road['kind']} | {place(p.x, p.y)} | {road['line'].length:.0f} m | {road['id']} |")
        self.args.report.write_text("\n".join(lines) + "\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--extract", type=Path, required=True)
    parser.add_argument("--lat", type=float, required=True)
    parser.add_argument("--lon", type=float, required=True)
    parser.add_argument("--relation", type=int, required=True, help="OpenStreetMap relation of the municipality")
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--report", type=Path, required=True)
    baker = Baker(parser.parse_args())
    baker.bake()
    baker.write()
    return baker


if __name__ == "__main__":
    main()
