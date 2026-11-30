#!/usr/bin/env python3
"""Build a transparent, minimalist globe texture with real timezone boundaries."""
import json
import re
import zipfile
from pathlib import Path
from PIL import Image, ImageDraw

root = Path(__file__).parent
W, H = 2048, 1024
image = Image.new("RGBA", (W, H), (0, 0, 0, 0))
draw = ImageDraw.Draw(image, "RGBA")
def project(lon, lat):
    return (round((lon + 180) * W / 360), round((90 - lat) * H / 180))
# Subtle graticule is projected on the actual 3D sphere by QtQuick3D.
for lat in range(-75, 90, 15):
    y = project(0, lat)[1]
    draw.line((0, y, W, y), fill=(255, 255, 255, 38), width=2)
for lon in range(-165, 180, 15):
    x = project(lon, 0)[0]
    draw.line((x, 0, x, H), fill=(255, 255, 255, 38), width=2)
# Land silhouette.
rings = json.loads((root / "world-coastlines.json").read_text(encoding="utf-8"))
for ring in rings:
    if len(ring) < 6: continue
    pts = [project(lon, lat) for lon, lat in zip(ring[0::2], ring[1::2])]
    if len(pts) >= 3: draw.polygon(pts, fill=(246, 240, 249, 255))
# Boundaries are from timezone-boundary-builder (ODbL); render on top of the
# coastline texture in muted translucent ink. They are real timezone polygons.
archive = root / "timezones-now.geojson.zip"
with zipfile.ZipFile(archive) as zf:
    with zf.open("combined-now.json") as source:
        geo = json.load(source)
def draw_ring(coords):
    pts = [project(lon, lat) for lon, lat, *_ in coords]
    if len(pts) >= 2:
        # Split antimeridian crossings to avoid drawing a line across the map.
        run = [pts[0]]
        for p in pts[1:]:
            if abs(p[0] - run[-1][0]) > W // 2:
                if len(run) > 1: draw.line(run, fill=(81, 54, 91, 170), width=2)
                run = [p]
            else: run.append(p)
        if len(run) > 1: draw.line(run, fill=(81, 54, 91, 170), width=2)
for feature in geo.get("features", []):
    geom = feature.get("geometry") or {}
    polys = geom.get("coordinates", [])
    if geom.get("type") == "Polygon": polys = [polys]
    for poly in polys:
        for ring in poly:
            draw_ring(ring)
image.save(root / "earth.png", optimize=True)

# Build one real representative point for each timezone polygon. The IANA
# zone.tab coordinate belongs to that zone; the polygon dataset defines which
# zones are rendered. Add Belém separately as a user-facing reference clock.
zone_ids = {f["properties"]["tzid"] for f in geo.get("features", [])}
zone_ids.add("America/Belem")
zone_records = {}
for line in (root / "zone.tab").read_text(encoding="utf-8").splitlines():
    if not line or line.startswith("#"):
        continue
    fields = line.split("\t")
    if len(fields) < 3 or fields[2] not in zone_ids:
        continue
    match = re.fullmatch(r"([+-]\d{4,6})([+-]\d{5,7})", fields[1])
    if not match:
        continue
    def decimal(part, degree_digits):
        sign = -1 if part[0] == "-" else 1
        digits = part[1:]
        degrees = int(digits[:degree_digits])
        minutes = int(digits[degree_digits:degree_digits+2])
        seconds = int(digits[degree_digits+2:degree_digits+4] or "0")
        return sign * (degrees + minutes/60 + seconds/3600)
    tzid = fields[2]
    slug = tzid.split("/")[-1].replace("_", " ")
    display = {"Belem":"Belém", "Sao Paulo":"São Paulo", "New York":"New York", "Los Angeles":"Los Angeles"}.get(slug, slug)
    zone_records[tzid] = {"name": display, "timezone": tzid,
                          "latitude": decimal(match.group(1), 2),
                          "longitude": decimal(match.group(2), 3)}
missing = zone_ids - zone_records.keys()
if missing:
    raise RuntimeError("Missing IANA reference coordinates for: " + ", ".join(sorted(missing)))
(root / "timezone-points.json").write_text(
    json.dumps(list(zone_records.values()), ensure_ascii=False, separators=(",", ":")) + "\n",
    encoding="utf-8")
