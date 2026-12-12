#!/usr/bin/env python3
"""Generate a deterministic, offline world province dataset.

Input files are the compact Natural Earth country polygons and the project's
country/city catalog. No network access or third-party packages are required.

Usage:
    python Tools/generate_world_provinces.py
    python Tools/generate_world_provinces.py --target 2200
"""
from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[1]
COUNTRIES_PATH = ROOT / "Data" / "world_countries.txt"
PROFILES_PATH = ROOT / "Data" / "world_country_profiles.json"
CITIES_PATH = ROOT / "Data" / "world_cities.json"
OUTPUT_PATH = ROOT / "Data" / "world_provinces.json"
RESOURCE_TYPES = ("food", "oil", "gas", "coal", "iron", "timber", "rare_metals", "none")
CONTINENT_DENSITY = {"EU": 2.45, "AS": 1.85, "AF": 0.95, "NA": 1.0, "SA": 0.95, "OC": 0.75, "AN": 0.12}


def point_in_ring(point: tuple[float, float], ring: list[list[float]]) -> bool:
    x, y = point
    inside = False
    for i, current in enumerate(ring):
        previous = ring[i - 1]
        x1, y1 = float(previous[0]), float(previous[1])
        x2, y2 = float(current[0]), float(current[1])
        if (y1 > y) != (y2 > y):
            crossing = (x2 - x1) * (y - y1) / ((y2 - y1) or 1e-12) + x1
            if x < crossing:
                inside = not inside
    return inside


def ring_area(ring: list[list[float]]) -> float:
    return abs(sum(float(ring[i - 1][0]) * float(ring[i][1]) -
                   float(ring[i][0]) * float(ring[i - 1][1])
                   for i in range(len(ring))) * 0.5)


def halton(index: int, base: int) -> float:
    result, fraction = 0.0, 1.0 / base
    while index:
        result += fraction * (index % base)
        index //= base
        fraction /= base
    return result


def clip_half_plane(poly: list[tuple[float, float]], midpoint: tuple[float, float],
                    normal: tuple[float, float]) -> list[tuple[float, float]]:
    if not poly:
        return []
    def signed(p: tuple[float, float]) -> float:
        return (p[0] - midpoint[0]) * normal[0] + (p[1] - midpoint[1]) * normal[1]
    result: list[tuple[float, float]] = []
    previous = poly[-1]
    previous_value = signed(previous)
    for current in poly:
        current_value = signed(current)
        previous_inside, current_inside = previous_value <= 1e-9, current_value <= 1e-9
        if previous_inside != current_inside:
            ratio = previous_value / (previous_value - current_value)
            result.append((previous[0] + (current[0] - previous[0]) * ratio,
                           previous[1] + (current[1] - previous[1]) * ratio))
        if current_inside:
            result.append(current)
        previous, previous_value = current, current_value
    return result


def clip_subject_to_convex(subject: list[tuple[float, float]],
                           clipper: list[tuple[float, float]]) -> list[tuple[float, float]]:
    if len(subject) < 3 or len(clipper) < 3:
        return []
    signed_area = sum(clipper[i - 1][0] * clipper[i][1] -
                      clipper[i][0] * clipper[i - 1][1]
                      for i in range(len(clipper)))
    orientation = 1.0 if signed_area >= 0 else -1.0
    output = subject
    for i, a in enumerate(clipper):
        b = clipper[(i + 1) % len(clipper)]
        edge = (b[0] - a[0], b[1] - a[1])
        normal = (edge[1] * orientation, -edge[0] * orientation)
        output = clip_half_plane(output, a, normal)
        if len(output) < 3:
            return []
    return output


def simplify_ring(points: list[tuple[float, float]], tolerance: float = 0.045) -> list[list[float]]:
    if len(points) < 4:
        return [[round(x, 4), round(y, 4)] for x, y in points]
    closed = points[0] == points[-1]
    source = points[:-1] if closed else points
    keep = [source[0]]
    for point in source[1:-1]:
        if math.hypot(point[0] - keep[-1][0], point[1] - keep[-1][1]) >= tolerance:
            keep.append(point)
    keep.append(source[-1])
    if len(keep) < 3:
        keep = source[:]
    return [[round(x, 4), round(y, 4)] for x, y in keep]


