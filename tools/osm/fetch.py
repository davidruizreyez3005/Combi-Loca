#!/usr/bin/env python3
"""Download OpenStreetMap data around a point and save it as one compressed file.

The area is split into small tiles. Each tile is cached in tools/osm/cache, so an
interrupted download continues where it stopped.

Example:
  python3 tools/osm/fetch.py --lat 19.400065 --lon -99.028793 --half-size 800 \
      --out tools/osm/extracts/coyote.osm.gz

Data: (c) OpenStreetMap contributors, Open Database License 1.0.
"""
import argparse
import gzip
import math
import time
import urllib.error
import urllib.request
import xml.etree.ElementTree as ET
from pathlib import Path

from project import Projection

API = "https://api.openstreetmap.org/api/0.6/map?bbox={:.6f},{:.6f},{:.6f},{:.6f}"
CACHE = Path(__file__).parent / "cache"
AGENT = "osm-map-baker/0.2"


def download(box):
    path = CACHE / ("_".join(f"{v:.6f}" for v in box) + ".osm")
    if path.exists():
        return path.read_bytes()
    for attempt in range(5):
        try:
            request = urllib.request.Request(API.format(*box), headers={"User-Agent": AGENT})
            with urllib.request.urlopen(request, timeout=60) as response:
                data = response.read()
            ET.fromstring(data)  # A cut-off file must not enter the cache.
            path.write_bytes(data)
            time.sleep(1)  # Be gentle with a volunteer-run server.
            return data
        except (urllib.error.URLError, TimeoutError, ConnectionError, ET.ParseError) as error:
            print(f"  attempt {attempt + 1} failed: {error}")
            time.sleep(5 * (attempt + 1))
    raise SystemExit("The download failed. Run the command again later to continue.")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--lat", type=float, required=True)
    parser.add_argument("--lon", type=float, required=True)
    parser.add_argument("--half-size", type=float, required=True, help="meters from the center to each side")
    parser.add_argument("--tile", type=float, default=800.0, help="tile size in meters")
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()

    CACHE.mkdir(exist_ok=True)
    projection = Projection(args.lat, args.lon)
    steps = math.ceil(2 * args.half_size / args.tile)
    size = 2 * args.half_size / steps
    found = {}
    for row in range(steps):
        for column in range(steps):
            x = -args.half_size + column * size
            z = -args.half_size + row * size
            north, west = projection.to_geo(x, z)
            south, east = projection.to_geo(x + size, z + size)
            print(f"tile {row * steps + column + 1} of {steps * steps}")
            for item in ET.fromstring(download((west, south, east, north))):
                if item.tag in ("node", "way", "relation"):
                    for private in ("user", "uid", "changeset"):
                        item.attrib.pop(private, None)
                    found[(item.tag, int(item.get("id")))] = item
    root = ET.Element("osm", {
        "version": "0.6", "generator": AGENT,
        "copyright": "OpenStreetMap and contributors",
        "attribution": "https://www.openstreetmap.org/copyright",
        "license": "https://opendatacommons.org/licenses/odbl/1-0/",
    })
    order = {"node": 0, "way": 1, "relation": 2}
    for key in sorted(found, key=lambda k: (order[k[0]], k[1])):
        root.append(found[key])
    args.out.parent.mkdir(parents=True, exist_ok=True)
    with open(args.out, "wb") as raw, gzip.GzipFile(fileobj=raw, mode="wb", mtime=0) as file:
        file.write(ET.tostring(root, encoding="utf-8", xml_declaration=True))
    print(f"{len(found)} items, {args.out.stat().st_size / 1024:.0f} KB in {args.out}")


if __name__ == "__main__":
    main()
