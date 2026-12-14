#!/usr/bin/env python3
"""Regression tests for the lossless province-ID PNG generator."""
import importlib.util
import json
import struct
import tempfile
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("province_id_generator", ROOT / "Tools/generate_province_id_map.py")
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)


def decode_png(path: Path):
    raw = path.read_bytes()
    assert raw[:8] == b"\x89PNG\r\n\x1a\n"
    offset = 8
    compressed = bytearray()
    width = height = 0
    while offset < len(raw):
        length = struct.unpack(">I", raw[offset:offset + 4])[0]
        kind = raw[offset + 4:offset + 8]
        payload = raw[offset + 8:offset + 8 + length]
        if kind == b"IHDR":
            width, height, depth, color_type, *_ = struct.unpack(">IIBBBBB", payload)
            assert depth == 8 and color_type == 2
        elif kind == b"IDAT":
            compressed.extend(payload)
        elif kind == b"IEND":
            break
        offset += 12 + length
    pixels = zlib.decompress(compressed)
    stride = width * 3 + 1
    assert all(pixels[y * stride] == 0 for y in range(height))
    return width, height, pixels, stride


def main():
    with tempfile.TemporaryDirectory() as temp:
        root = Path(temp)
        source = root / "provinces.json"
        output = root / "province_id_map.png"
        polygon = [[-90, -45], [90, -45], [90, 45], [-90, 45], [-90, -45]]
        source.write_text(json.dumps({"provinces": [{"id": "TEST-1", "polygon": polygon}]}), encoding="utf-8")
        MODULE.generate(source, output, 256, 128)
        width, height, pixels, stride = decode_png(output)
        assert (width, height) == (256, 128)
        center = 64 * stride + 1 + 128 * 3
        assert pixels[center:center + 3] == b"\x00\x00\x01", "center pixel must identify province 1"
        sea = 8 * stride + 1 + 8 * 3
        assert pixels[sea:sea + 3] == b"\x00\x00\x00", "outside polygon must remain sea ID 0"
    generated_asset = ROOT / "Data" / "province_id_map.png"
    assert generated_asset.is_file(), "the game must ship a generated province ID map"
    header = generated_asset.read_bytes()[:24]
    assert header[:8] == bytes((137, 80, 78, 71, 13, 10, 26, 10))
    asset_width, asset_height = struct.unpack(">II", header[16:24])
    assert asset_width >= 8192 and asset_height >= 4096, (
        f"ID map must retain high zoom detail, got {asset_width}x{asset_height}"
    )
    print("Province ID map generator: PASS")


if __name__ == "__main__":
    main()