def weighted_counts(countries: list[dict[str, Any]], target: int) -> list[int]:
    weights = []
    for country in countries:
        profile = country["profile"]
        area = max(1.0, float(profile.get("area_km2") or country["area"] * 12000.0))
        continent = str(profile.get("continent", ""))
        weights.append(math.sqrt(area) * CONTINENT_DENSITY.get(continent, 1.0))
    remaining = max(0, target - len(countries))
    total = sum(weights) or 1.0
    exact = [remaining * weight / total for weight in weights]
    counts = [1 + int(value) for value in exact]
    leftovers = target - sum(counts)
    order = sorted(range(len(countries)), key=lambda i: exact[i] - int(exact[i]), reverse=True)
    for index in order[:max(0, leftovers)]:
        counts[index] += 1
    return counts


def make_seed_points(ring: list[list[float]], count: int, seed_offset: int) -> list[tuple[float, float]]:
    xs = [float(p[0]) for p in ring]
    ys = [float(p[1]) for p in ring]
    min_x, max_x, min_y, max_y = min(xs), max(xs), min(ys), max(ys)
    result: list[tuple[float, float]] = []
    attempt = 1
    while len(result) < count and attempt < count * 500 + 500:
        index = seed_offset + attempt
        point = (min_x + halton(index, 2) * (max_x - min_x),
                 min_y + halton(index, 3) * (max_y - min_y))
        if point_in_ring(point, ring) and all(math.dist(point, old) > 0.015 for old in result):
            result.append(point)
        attempt += 1
    if not result:
        result.append(((min_x + max_x) * 0.5, (min_y + max_y) * 0.5))
    while len(result) < count:
        base = result[len(result) % len(result)]
        result.append((base[0] + 0.0001 * len(result), base[1] + 0.0001 * len(result)))
    return result


def polygon_area_km2(points: list[tuple[float, float]]) -> float:
    if len(points) < 3:
        return 0.0
    lat = sum(p[1] for p in points) / len(points)
    area = abs(sum(points[i - 1][0] * points[i][1] -
                   points[i][0] * points[i - 1][1]
                   for i in range(len(points))) * 0.5)
    return area * 111.32 * 111.32 * max(0.08, math.cos(math.radians(lat)))


