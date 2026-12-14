#!/usr/bin/env python3
"""Build offline province ownership overlays for historical scenario snapshots.

Examples:
  python Tools/generate_scenario_ownership.py --year 1914 --boundaries world_1914.geojson
  python Tools/generate_scenario_ownership.py --year 2025 --boundaries global_adm0_2025.geojson

Uses only the Python standard library. Each province center is tested against
source polygons. Uncovered and ambiguous provinces remain unknown.
"""
from __future__ import annotations

import argparse
import json
import math
import re
import unicodedata
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[1]
PROVINCES_PATH = ROOT / "Data" / "world_provinces.json"

HISTORICAL_IDS = {
    "German Empire": "DEU", "Austro-Hungarian Empire": "AUT",
    "Ottoman Empire": "TUR", "Russia": "RUS",
    "United Kingdom of Great Britain and Ireland": "GBR", "United Kingdom": "GBR",
    "France": "FRA", "Italy": "ITA", "Kingdom of Italy": "ITA",
    "Empire of Japan": "JPN", "Manchu Empire": "CHN", "United States": "USA",
    "Persia": "IRN", "Rattanakosin Kingdom": "THA", "Abyssinia": "ETH",
    "Belgium": "BEL", "Netherlands": "NLD", "Portugal": "PRT", "Romania": "ROU",
    "Serbia": "SRB", "Bulgaria": "BGR", "Greece": "GRC", "Spain": "ESP",
    "Sweden": "SWE", "Denmark": "DNK", "Norway": "NOR", "Switzerland": "CHE",
    "Montenegro": "MNE", "Albania": "ALB", "Afghanistan": "AFG", "Bhutan": "BTN",
    "Nepal": "NPL", "Mexico": "MEX", "Brazil": "BRA", "Argentina": "ARG",
    "Chile": "CHL", "Colombia": "COL", "Venezuela": "VEN", "Peru": "PER",
    "Bolivia": "BOL", "Ecuador": "ECU", "Uruguay": "URY", "Paraguay": "PRY",
    "Canada": "CAN", "Australia": "AUS", "New Zealand": "NZL", "South Africa": "ZAF",
    "Egypt": "EGY", "Morocco": "MAR", "Tunisia": "TUN", "Libya": "LBY",
    "Eritrea": "ERI", "Ethiopia": "ETH", "Liberia": "LBR", "Haiti": "HTI",
    "Cuba": "CUB", "Costa Rica": "CRI", "Panama": "PAN", "Guatemala": "GTM",
    "Honduras": "HND", "Nicaragua": "NIC", "El Salvador": "SLV",
    "Dominican Republic": "DOM", "Philippines": "PHL", "Ceylon": "LKA",
    "Mongolia": "MNG", "Tibet": "TIB", "Xinjiang": "XIN", "Georgia": "GEO",
    "Armenia": "ARM", "Azerbaijan": "AZE", "Finland": "FIN", "Iceland": "ISL",
    "Luxembourg": "LUX", "Malta": "MLT", "Cyprus": "CYP", "Kuwait": "KWT",
    "Qatar": "QAT", "Brunei": "BRN", "Samoa": "WSM", "Fiji": "FJI",
}

CAPITAL_COORDS_1914 = {
    "DEU": ("Berlin", 13.4050, 52.5200),
    "AUT": ("Vienna", 16.3738, 48.2082),
    "TUR": ("Constantinople", 28.9784, 41.0082),
    "RUS": ("Saint Petersburg", 30.3351, 59.9343),
    "GBR": ("London", -0.1276, 51.5072),
    "FRA": ("Paris", 2.3522, 48.8566),
    "ITA": ("Rome", 12.4964, 41.9028),
    "JPN": ("Tokyo", 139.6917, 35.6895),
    "CHN": ("Beijing", 116.4074, 39.9042),
    "IRN": ("Tehran", 51.3890, 35.6892),
    "THA": ("Bangkok", 100.5018, 13.7563),
    "SRB": ("Belgrade", 20.4489, 44.7866),
    "ROU": ("Bucharest", 26.1025, 44.4268),
    "BGR": ("Sofia", 23.3219, 42.6977),
    "GRC": ("Athens", 23.7275, 37.9838),
    "BEL": ("Brussels", 4.3517, 50.8503),
    "NLD": ("Amsterdam", 4.9041, 52.3676),
    "PRT": ("Lisbon", -9.1393, 38.7223),
    "ESP": ("Madrid", -3.7038, 40.4168),
    "SWE": ("Stockholm", 18.0686, 59.3293),
    "DNK": ("Copenhagen", 12.5683, 55.6761),
    "NOR": ("Kristiania", 10.7522, 59.9139),
    "CHE": ("Bern", 7.4474, 46.9480),
    "MNE": ("Cetinje", 18.9230, 42.3900),
    "ALB": ("Durres", 19.4500, 41.3200),
    "AFG": ("Kabul", 69.2075, 34.5553),
    "ETH": ("Addis Ababa", 38.7469, 9.0300),
    "MEX": ("Mexico City", -99.1332, 19.4326),
    "BRA": ("Rio de Janeiro", -43.1729, -22.9068),
}


