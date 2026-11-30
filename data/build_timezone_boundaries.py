#!/usr/bin/env python3
"""Extract and simplify real timezone polygon outlines for the Canvas globe."""
import json
import math
import zipfile
from pathlib import Path

ROOT = Path(__file__).parent
ARCHIVE = ROOT / "timezones-now.geojson.zip"
OUTPUT = ROOT / "timezone-boundaries.json"
TOLERANCE_DEGREES = 0.2  # comfortably below one screen pixel at globe size


def perpendicular_distance(point, start, end):
    lat_scale = math.cos(math.radians((start[1] + end[1] + point[1]) / 3))
    ax, ay = start[0] * lat_scale, start[1]
    bx, by = end[0] * lat_scale, end[1]
    px, py = point[0] * lat_scale, point[1]
    dx, dy = bx - ax, by - ay
    if dx == 0 and dy == 0:
        return math.hypot(px - ax, py - ay)
    t = max(0.0, min(1.0, ((px-ax)*dx + (py-ay)*dy) / (dx*dx + dy*dy)))
    return math.hypot(px - (ax+t*dx), py - (ay+t*dy))


def simplify_open(points):
    if len(points) <= 2:
        return points
    keep = {0, len(points)-1}
    pending = [(0, len(points)-1)]
    while pending:
        first, last = pending.pop()
        best_distance, best_index = TOLERANCE_DEGREES, None
        for i in range(first+1, last):
            distance = perpendicular_distance(points[i], points[first], points[last])
            if distance > best_distance:
                best_distance, best_index = distance, i
        if best_index is not None:
            keep.add(best_index)
            pending.append((first, best_index))
            pending.append((best_index, last))
    return [points[i] for i in sorted(keep)]


def simplify_ring(ring):
    points = [(float(p[0]), float(p[1])) for p in ring]
    if len(points) < 4:
        return points
    if points[0] == points[-1]:
        points.pop()
    # Split the closed ring at its farthest point from the first point so both
    # open simplification runs retain the overall shape and end at the anchor.
    anchor = points[0]
    split = max(range(2, len(points)-1), key=lambda i: perpendicular_distance(points[i], anchor, anchor))
    first_arc = simplify_open(points[:split+1])
    second_arc = simplify_open(points[split:] + [anchor])
    result = first_arc + second_arc[1:]
    if result[-1] != result[0]:
        result.append(result[0])
    return result


def rings_from_geometry(geometry):
    kind, coords = geometry.get("type"), geometry.get("coordinates", [])
    if kind == "Polygon":
        yield from coords
    elif kind == "MultiPolygon":
        for polygon in coords:
            yield from polygon


def main():
    paths = []
    original_points = 0
    with zipfile.ZipFile(ARCHIVE) as archive:
        with archive.open("combined-now.json") as source:
            geo = json.load(source)
    for feature in geo.get("features", []):
        for ring in rings_from_geometry(feature.get("geometry") or {}):
            original_points += len(ring)
            simplified = simplify_ring(ring)
            if len(simplified) >= 4:
                paths.append([coordinate for lon, lat in simplified for coordinate in (lon, lat)])
    OUTPUT.write_text(json.dumps(paths, separators=(",", ":")) + "\n", encoding="utf-8")
    simplified_points = sum(len(path)//2 for path in paths)
    print(f"Wrote {len(paths)} rings: {original_points} → {simplified_points} points ({OUTPUT.stat().st_size:,} bytes)")


if __name__ == "__main__":
    main()
