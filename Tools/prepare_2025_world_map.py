#!/usr/bin/env python3
"""Import the GTAmap 2025 ADM0 snapshot and build offline game map files.

Download global_adm0_2025.geojson from the GTAmap v1.1 release, then run:
  python Tools/prepare_2025_world_map.py --source global_adm0_2025.geojson

The importer excludes back-filled 2026 geometry and unlicensed/GADM non-commercial
features. Remaining gaps stay unowned. Socioeconomic fields still come from the
project's existing profile catalog and must not be interpreted as a 2025 snapshot.
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[1]
PROFILES_PATH = ROOT / "Data" / "world_country_profiles.json"
COMPACT_PATH = ROOT / "Data" / "world_countries_2025.txt"
PROVINCES_PATH = ROOT / "Data" / "world_provinces_2025.json"
OWNERS_PATH = ROOT / "Data" / "4x" / "province_owners_2025.json"
SCENARIO_PATH = ROOT / "Data" / "4x" / "scenario_2025.json"
SOURCE_URL = "https://data.gtamapdata.org/data/packages/v1.1/web/global_adm0_2025.geojson"


def is_eligible(properties: dict[str, Any]) -> bool:
    if str(properties.get("geom_origin", "")) == "current_carried_back":
        return False
    license_value = properties.get("src_license")
    license_name = "" if license_value is None else str(license_value).strip()
    lowered = license_name.lower()
    if not license_name or "gadm" in lowered or "non-commercial" in lowered or "noncommercial" in lowered:
        return False
    return True


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True, help="Local GTAmap global_adm0_2025.geojson")
    parser.add_argument("--target", type=int, default=2200)
    args = parser.parse_args()
    if not args.source.is_file():
        parser.error(f"Source file does not exist: {args.source}")

    source = json.loads(args.source.read_text(encoding="utf-8"))
    profiles_data = json.loads(PROFILES_PATH.read_text(encoding="utf-8"))
    profiles = {
        str(profile.get("iso3", "")).upper(): profile
        for profile in profiles_data.get("profiles", [])
        if profile.get("iso3")
    }

    compact_features: list[dict[str, Any]] = []
    skipped = {"unlicensed_or_restricted": 0, "missing_profile_or_geometry": 0, "backfilled": 0}
    for feature in source.get("features", []):
        properties = feature.get("properties", {})
        if str(properties.get("geom_origin", "")) == "current_carried_back":
            skipped["backfilled"] += 1
            continue
        if not is_eligible(properties):
            skipped["unlicensed_or_restricted"] += 1
            continue
        iso3 = str(properties.get("iso3", "")).upper()
        profile = profiles.get(iso3)
        geometry = feature.get("geometry", {})
        geometry_type = str(geometry.get("type", ""))
        coordinates = geometry.get("coordinates", [])
        if not profile or geometry_type not in ("Polygon", "MultiPolygon") or not coordinates:
            skipped["missing_profile_or_geometry"] += 1
            continue
        compact_features.append({
            "n": str(profile.get("map_name", profile.get("name", iso3))),
            "t": geometry_type,
            "c": coordinates,
            "iso3": iso3,
            "source": {
                "src_name": str(properties.get("src_name", "")),
                "src_url": str(properties.get("src_url", "")),
                "src_license": str(properties.get("src_license", "")),
                "conf_grade": str(properties.get("conf_grade", "")),
                "geom_origin": str(properties.get("geom_origin", "")),
            },
        })

    if len(compact_features) < 100:
        raise SystemExit(f"Only {len(compact_features)} eligible country shapes; refusing to replace scenario data.")

    COMPACT_PATH.write_text(json.dumps({
        "snapshot_year": 2025,
        "source": SOURCE_URL,
        "source_license": "CC-BY-4.0 with per-feature upstream restrictions",
        "skipped_source_features": skipped,
        "features": compact_features,
    }, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")

    subprocess.run([
        sys.executable, str(ROOT / "Tools" / "generate_world_provinces.py"),
        "--target", str(args.target),
        "--countries", str(COMPACT_PATH),
        "--output", str(PROVINCES_PATH),
    ], check=True)
    subprocess.run([
        sys.executable, str(ROOT / "Tools" / "generate_scenario_ownership.py"),
        "--year", "2025",
        "--boundaries", str(args.source),
        "--provinces", str(PROVINCES_PATH),
        "--profiles", str(PROFILES_PATH),
        "--output", str(OWNERS_PATH),
    ], check=True)

    scenario = json.loads(SCENARIO_PATH.read_text(encoding="utf-8"))
    territory = scenario.setdefault("territory_data", {})
    territory["verified_2025_owner_overlay"] = True
    territory["map_data_source"] = SOURCE_URL
    territory["owner_overlay_source"] = SOURCE_URL
    territory["map_features_imported"] = len(compact_features)
    territory["skipped_source_features"] = skipped
    territory["province_owner_coverage"] = json.loads(OWNERS_PATH.read_text(encoding="utf-8")).get("matched_provinces", 0)
    territory["runtime_map_files"] = [str(COMPACT_PATH.relative_to(ROOT)), str(PROVINCES_PATH.relative_to(ROOT)), str(OWNERS_PATH.relative_to(ROOT))]
    scenario["province_owners"] = str(OWNERS_PATH.relative_to(ROOT)).replace("\\", "/")
    scenario["data_status"] = "partial_verified_2025_geography"
    scenario["historical_accuracy"] = "2025_geometry_with_explicit_source_gaps"
    notes = scenario.setdefault("notes", [])
    notes.append("2025 boundaries imported from GTAmap v1.1; features back-filled from 2026 or lacking commercial-compatible licence were excluded.")
    notes.append("Population, GDP, capitals and some gameplay fields still use the project's non-2025 profile catalogue or neutral simulation defaults; they are not certified 2025 statistics.")
    SCENARIO_PATH.write_text(json.dumps(scenario, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    print(f"Imported {len(compact_features)} 2025 country/territory shapes.")
    print(f"Skipped source features: {skipped}")
    print(f"Generated {PROVINCES_PATH} and {OWNERS_PATH}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
