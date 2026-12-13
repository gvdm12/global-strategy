#!/usr/bin/env python3
"""Build offline province geometry from Natural Earth Admin-1.

The game never downloads data. This developer tool downloads the public-domain
Natural Earth 10m Admin-1 GeoJSON into Tools/ and writes a local Data JSON.
Only Python's standard library is required.

Usage: python Tools/generate_world_provinces.py [--refresh]
"""
from __future__ import annotations
import argparse, json, math, urllib.request
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[1]
TOOLS = ROOT / "Tools"
SOURCE = TOOLS / "ne_10m_admin_1_states_provinces.geojson"
SOURCE_URL = "https://raw.githubusercontent.com/nvkelso/natural-earth-vector/master/geojson/ne_10m_admin_1_states_provinces.geojson"
COUNTRIES = ROOT / "Data" / "world_countries.txt"
PROFILES = ROOT / "Data" / "world_country_profiles.json"
OUTPUT = ROOT / "Data" / "world_provinces.json"

def download_source(refresh: bool = False) -> dict[str, Any]:
    TOOLS.mkdir(parents=True, exist_ok=True)
    if refresh or not SOURCE.exists():
        request = urllib.request.Request(SOURCE_URL, headers={"User-Agent": "WorldDominion-data-generator"})
        with urllib.request.urlopen(request, timeout=120) as response:
            SOURCE.write_bytes(response.read())
    return json.loads(SOURCE.read_text(encoding="utf-8"))

def polygon_parts(geometry: dict[str, Any]) -> list[list[list[float]]]:
    kind = geometry.get("type")
    coords = geometry.get("coordinates", [])
    polygons = coords if kind == "MultiPolygon" else ([coords] if kind == "Polygon" else [])
    result = []
    for polygon in polygons:
        if not polygon or len(polygon[0]) < 4:
            continue
        ring = [[float(p[0]), float(p[1])] for p in polygon[0] if len(p) >= 2]
        if len(ring) >= 4:
            result.append(ring)
    return result

def area(ring: list[list[float]]) -> float:
    if len(ring) < 4: return 0.0
    lat = sum(p[1] for p in ring) / len(ring)
    planar = abs(sum(ring[i-1][0]*ring[i][1]-ring[i][0]*ring[i-1][1] for i in range(len(ring))) * .5)
    return planar * 111.32 * 111.32 * max(.08, math.cos(math.radians(lat)))

def simplify_ring(ring: list[list[float]], tolerance: float = 0.025, max_points: int = 320) -> list[list[float]]:
    if len(ring) <= 4: return ring
    result = [ring[0]]
    for point in ring[1:-1]:
        if math.dist(point, result[-1]) >= tolerance:
            result.append(point)
    result.append(ring[-1])
    if len(result) > max_points:
        step = math.ceil((len(result)-1) / (max_points-1))
        sampled = result[::step]
        if sampled[-1] != result[-1]: sampled.append(result[-1])
        result = sampled
    return result

def center(ring: list[list[float]]) -> list[float]:
    pts = ring[:-1] if ring and ring[0] == ring[-1] else ring
    if not pts: return [0.0, 0.0]
    return [sum(p[0] for p in pts)/len(pts), sum(p[1] for p in pts)/len(pts)]

def clean_name(value: Any) -> str:
    name = str(value or "").strip()
    return name if name and name.lower() not in {"-99", "unknown", "null"} else ""

def unique_name(name: str, used: set[str], fallback: str) -> str:
    base = clean_name(name) or fallback
    candidate = base
    suffix = 2
    while candidate.casefold() in used:
        candidate = f"{base} ({suffix})"
        suffix += 1
    used.add(candidate.casefold())
    return candidate