def slug_id(value: str) -> str:
    normalized = unicodedata.normalize("NFKD", value)
    ascii_value = normalized.encode("ascii", "ignore").decode("ascii").upper()
    result = re.sub(r"[^A-Z0-9]+", "_", ascii_value).strip("_")
    return result[:8] or "HIST"


def build_historical_ids(features: list[dict[str, Any]]) -> dict[str, str]:
    used = set(HISTORICAL_IDS.values())
    result: dict[str, str] = {}
    for feature in features:
        subject = str(feature.get("properties", {}).get("SUBJECTO", "")).strip()
        if not subject:
            continue
        if subject in HISTORICAL_IDS:
            result[subject] = HISTORICAL_IDS[subject]
            continue
        base = slug_id(subject)
        candidate = base
        suffix = 2
        while candidate in used:
            candidate = base[:6] + str(suffix)
            suffix += 1
        used.add(candidate)
        result[subject] = candidate
    return result


def point_in_ring(x: float, y: float, ring: list[list[float]]) -> bool:
    if len(ring) < 3:
        return False
    inside = False
    previous = ring[-1]
    for current in ring:
        x1, y1 = float(current[0]), float(current[1])
        x2, y2 = float(previous[0]), float(previous[1])
        if (y1 > y) != (y2 > y):
            if x < (x2 - x1) * (y - y1) / (y2 - y1) + x1:
                inside = not inside
        previous = current
    return inside


def point_in_geometry(x: float, y: float, geometry: dict[str, Any]) -> bool:
    kind = geometry.get("type")
    coordinates = geometry.get("coordinates", [])
    polygons = [coordinates] if kind == "Polygon" else coordinates if kind == "MultiPolygon" else []
    for polygon in polygons:
        if not polygon or not point_in_ring(x, y, polygon[0]):
            continue
        if any(point_in_ring(x, y, hole) for hole in polygon[1:]):
            continue
        return True
    return False


def confidence_rank(properties: dict[str, Any], year: int) -> int:
    if year == 1914:
        try:
            return int(properties.get("BORDERPRECISION", 0))
        except (TypeError, ValueError):
            return 0
    return {"A": 4, "B": 3, "C": 2, "D": 1}.get(str(properties.get("conf_grade", "")).upper(), 0)


def feature_owner(properties: dict[str, Any], year: int, historical_ids: dict[str, str], iso2_by_iso3: dict[str, str]) -> str:
    if year == 1914:
        return historical_ids.get(str(properties.get("SUBJECTO", "")).strip(), "")
    if str(properties.get("geom_origin", "")) == "current_carried_back":
        return ""
    license_value = properties.get("src_license")
    license_name = "" if license_value is None else str(license_value).strip()
    license_lower = license_name.lower()
    if not license_name or "gadm" in license_lower or "non-commercial" in license_lower or "noncommercial" in license_lower:
        return ""
    iso3 = str(properties.get("iso3", "")).strip().upper()
    return iso2_by_iso3.get(iso3, "")


