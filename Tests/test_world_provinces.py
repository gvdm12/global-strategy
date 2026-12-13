#!/usr/bin/env python3
"""Data integrity tests for the generated world province catalog."""
import json
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
data = json.loads((ROOT / "Data/world_provinces.json").read_text(encoding="utf-8"))
provinces = data.get("provinces", [])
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
print(f"Validated {len(provinces)} provinces across {len(names)} countries")
