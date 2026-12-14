#!/usr/bin/env python3
"""Verify scenario ownership coverage metadata matches its generated overlay."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
scenario = json.loads((ROOT / "Data/4x/scenario_1914.json").read_text(encoding="utf-8"))
overlay = json.loads((ROOT / "Data/4x/province_owners_1914.json").read_text(encoding="utf-8"))
coverage = scenario.get("province_owner_coverage", {})
expected = {
    "matched": int(overlay.get("matched_provinces", 0)),
    "unknown": int(overlay.get("unknown_provinces", 0)),
    "ambiguous": int(overlay.get("ambiguous_provinces", 0)),
}
assert coverage == expected, f"1914 scenario coverage is stale: {coverage!r} != {expected!r}"
assert expected["matched"] + expected["unknown"] == len(
    json.loads((ROOT / "Data/world_provinces.json").read_text(encoding="utf-8")).get("provinces", [])
), "1914 coverage does not account for every base province"
print(f"1914 ownership coverage: PASS ({expected['matched']} matched, {expected['unknown']} unknown, {expected['ambiguous']} ambiguous)")
