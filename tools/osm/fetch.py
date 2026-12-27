#!/usr/bin/env python3
"""Download the OpenStreetMap data of a municipality and save it as one small file.

It asks a public Overpass server once, and tries another when one is busy. Names of
mappers and tags that the game does not use are left out.

Example:
  python3 tools/osm/fetch.py --relation 5606086 --out tools/osm/extracts/neza.osm.gz

Data: (c) OpenStreetMap contributors, Open Database License 1.0.
"""
import argparse
import gzip
import time
import urllib.error
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET
from pathlib import Path

SERVERS = ("https://maps.mail.ru/osm/tools/overpass/api/interpreter", "https://overpass.kumi.systems/api/interpreter",
           "https://overpass-api.de/api/interpreter")
AGENT = "osm-map-baker/0.3"
MARGIN = 0.005  # Degrees around the municipality, for the view past its edge.
QUERY = """[out:xml][timeout:170][maxsize:900000000][bbox:{box}];
(way[highway];way[building];way[leisure];way[landuse];way[natural];way[amenity];way[tourism];
relation[building][type=multipolygon];relation[leisure][type=multipolygon];relation[landuse][type=multipolygon];
relation[natural][type=multipolygon];relation[amenity][type=multipolygon];
node[highway~"crossing|traffic_signals|bus_stop"];node[historic];node[tourism=artwork];relation({relation}););
(._;>;);
out body;"""
PLACES = """[out:xml][timeout:120][bbox:{box}];
(nwr[shop];nwr[amenity~"^(bank|atm|fuel|pharmacy|fast_food|restaurant|cafe|bar|cinema|marketplace|dentist|clinic|ice_cream|veterinary|car_wash|events_venue|post_office|bureau_de_change|nightclub)$"];
nwr[office][name];nwr[craft];nwr[tourism~"hotel|motel"];nwr[amenity=love_hotel];);
out center;"""
KEEP = {"name", "shop", "brand", "office", "craft", "highway", "building", "building:levels", "height", "leisure", "landuse", "natural", "amenity", "tourism",
        "artwork_type", "historic", "lanes", "oneway", "width", "area", "bridge", "tunnel", "layer", "type", "access", "admin_level"}


def ask(query):
    for attempt in range(3):
        for server in SERVERS:
            try:
                request = urllib.request.Request(server, urllib.parse.urlencode({"data": query}).encode(), {"User-Agent": AGENT})
                with urllib.request.urlopen(request, timeout=200) as response:
                    root = ET.fromstring(response.read())
                if (remark := root.find("remark")) is None and len(root) > 2:
                    return root
                print(f"  {server}: {remark.text if remark is not None else 'empty answer'}")
            except (urllib.error.URLError, TimeoutError, ConnectionError, ET.ParseError) as error:
                print(f"  {server}: {error}")
            time.sleep(3)
        time.sleep(20 * (attempt + 1))
    raise SystemExit("No server answered. Try again later.")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--relation", type=int, required=True, help="OpenStreetMap relation of the boundary")
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()

    border = ask(f"[out:xml];relation({args.relation});out bb;").find("relation/bounds")
    low = [float(border.get(k)) - MARGIN for k in ("minlat", "minlon")]
    high = [float(border.get(k)) + MARGIN for k in ("maxlat", "maxlon")]
    found = ask(QUERY.format(box=",".join(f"{v:.5f}" for v in low + high), relation=args.relation))
    save(found, args.out)
    places = ask(PLACES.format(box=",".join(f"{v:.5f}" for v in low + high)))
    save(places, args.out.with_name(args.out.name.replace(".osm", "_places.osm")))


def save(found, out):
    root = ET.Element("osm", {
        "version": "0.6", "generator": AGENT, "copyright": "OpenStreetMap and contributors",
        "attribution": "https://www.openstreetmap.org/copyright",
        "license": "https://opendatacommons.org/licenses/odbl/1-0/",
        "date": (found.find("meta").get("osm_base", "") if found.find("meta") is not None else ""),
    })
    order = {"node": 0, "way": 1, "relation": 2}
    items = [e for e in found if e.tag in order]
    for item in sorted(items, key=lambda e: (order[e.tag], int(e.get("id")))):
        clean = ET.SubElement(root, item.tag, {k: item.get(k) for k in ("id", "lat", "lon") if item.get(k)})
        for child in item:
            if child.tag != "tag" or child.get("k") in KEEP:
                ET.SubElement(clean, child.tag, child.attrib)
    out.parent.mkdir(parents=True, exist_ok=True)
    with open(out, "wb") as raw, gzip.GzipFile(fileobj=raw, mode="wb", mtime=0) as file:
        file.write(ET.tostring(root, encoding="utf-8", xml_declaration=True))
    print(f"{len(items)} items, {out.stat().st_size / 1024:.0f} KB in {out}")


if __name__ == "__main__":
    main()