def historical_capital_markers(provinces: list[dict[str, Any]], owners: dict[str, str]) -> dict[str, str]:
    markers: dict[str, str] = {}
    for owner_id, (_, longitude, latitude) in CAPITAL_COORDS_1914.items():
        best_id = ""
        best_distance = float("inf")
        for province in provinces:
            province_id = str(province.get("id", ""))
            if owners.get(province_id) != owner_id:
                continue
            center = province.get("center", [])
            if len(center) < 2:
                continue
            dx = (float(center[0]) - longitude) * math.cos(math.radians(latitude))
            dy = float(center[1]) - latitude
            distance_km = math.sqrt(dx * dx + dy * dy) * 111.0
            if distance_km < best_distance:
                best_distance = distance_km
                best_id = province_id
        if best_id and best_distance <= 350.0:
            markers[owner_id] = best_id
    return markers


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--year", type=int, choices=(1914, 2025), required=True)
    parser.add_argument("--boundaries", type=Path, required=True, help="Source GeoJSON downloaded from the cited dataset")
    parser.add_argument("--provinces", type=Path, default=PROVINCES_PATH)
    parser.add_argument("--profiles", type=Path, default=ROOT / "Data" / "world_country_profiles.json")
    parser.add_argument("--output", type=Path, default=None)
    args = parser.parse_args()
    if not args.boundaries.is_file() or not args.provinces.is_file():
        parser.error("Both --boundaries and --provinces must point to existing files.")

    source = json.loads(args.boundaries.read_text(encoding="utf-8"))
    province_data = json.loads(args.provinces.read_text(encoding="utf-8"))
    features = source.get("features", [])
    provinces = province_data.get("provinces", [])
    historical_ids = build_historical_ids(features) if args.year == 1914 else {}
    profile_data = json.loads(args.profiles.read_text(encoding="utf-8"))
    iso2_by_iso3 = {
        str(profile.get("iso3", "")).upper(): str(profile.get("id", ""))
        for profile in profile_data.get("profiles", [])
        if profile.get("iso3") and profile.get("id")
    }

    indexed: list[tuple[dict[str, Any], str, int]] = []
    provenance: dict[str, dict[str, str]] = {}
    skipped_source_features = 0
    for feature in features:
        properties = feature.get("properties", {})
        owner = feature_owner(properties, args.year, historical_ids, iso2_by_iso3)
        rank = confidence_rank(properties, args.year)
        if not owner or rank <= 0:
            skipped_source_features += 1
            continue
        indexed.append((feature, owner, rank))
        if args.year == 2025:
            provenance[owner] = {
                "src_name": str(properties.get("src_name", "")),
                "src_url": str(properties.get("src_url", "")),
                "src_license": str(properties.get("src_license", "")),
                "conf_grade": str(properties.get("conf_grade", "")),
                "geom_origin": str(properties.get("geom_origin", "")),
            }

    owners: dict[str, str] = {}
    ambiguous: list[str] = []
    for province in provinces:
        center = province.get("center", [])
        if len(center) < 2:
            continue
        x, y = float(center[0]), float(center[1])
        matches = [
            (owner, rank) for feature, owner, rank in indexed
            if point_in_geometry(x, y, feature.get("geometry", {}))
        ]
        if not matches:
            continue
        best_rank = max(rank for _, rank in matches)
        best_owners = {owner for owner, rank in matches if rank == best_rank}
        province_id = str(province.get("id", ""))
        if len(best_owners) == 1:
            owners[province_id] = next(iter(best_owners))
        else:
            ambiguous.append(province_id)

    capital_province_ids = historical_capital_markers(provinces, owners) if args.year == 1914 else {}
    if args.year == 1914:
        source_url = "https://github.com/aourednik/historical-basemaps/blob/master/geojson/world_1914.geojson"
        source_license = "GPL-3.0"
    else:
        source_url = "https://data.gtamapdata.org/data/packages/v1.1/web/global_adm0_2025.geojson"
        source_license = "CC-BY-4.0 with upstream per-feature restrictions; provenance retained"

    result = {
        "scenario_id": f"world_{args.year}",
        "source": source_url,
        "source_license": source_license,
        "method": "province-center point-in-polygon; uncovered and ambiguous provinces remain unknown",
        "matched_provinces": len(owners),
        "unknown_provinces": len(provinces) - len(owners),
        "ambiguous_provinces": len(ambiguous),
        "ambiguous_ids": ambiguous,
        "skipped_source_features": skipped_source_features,
        "provenance_by_owner": provenance,
        "capital_province_ids": capital_province_ids,
        "owners": owners,
    }
    output_path = args.output or ROOT / "Data" / "4x" / f"province_owners_{args.year}.json"
    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    if args.year == 1914:
        scenario_path = ROOT / "Data" / "4x" / "scenario_1914.json"
        if scenario_path.is_file():
            scenario = json.loads(scenario_path.read_text(encoding="utf-8"))
            scenario["province_owner_coverage"] = {
                "matched": len(owners),
                "unknown": len(provinces) - len(owners),
                "ambiguous": len(ambiguous),
            }
            scenario_path.write_text(json.dumps(scenario, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"{args.year}: {len(owners)}/{len(provinces)} provinces assigned; {len(ambiguous)} ambiguous")
    print(f"Wrote {output_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
