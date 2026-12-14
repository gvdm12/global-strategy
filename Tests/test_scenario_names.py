#!/usr/bin/env python3
"""Regression checks for verified historical names and scenario warnings."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def load(relative: str):
    return json.loads((ROOT / relative).read_text(encoding="utf-8"))


names_1914 = load("Data/4x/names_1914.json")
names_1936 = load("Data/4x/names_1936.json")
scenario_1914 = load("Data/4x/scenario_1914.json")
scenario_1936 = load("Data/4x/scenario_1936.json")
scenario_2025 = load("Data/4x/scenario_2025.json")

for names, scenario_id in ((names_1914, "world_1914"), (names_1936, "world_1936")):
    assert names["scenario_id"] == scenario_id
    policy = names.get("province_name_policy", {})
    assert policy.get("verified_entries_only") is True
    assert policy.get("unverified_fallback") == "keep_original_world_map_name"
    assert policy.get("unknown_entries_status") == "unverified"
    for province_id, entry in names.get("provinces", {}).items():
        assert isinstance(entry.get("verified"), bool), province_id
        if entry["verified"]:
            assert entry.get("name", "").strip(), province_id
        else:
            assert entry.get("name", "") == "", province_id
            assert entry.get("source_note", "").strip(), province_id
    for country_id, entry in names.get("countries", {}).items():
        assert isinstance(entry.get("verified"), bool), country_id
        if entry["verified"]:
            assert entry.get("name", "").strip(), country_id

assert names_1914["countries"]["RUS"]["name"] == "Российская империя"
assert names_1914["countries"]["TUR"]["name"] == "Османская империя"
assert names_1914["countries"]["DEU"]["name"] == "Германская империя"
assert names_1914["provinces"]["RUS-ADM1-045"]["name"] == "Санкт-Петербург"
assert names_1914["provinces"]["RUS-ADM1-051"]["name"] == "Екатеринбург"
assert names_1936["provinces"]["RUS-ADM1-012"]["name"] == "Ленинград"
assert names_1936["provinces"]["RUS-ADM1-051"]["name"] == "Свердловск"
assert names_1936["provinces"]["RUS-ADM1-081"]["verified"] is False
assert names_1936["provinces"]["RUS-ADM1-081"]["name"] == ""
assert names_1936["provinces"]["KAZ-ADM1-016"]["verified"] is False
assert names_1936["provinces"]["KAZ-ADM1-016"]["name"] == ""

coverage_1914 = scenario_1914.get("province_owner_coverage", {})
assert int(coverage_1914.get("matched", 0)) > 0
assert int(coverage_1914.get("unknown", 0)) > 0
assert "approximate" in scenario_1914.get("historical_accuracy", "")
assert "proxy" in scenario_1936.get("historical_accuracy", "")
assert "not_yet_verified" in scenario_2025.get("historical_accuracy", "")

service = (ROOT / "Scripts/scenario_names.gd").read_text(encoding="utf-8")
preview = (ROOT / "Scripts/scenario_preview.gd").read_text(encoding="utf-8")
assert "func province_name_status(" in service
assert "func province_name_tooltip(" in service
assert "func country_name_status(" in service
assert "func leader_name(" in service
assert "func flag_code(" in service
assert "func country_color(" in service
assert "func _scenario_warning(" in preview
assert "warning_text = _scenario_warning(scenario)" in preview
assert "ПРОВИНЦИЙ БЕЗ ПРОВЕРЕННОГО ВЛАДЕЛЬЦА" in preview
assert "ИСТОРИЧЕСКИЕ ВЛАДЕЛЬЦЫ ЧАСТИЧНО ПРИБЛИЗИТЕЛЬНЫ" in preview
assert "ГРАНИЦЫ НЕ ПРОВЕРЕНЫ" in preview

for relative in (
    "Scripts/map_canvas.gd",
    "Scripts/game_screen_ui_1.gd",
    "Scripts/game_screen_ui_2.gd",
    "Scripts/game_screen_ui_3.gd",
    "Scripts/game_screen_ui_layer_4.gd",
    "Scripts/4x/military_4x.gd",
    "Scripts/4x/diplomacy_4x.gd",
    "Scripts/4x/economy_4x.gd",
    "Scripts/4x/stage3_systems_4x.gd",
):
    source = (ROOT / relative).read_text(encoding="utf-8")
    assert "ScenarioNames." in source, relative

print("Historical scenario names and accuracy warnings: PASS")