def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--refresh", action="store_true", help="download Natural Earth again")
    parser.add_argument("--output", type=Path, default=OUTPUT)
    parser.add_argument("--countries", type=Path, default=COUNTRIES)
    args = parser.parse_args()
    ne = download_source(args.refresh)
    profile_doc = json.loads(PROFILES.read_text(encoding="utf-8"))
    profiles = {str(p.get("iso3","")): p for p in profile_doc.get("profiles", []) if p.get("iso3")}
    by_country: dict[str, list[dict[str, Any]]] = {}
    for feature in ne.get("features", []):
        props = feature.get("properties") or {}
        iso3 = clean_name(props.get("adm0_a3")) or clean_name(props.get("gu_a3"))
        if iso3 not in profiles: continue
        name = clean_name(props.get("name_en")) or clean_name(props.get("name"))
        rings = polygon_parts(feature.get("geometry") or {})
        if not name or not rings: continue
        # A Natural Earth admin-1 feature may contain islands; retain its largest
        # exterior component. The feature remains one named administrative region.
        ring = max(rings, key=area)
        by_country.setdefault(iso3, []).append({
            "name": name, "ring": ring, "area": max(1.0, area(ring)),
            "center": center(ring), "admin1": clean_name(props.get("iso_3166_2"))
        })

    # Countries with no mapped admin-1 features get one to three named country
    # regions from their own Natural Earth country geometry (never Voronoi cells).
    country_doc = json.loads(args.countries.read_text(encoding="utf-8"))
    for feature in country_doc.get("features", []):
        country_name = clean_name(feature.get("n"))
        country_key = country_name.casefold()
        profile = next((p for p in profiles.values()
                        if country_key in {clean_name(p.get("name")).casefold(),
                                            clean_name(p.get("map_name")).casefold()}), None)
        if profile is None:
            profile = next((p for p in profiles.values()
                            if any(candidate and (candidate.casefold() in country_key or country_key in candidate.casefold())
                                   for candidate in [clean_name(p.get("name")), clean_name(p.get("map_name"))])), None)
        if not profile: continue
        iso3 = str(profile.get("iso3",""))
        area_km2 = float(profile.get("area_km2") or 0.0)
        population_count = float(profile.get("population") or 0.0)
        is_small_country = area_km2 <= 50000.0 or (population_count <= 1000000.0 and area_km2 <= 500000.0)
        if by_country.get(iso3) and not is_small_country: continue
        geom_type = feature.get("t")
        coords = feature.get("c", [])
        polys = coords if geom_type == "MultiPolygon" else [coords]
        rings = [poly[0] for poly in polys if poly and len(poly[0]) >= 4]
        if not rings: continue
        rings = sorted(rings, key=area, reverse=True)[:3]
        by_country[iso3] = [{
            "name": country_name if len(rings)==1 else f"{country_name} Region {i+1}",
            "ring": ring, "area": max(1.0, area(ring)), "center": center(ring), "admin1": ""
        } for i, ring in enumerate(rings)]

    output: list[dict[str, Any]] = []
    records_by_iso2: dict[str, list[dict[str, Any]]] = {}
    for iso3 in sorted(by_country):
        profile = profiles[iso3]
        regions = by_country[iso3]
        area_km2 = float(profile.get("area_km2") or 0.0)
        population_count = float(profile.get("population") or 0.0)
        is_small_country = area_km2 <= 50000.0 or (population_count <= 1000000.0 and area_km2 <= 500000.0)
        if is_small_country and len(regions) > 3:
            regions = sorted(regions, key=lambda region: region["area"], reverse=True)[:3]
        iso2 = str(profile.get("id", iso3))
        country_name = clean_name(profile.get("map_name")) or clean_name(profile.get("name")) or iso3
        used: set[str] = set()
        total_area = sum(r["area"] for r in regions) or 1.0
        population = max(1000.0, float(profile.get("population") or 0.0))
        economy = profile.get("economy") or {}
        gameplay = profile.get("gameplay") or {}
        gdp = max(0.0, float(economy.get("gdp_usd") or 0.0))
        development = float(gameplay.get("development", 45))
        industry = float(gameplay.get("industry", 35))
        capital_xy = profile.get("capital_coordinates") or {}
        capital_lon = capital_xy.get("longitude", capital_xy.get("x"))
        capital_lat = capital_xy.get("latitude", capital_xy.get("y"))
        capital_index = 0
        if capital_lon is not None and capital_lat is not None:
            capital_index = min(range(len(regions)), key=lambda i:
                (regions[i]["center"][0]-float(capital_lon))**2 +
                (regions[i]["center"][1]-float(capital_lat))**2)
        records = []
        for i, region in enumerate(regions):
            share = region["area"] / total_area
            pop = max(.001, population * share)
            name = unique_name(region["name"], used, f"{country_name} Region {i+1}")
            income = max(.001, (pop/1_000_000.0)*(development*.035+industry*.055) +
                         (gdp/1_000_000_000.0)*share*.08)
            records.append({
                "id": f"{iso3}-ADM1-{i+1:03d}", "name": name,
                "polygon": [[round(x,4),round(y,4)] for x,y in simplify_ring(region["ring"])],
                "neighbors": [], "country": iso3, "owner": iso2,
                "country_name": country_name, "population": round(pop,2),
                "population_millions": round(pop/1_000_000.0,6),
                "income": round(income,3), "gold": round(income,3),
                "food": round(pop/1_000_000.0*.12,3),
                "materials": round((pop/1_000_000.0)*max(.1,industry/100.0)*.08,3),
                "development": development, "industry": industry,
                "garrison": 0.0, "buildings": [], "resource": "none",
                "city": "", "capital": i==capital_index,
                "capital_city": clean_name(profile.get("capital")) if i==capital_index else "",
                "fort_level": 2 if i==capital_index else 0,
                "center": [round(region["center"][0],4),round(region["center"][1],4)],
                "area_km2": round(region["area"],2)
            })
        # A light connected intra-country graph: each region links to its two
        # nearest same-country region centers; no artificial cross-border edges.
        for i, record in enumerate(records):
            nearest = sorted((j for j in range(len(records)) if j != i),
                key=lambda j: (records[i]["center"][0]-records[j]["center"][0])**2 +
                              (records[i]["center"][1]-records[j]["center"][1])**2)[:2]
            record["neighbors"] = [records[j]["id"] for j in nearest]
        records_by_iso2[iso2] = records
        output.extend(records)

    # Preserve playable cross-border movement using the profile neighbor catalog.
    profiles_by_iso2 = {str(p.get("id","")): p for p in profiles.values()}
    for iso2, left in records_by_iso2.items():
        profile = profiles_by_iso2.get(iso2, {})
        for neighbor_iso2 in profile.get("neighbors", []):
            neighbor_iso2 = str(neighbor_iso2)
            right = records_by_iso2.get(neighbor_iso2, [])
            if not right or iso2 >= neighbor_iso2:
                continue
            pairs = sorted(
                ((math.dist(a["center"], b["center"]), a, b) for a in left for b in right),
                key=lambda item: item[0]
            )
            for _, a, b in pairs[:2]:
                if b["id"] not in a["neighbors"]: a["neighbors"].append(b["id"])
                if a["id"] not in b["neighbors"]: b["neighbors"].append(a["id"])

    if not output:
        raise SystemExit("No province data generated; check Natural Earth source and country catalog.")
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps({
        "version": 1, "generator": "Tools/generate_world_provinces.py",
        "source": "Natural Earth 10m Admin-1 (public domain); country polygons for countries without admin-1",
        "projection": "equirectangular", "province_count": len(output),
        "provinces": output
    }, ensure_ascii=False, separators=(",",":")), encoding="utf-8")
    print(f"Generated {len(output)} named administrative provinces -> {args.output}")

    # Keep the 1936 ownership overlay in sync with generated province IDs.
    # Scenario countries receive their scenario IDs; all other territories
    # retain their ISO-2 owner and are displayed as unknown unless scenario data exists.
    scenario_path = ROOT / "Data" / "4x" / "scenario_1936.json"
    if scenario_path.exists():
        scenario = json.loads(scenario_path.read_text(encoding="utf-8"))
        roster = {str(n.get("province_owner_id","")): str(n.get("id",""))
                  for n in scenario.get("nations", []) if n.get("province_owner_id")}
        owners = {p["id"]: str(p.get("owner",""))
                  for p in output if p.get("owner") and str(p.get("owner","")) in roster}
        capital_province_ids = {str(p.get("owner","")): str(p.get("id",""))
                                for p in output if p.get("capital") and str(p.get("owner","")) in roster}
        owner_path = ROOT / "Data" / "4x" / "province_owners_1936.json"
        owner_path.write_text(json.dumps({
            "scenario_id": "world_1936",
            "source": "scenario_1936.json roster joined to Natural Earth admin-1 owner codes",
            "source_status": "territory_proxy; historical claims not present are unknown",
            "matched_provinces": len(owners), "capital_province_ids": capital_province_ids, "owners": owners
        }, ensure_ascii=False, separators=(",",":")), encoding="utf-8")
        print(f"Updated 1936 ownership overlay: {len(owners)} provinces")

if __name__ == "__main__":
    main()
