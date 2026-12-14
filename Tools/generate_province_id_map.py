#!/usr/bin/env python3
"""Generate lossless province-ID PNG maps from the local world province JSON.

Each pixel stores a 24-bit one-based province array index (0 = sea). The
province order is deliberately identical to the source JSON so Godot can
resolve IDs in O(1) without an additional per-pixel lookup table.
"""
from __future__ import annotations

import argparse
import json
import struct
import zlib
from pathlib import Path


def png_chunk(kind: bytes, data: bytes) -> bytes:
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)


def unwrap_ring(ring: list[list[float]]) -> list[tuple[float, float]]:
    result: list[tuple[float, float]] = []
    previous = None
    shift = 0.0
    for point in ring:
        lon, lat = float(point[0]), float(point[1])
        if previous is not None:
            delta = lon + shift - previous
            if delta > 180.0:
                shift -= 360.0
            elif delta < -180.0:
                shift += 360.0
        unwrapped = lon + shift
        result.append((unwrapped, lat))
        previous = unwrapped
    return result


def rasterize_polygon(rows: list[bytearray], ring: list[list[float]], province_id: int, width: int, height: int) -> None:
    points = unwrap_ring(ring)
    if len(points) < 3:
        return
    min_lat = max(-90.0, min(p[1] for p in points))
    max_lat = min(90.0, max(p[1] for p in points))
    y0 = max(0, int((90.0 - max_lat) / 180.0 * height))
    y1 = min(height - 1, int((90.0 - min_lat) / 180.0 * height))
    red, green, blue = (province_id >> 16) & 255, (province_id >> 8) & 255, province_id & 255
    rgb = bytes((red, green, blue))
    for shift in (-360.0, 0.0, 360.0):
        shifted = [(lon + shift, lat) for lon, lat in points]
        for y in range(y0, y1 + 1):
            latitude = 90.0 - (y + 0.5) / height * 180.0
            intersections: list[float] = []
            for index, (x1, y1_geo) in enumerate(shifted):
                x2, y2_geo = shifted[(index + 1) % len(shifted)]
                if (y1_geo <= latitude < y2_geo) or (y2_geo <= latitude < y1_geo):
                    if y2_geo != y1_geo:
                        intersections.append(x1 + (latitude - y1_geo) * (x2 - x1) / (y2_geo - y1_geo))
            intersections.sort()
            row = rows[y]
            for pair in range(0, len(intersections) - 1, 2):
                left = max(0, int((intersections[pair] + 180.0) / 360.0 * width))
                right = min(width, int((intersections[pair + 1] + 180.0) / 360.0 * width + 0.999999))
                if right > left:
                    row[left * 3:right * 3] = rgb * (right - left)


def write_png(path: Path, rows: list[bytearray], width: int, height: int) -> None:
    compressor = zlib.compressobj(level=6)
    with path.open("wb") as stream:
        stream.write(b"\x89PNG\r\n\x1a\n")
        stream.write(png_chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)))
        pending = bytearray()
        for row in rows:
            pending.extend(compressor.compress(b"\x00" + row))
            if len(pending) >= 1 << 20:
                stream.write(png_chunk(b"IDAT", bytes(pending)))
                pending.clear()
        pending.extend(compressor.flush())
        if pending:
            stream.write(png_chunk(b"IDAT", bytes(pending)))
        stream.write(png_chunk(b"IEND", b""))


def generate(source: Path, output: Path, width: int, height: int) -> int:
    data = json.loads(source.read_text(encoding="utf-8"))
    provinces = data.get("provinces", [])
    if not isinstance(provinces, list) or not provinces:
        raise ValueError(f"No provinces in {source}")
    if len(provinces) >= 0xFFFFFF:
        raise ValueError("Province count exceeds 24-bit ID capacity")
    rows = [bytearray(width * 3) for _ in range(height)]
    for index, province in enumerate(provinces, start=1):
        polygon = province.get("polygon", [])
        if isinstance(polygon, list):
            rasterize_polygon(rows, polygon, index, width, height)
    output.parent.mkdir(parents=True, exist_ok=True)
    write_png(output, rows, width, height)
    print(f"{source}: {len(provinces)} provinces -> {output} ({width}x{height})")
    return len(provinces)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--width", type=int, default=8192)
    parser.add_argument("--height", type=int, default=4096)
    parser.add_argument("--output-dir", type=Path, default=Path("Data"))
    parser.add_argument("--scenario", choices=("all", "base", "2025"), default="all")
    args = parser.parse_args()
    if args.width < 256 or args.height < 128:
        raise SystemExit("Map dimensions are too small")
    targets = []
    if args.scenario in ("all", "base"):
        targets.append((Path("Data/world_provinces.json"), "province_id_map.png"))
    if args.scenario in ("all", "2025"):
        targets.append((Path("Data/world_provinces_2025.json"), "province_id_map_2025.png"))
    for source, filename in targets:
        if source.exists():
            generate(source, args.output_dir / filename, args.width, args.height)


if __name__ == "__main__":
    main()
