#!/usr/bin/env python3
"""Data integrity tests for the generated world province catalog."""
import json
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
data = json.loads((ROOT / "Data/world_provinces.json").read_text(encoding="utf-8"))
provinces = data.get("provinces", [])
profiles = json.loads((ROOT / "Data/world_country_profiles.json").read_text(encoding="utf-8")).get("profiles", [])
profile_by_iso3 = {str(p.get("iso3","")): p for p in profiles if p.get("iso3")}
assert len(provinces) >= 1500, f"Expected >=1500 provinces, got {len(provinces)}"
population = defaultdict(float)
income = defaultdict(float)
names = defaultdict(set)
for p in provinces:
    country = str(p.get("country", ""))
    name = str(p.get("name", "")).strip()
    assert country and name and name.lower() != "unknown", f"Missing country/name: {p.get('id')}"
    assert name.casefold() not in names[country], f"Duplicate province name in {country}: {name}"
    names[country].add(name.casefold())
    population[country] += float(p.get("population", 0.0))
    income[country] += float(p.get("income", p.get("gold", 0.0)))
for country in names:
    assert population[country] > 0.0, f"{country} has no population"
    assert income[country] > 0.0, f"{country} has no income"
    profile = profile_by_iso3.get(country, {})
    area = float(profile.get("area_km2") or 0.0)
    people = float(profile.get("population") or 0.0)
    if area <= 50000.0 or (people <= 1000000.0 and area <= 500000.0):
        assert len(names[country]) <= 3, f"{country} is a small country but has {len(names[country])} provinces"
print(f"Validated {len(provinces)} provinces across {len(names)} countries")