def province_cells(ring: list[list[float]], seeds: list[tuple[float, float]],
                   province_ids: list[str]) -> list[dict[str, Any]]:
    xs, ys = [float(p[0]) for p in ring], [float(p[1]) for p in ring]
    min_x, max_x, min_y, max_y = min(xs), max(xs), min(ys), max(ys)
    result = []
    for i, seed in enumerate(seeds):
        cell = [(min_x - 0.01, min_y - 0.01), (max_x + 0.01, min_y - 0.01),
                (max_x + 0.01, max_y + 0.01), (min_x - 0.01, max_y + 0.01)]
        neighbors = []
        for j, other in enumerate(seeds):
            if i == j:
                continue
            midpoint = ((seed[0] + other[0]) * 0.5, (seed[1] + other[1]) * 0.5)
            normal = (other[0] - seed[0], other[1] - seed[1])
            cell = clip_half_plane(cell, midpoint, normal)
            if len(cell) < 3:
                break
            on_edge = sum(abs((p[0] - midpoint[0]) * normal[0] +
                              (p[1] - midpoint[1]) * normal[1]) < 1e-6 for p in cell)
            if on_edge >= 2:
                neighbors.append(province_ids[j])
        clipped = clip_subject_to_convex([(float(p[0]), float(p[1])) for p in ring], cell)
        if len(clipped) < 3:
            clipped = cell
        simplified = simplify_ring(clipped)
        if len(simplified) < 3:
            continue
        result.append({"index": i, "id": province_ids[i], "center": seed,
                       "polygon": simplified, "neighbors": neighbors,
                       "area": polygon_area_km2(clipped)})
    return result


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--target", type=int, default=2000)
    parser.add_argument("--countries", type=Path, default=COUNTRIES_PATH)
    parser.add_argument("--output", type=Path, default=OUTPUT_PATH)
    args = parser.parse_args()
    target = max(1500, min(3000, args.target))
    countries_json = json.loads(args.countries.read_text(encoding="utf-8"))
    profiles_json = json.loads(PROFILES_PATH.read_text(encoding="utf-8"))
    cities_json = json.loads(CITIES_PATH.read_text(encoding="utf-8")) if CITIES_PATH.exists() else {"places": []}
    profiles = {}
    for profile in profiles_json.get("profiles", []):
        for profile_name in (profile.get("name", ""), profile.get("map_name", "")):
            if profile_name:
                profiles[str(profile_name).casefold()] = profile
    countries = []
    for feature in countries_json.get("features", []):
        name = str(feature.get("n", "")).strip()
        profile = profiles.get(name.casefold())
        if not profile:
            continue
        geometry_type = feature.get("t")
        coordinates = feature.get("c", [])
        polygons = coordinates if geometry_type == "MultiPolygon" else [coordinates]
        rings = [poly[0] for poly in polygons if poly and len(poly[0]) >= 4]
        if not rings:
            continue
        area = sum(ring_area(ring) for ring in rings)
        countries.append({"name": name, "profile": profile, "rings": rings, "area": area})
    counts = weighted_counts(countries, target)
    cities_by_country: dict[str, list[dict[str, Any]]] = {}
    for city in cities_json.get("places", []):
        cities_by_country.setdefault(str(city.get("c", "")).casefold(), []).append(city)

    provinces: list[dict[str, Any]] = []
    country_provinces: dict[str, list[dict[str, Any]]] = {}
    country_id_by_iso2 = {str(c["profile"].get("id", "")): str(c["profile"].get("iso3", "")) for c in countries}
    for country_index, (country, country_count) in enumerate(zip(countries, counts)):
        profile = country["profile"]
        iso3 = str(profile.get("iso3", ""))
        rings = country["rings"]
        component_areas = [max(0.0001, ring_area(ring)) for ring in rings]
        allocations = [max(1, round(country_count * area / sum(component_areas))) for area in component_areas]
        while sum(allocations) > country_count and max(allocations) > 1:
            largest = max(range(len(allocations)), key=lambda i: allocations[i])
            allocations[largest] -= 1
        while sum(allocations) < country_count:
            largest = max(range(len(allocations)), key=lambda i: component_areas[i] / allocations[i])
            allocations[largest] += 1
        country_records = []
        for component_index, (ring, count) in enumerate(zip(rings, allocations)):
            ids = [f"{iso3}-{component_index + 1:02d}-{i + 1:03d}" for i in range(count)]
            seeds = make_seed_points(ring, count, 1 + country_index * 10007 + component_index * 503)
            cells = province_cells(ring, seeds, ids)
            country_records.extend(cells)
        if not country_records:
            continue
        city_values = cities_by_country.get(country["name"].casefold(), [])
        capital_city = str(profile.get("capital", ""))
        capital_candidates = [city for city in city_values if bool(city.get("k", False))]
        if capital_candidates:
            capital_city = str(capital_candidates[0].get("n", capital_city))
        cap_x = cap_y = None
        coords = profile.get("capital_coordinates")
        if isinstance(coords, dict):
            cap_x, cap_y = coords.get("x"), coords.get("y")
        if cap_x is None or cap_y is None:
            for city in city_values:
                if bool(city.get("k", False)):
                    cap_x, cap_y = city.get("x"), city.get("y")
                    break
        if cap_x is None or cap_y is None:
            cap_x = sum(p["center"][0] for p in country_records) / len(country_records)
            cap_y = sum(p["center"][1] for p in country_records) / len(country_records)
        capital_index = min(range(len(country_records)), key=lambda i: math.dist(country_records[i]["center"], (float(cap_x), float(cap_y))))
        total_area = sum(max(0.001, p["area"]) for p in country_records)
        population = max(0.0, float(profile.get("population") or 0.0))
        economy = profile.get("economy", {}) or {}
        gameplay = profile.get("gameplay", {}) or {}
        gdp = max(0.0, float(economy.get("gdp_usd") or 0.0))
        development = float(gameplay.get("development", 45))
        industry = float(gameplay.get("industry", 35))
        for i, province in enumerate(country_records):
            share = max(0.001, province["area"]) / total_area
            province_population = population * share
            resource_index = (country_index * 17 + i * 7) % len(RESOURCE_TYPES)
            resource = RESOURCE_TYPES[resource_index]
            if country["name"] in ("Saudi Arabia", "Kuwait", "Iraq", "Iran", "Qatar", "United Arab Emirates", "Russia", "Norway", "Nigeria", "Venezuela"):
                resource = "oil" if i % 3 else "gas"
            nearest_city = min(city_values, key=lambda city: math.dist(
                province["center"], (float(city.get("x", 0)), float(city.get("y", 0)))), default=None)
            city_name = str(nearest_city.get("n", "")) if nearest_city else ""
            if i == capital_index:
                city_name = capital_city
            province_id = province["id"]
            record = {
                "id": province_id,
                "name": city_name if city_name else f"{country['name']} Region {i + 1:02d}",
                "polygon": province["polygon"],
                "neighbors": province["neighbors"],
                "country": iso3,
                "owner": str(profile.get("id", iso3)),
                "country_name": country["name"],
                "population": round(province_population, 2),
                "population_millions": round(province_population / 1_000_000.0, 4),
                "income": round((province_population / 1_000_000.0) * (development * 0.035 + industry * 0.055) + (gdp / 1_000_000_000.0) * share * 0.08, 3),
                "gold": round((province_population / 1_000_000.0) * (development * 0.035 + industry * 0.055), 3),
                "food": round(province_population / 1_000_000.0 * 0.12, 3),
                "materials": round((province_population / 1_000_000.0) * max(0.1, industry / 100.0) * 0.08, 3),
                "development": round(development, 1),
                "industry": round(industry, 1),
                "garrison": 0.0,
                "buildings": [],
                "resource": resource,
                "city": city_name,
                "capital": i == capital_index,
                "capital_city": capital_city if i == capital_index else "",
                "fort_level": 2 if i == capital_index else (1 if (country_index + i) % 17 == 0 else 0),
                "center": [round(province["center"][0], 4), round(province["center"][1], 4)],
                "area_km2": round(province["area"], 2)
            }
            country_records[i] = record
            provinces.append(record)
        country_provinces[iso3] = country_records

    # Add a cross-border edge for each known neighboring country pair.
    for country in countries:
        iso3 = str(country["profile"].get("iso3", ""))
        left = country_provinces.get(iso3, [])
        for neighbor_iso2 in country["profile"].get("neighbors", []):
            neighbor_iso3 = country_id_by_iso2.get(str(neighbor_iso2), "")
            right = country_provinces.get(neighbor_iso3, [])
            if not left or not right or iso3 >= neighbor_iso3:
                continue
            candidate_pairs = sorted(
                ((math.dist(a["center"], b["center"]), a, b) for a in left for b in right),
                key=lambda item: item[0]
            )
            link_count = min(3, max(1, math.ceil(min(len(left), len(right)) / 5.0)))
            for _, a, b in candidate_pairs[:link_count]:
                if b["id"] not in a["neighbors"]:
                    a["neighbors"].append(b["id"])
                if a["id"] not in b["neighbors"]:
                    b["neighbors"].append(a["id"])

    for province in provinces:
        province["neighbors"] = sorted(set(province["neighbors"]))
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps({
        "version": 1,
        "generator": "Tools/generate_world_provinces.py",
        "projection": "equirectangular",
        "province_count": len(provinces),
        "provinces": provinces
    }, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print(f"Generated {len(provinces)} provinces -> {args.output}")


if __name__ == "__main__":
    main()
