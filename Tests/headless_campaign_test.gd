extends Node

const MIGRATOR = preload("res://Scripts/save_migrator.gd")
const MAP_CANVAS_SCRIPT = preload("res://Scripts/map_canvas.gd")

func _ready() -> void:
	call_deferred("_run")

func _fail(message: String) -> void:
	push_error("HEADLESS CAMPAIGN TEST FAILED: " + message)
	get_tree().quit(1)

func _run() -> void:
	var game_state = get_node("/root/GameState")
	var historical = get_node("/root/Historical4X")
	WorldMapData.ensure_loaded()
	if not WorldMapData.provinces_loaded or WorldMapData.provinces.size() < 1500:
		_fail("Local world province database did not load at the required scale")
		return
	if not WorldMapData.province_id_map_loaded:
		_fail("Generated province ID texture was not loaded")
		return
	if WorldMapData.last_load_time_ms > 5000.0:
		_fail("World map data load exceeded five seconds: %.1f ms" % WorldMapData.last_load_time_ms)
		return
	print("MAP LOAD PERFORMANCE: %.1f ms" % WorldMapData.last_load_time_ms)
	var sample_province: Dictionary = WorldMapData.provinces[0]
	if str(sample_province.get("id", "")).is_empty() or sample_province.get("points", PackedVector2Array()).size() < 3:
		_fail("Local province geometry is incomplete")
		return
	var sample_center: Vector2 = sample_province.get("center_point", Vector2.ZERO)
	if str(WorldMapData.get_province_at(sample_center).get("id", "")) != str(sample_province.get("id", "")):
		_fail("Province spatial grid did not resolve a known province center")
		return
	var sample_uv := Vector2((sample_center.x + 180.0) / 360.0, (90.0 - sample_center.y) / 180.0)
	if WorldMapData.get_province_id_at_map_uv(sample_uv) != str(sample_province.get("id", "")):
		_fail("Province ID texture did not resolve a known province center in O(1)")
		return
	print("TEST: scenario catalog metadata")
	for scenario_path in ["res://Data/4x/scenario_1936.json", "res://Data/4x/scenario_1914.json", "res://Data/4x/scenario_2025.json"]:
		if not FileAccess.file_exists(scenario_path):
			_fail("Missing scenario catalog file: " + scenario_path)
			return
		var scenario_file := FileAccess.open(scenario_path, FileAccess.READ)
		var scenario_json = JSON.parse_string(scenario_file.get_as_text())
		if typeof(scenario_json) != TYPE_DICTIONARY:
			_fail("Scenario catalog JSON is invalid: " + scenario_path)
			return
		var required_fields := ["id", "start_date", "province_owners", "leaders"]
		if not scenario_path.contains("scenario_1936.json"):
			required_fields.append_array(["relations", "armies", "goals", "start_events"])
		for required_field in required_fields:
			if not scenario_json.has(required_field):
				_fail("Scenario field is missing: " + required_field + " in " + scenario_path)
				return
	var preview_script = load("res://Scripts/scenario_preview.gd").new()
	for preview_case in [
		["world_1914", "res://Data/4x/scenario_1914.json", "ПРОВИНЦИЙ"],
		["world_1936", "res://Data/4x/scenario_1936.json", "ПРИБЛИЗИТЕЛЬНЫ"],
		["world_2025", "res://Data/4x/scenario_2025.json", "НЕ ПРОВЕРЕНЫ"]
	]:
		var preview_data = JSON.parse_string(FileAccess.get_file_as_string(str(preview_case[1])))
		preview_script.set("scenario_id", str(preview_case[0]))
		var warning := str(preview_script.call("_scenario_warning", preview_data))
		if warning.is_empty() or not warning.contains(str(preview_case[2])):
			_fail("Scenario preview did not show the expected historical-data warning for " + str(preview_case[0]))
			return
	GameState.pending_scenario_id = "world_1914"
	historical._load_data()
	if str(historical.data.get("scenario", {}).get("id", "")) != "world_1914" or int(historical.data.get("scenario", {}).get("start_year", 0)) != 1914:
		_fail("1914 scenario was not selected by the scenario loader")
		return
	if ScenarioNames.country_name("RUS", "Russia") != "Российская империя":
		_fail("1914 Russian Empire name was not resolved by ScenarioNames")
		return
	if ScenarioNames.flag_code("DEU") != "DE":
		_fail("1914 country flag alias was not resolved")
		return
	if ScenarioNames.country_color("DEU", Color.BLACK).is_equal_approx(Color.BLACK):
		_fail("1914 German Empire map color was not loaded")
		return
	if ScenarioNames.leader_name("AUT", "unknown") != "Franz Joseph I":
		_fail("1914 Austro-Hungarian leader was not resolved from scenario data")
		return
	if ScenarioNames.province_name("RUS-ADM1-051", "Sverdlovsk") != "Екатеринбург":
		_fail("1914 Yekaterinburg historical province name was not resolved")
		return
	if ScenarioNames.province_name("RUS-ADM1-081", "Komi Republic") != "Komi Republic":
		_fail("Unverified 1914 province name did not preserve its source name")
		return
	if ScenarioNames.province_name_status("RUS-ADM1-081") != "unverified" or not ScenarioNames.province_name_tooltip("RUS-ADM1-081").contains("не подтверждено"):
		_fail("Unverified 1914 province was not marked as unverified")
		return
	if ScenarioNames.country_name_status("RUS") != "verified":
		_fail("Verified 1914 country name status was not exposed")
		return
	GameState.pending_scenario_id = "world_1936"
	historical._load_data()
	if str(historical.data.get("scenario", {}).get("id", "")) != "world_1936":
		_fail("1936 scenario could not be loaded for historical-name checks")
		return
	if ScenarioNames.province_name("RUS-ADM1-012", "Leningrad") != "Ленинград":
		_fail("1936 Leningrad historical name was not resolved")
		return
	if ScenarioNames.province_name_status("KAZ-ADM1-016") != "unverified":
		_fail("Unverified 1936 province was not marked as unverified")
		return
	if ScenarioNames.country_name("TUR", "Turkey") != "Турция":
		_fail("1936 Turkey name was not resolved from the scenario")
		return
	if ScenarioNames.leader_name("TUR", "unknown") != "Mustafa Kemal Atatürk":
		_fail("1936 Turkish leader was not resolved from the scenario")
		return
	if ScenarioNames.flag_code("SOV") != "RU":
		_fail("1936 Soviet country flag alias was not resolved")
		return
	GameState.pending_scenario_id = "world_2025"
	historical._load_data()
	if str(historical.data.get("scenario", {}).get("id", "")) != "world_2025" or int(historical.data.get("scenario", {}).get("start_year", 0)) != 2025:
		_fail("2025 scenario was not selected by the scenario loader")
		return
	var ownership_file := FileAccess.open("res://Data/4x/province_owners_1914.json", FileAccess.READ)
	if ownership_file == null:
		_fail("1914 province ownership overlay is missing")
		return
	var ownership_json = JSON.parse_string(ownership_file.get_as_text())
	if typeof(ownership_json) != TYPE_DICTIONARY:
		_fail("1914 province ownership overlay is invalid JSON")
		return
	var owner_map: Dictionary = ownership_json.get("owners", {})
	if owner_map.size() < 1000:
		_fail("1914 ownership overlay coverage is below the minimum accepted threshold")
		return
	GameState.pending_scenario_id = "world_1914"
	var historical_profile := {
		"id": "DEU", "iso3": "DEU", "name": "German Empire", "map_name": "Germany",
		"capital": "Berlin", "population": 0, "area_km2": 0,
		"gameplay": {"stability": 50, "development": 50, "industry": 50, "agriculture": 50, "infrastructure": 50}
	}
	game_state.start_new_game(historical_profile, [])
	if int(game_state.campaign_state.get("year", 0)) != 1914 or str(game_state.campaign_state.get("player_id", "")) != "DEU":
		_fail("1914 scenario did not initialize with the selected historical polity")
		return
	var german_provinces := 0
	var unknown_provinces := 0
	for province_value in game_state.campaign_state.get("provinces", []):
		if typeof(province_value) != TYPE_DICTIONARY:
			continue
		var scenario_province: Dictionary = province_value
		if str(scenario_province.get("owner", "")) == "DEU":
			german_provinces += 1
		if bool(scenario_province.get("owner_unknown", false)):
			unknown_provinces += 1
	if german_provinces < 10 or unknown_provinces < 1:
		_fail("1914 ownership was not applied or unknown territories were not preserved")
		return
	if str(game_state.campaign_state.get("player_capital_id", "")).is_empty():
		_fail("1914 German capital marker was not assigned from the historical capital lookup")
		return
	var has_start_event := false
	for event_entry in game_state.event_log:
		if "эрцгерцога" in str(event_entry).to_lower():
			has_start_event = true
			break
	if not has_start_event:
		_fail("1914 start event was not added to the event journal")
		return
	GameState.pending_scenario_id = "world_2025"
	var modern_profile := {
		"id": "DE", "iso3": "DEU", "name": "Germany", "map_name": "Germany",
		"capital": "Berlin", "population": 0, "area_km2": 0
	}
	game_state.start_new_game(modern_profile, [])
	if int(game_state.campaign_state.get("year", 0)) != 2025:
		_fail("2025 scenario did not initialize at the requested date")
		return
	if game_state.campaign_state.get("relations", []).size() < 150:
		_fail("2025 scenario did not initialize its country roster")
		return
	if str(game_state.campaign_state.get("player_id", "")) != "DE":
		_fail("2025 scenario did not preserve the current map owner ID")
		return
	GameState.pending_scenario_id = "world_1936"
	historical._load_data()
	if ScenarioNames.country_name("SOV", "Soviet Union") != "СССР":
		_fail("1936 Soviet country name was not resolved by ScenarioNames")
		return
	if ScenarioNames.flag_code("SOV") != "RU":
		_fail("1936 Soviet flag alias was not resolved")
		return
	if ScenarioNames.country_color("SOV", Color.BLACK).is_equal_approx(Color.BLACK):
		_fail("1936 Soviet map color was not loaded")
		return
	if ScenarioNames.province_name("RUS-ADM1-012", "Leningrad") != "Ленинград":
		_fail("1936 Leningrad historical province name was not resolved")
		return
	if ScenarioNames.province_name("RUS-ADM1-051", "Sverdlovsk") != "Свердловск":
		_fail("1936 Sverdlovsk historical province name was not resolved")
		return
	if ScenarioNames.province_name("RUS-ADM1-081", "Komi Republic") != "Komi Republic":
		_fail("Unverified 1936 Komi province name did not preserve its source name")
		return
	print("TEST: start scenario")
	var profile := {
		"id": "DE",
		"iso3": "DEU",
		"name": "Germany",
		"map_name": "Germany",
		"capital": "Berlin",
		"population": 83000000,
		"area_km2": 357000,
		"economy": {"gdp_usd": 400000000000.0, "gdp_year": 1936},
		"gameplay": {"development": 65, "industry": 70, "stability": 60}
	}
	game_state.start_new_game(profile, WorldMapData.country_profiles)
	if not historical.initialized:
		_fail("Scenario campaign did not initialize")
		return
	if str(game_state.president_name) != "Adolf Hitler":
		_fail("1936 leader data was not used instead of the modern leader catalog")
		return
	if str(game_state.campaign_state.get("player_name", "")) != "Германия":
		_fail("1936 country name did not come from scenario data")
		return
	if float(game_state.campaign_state.get("income", 0.0)) <= 0.0 or float(game_state.campaign_state.get("population", 0.0)) <= 0.0:
		_fail("Player population/income were not aggregated from owned provinces")
		return
	var turkey_totals: Dictionary = game_state.campaign_state.get("country_totals", {}).get("TR", {})
	if float(turkey_totals.get("population", 0.0)) <= 0.0 or float(turkey_totals.get("income", 0.0)) <= 0.0:
		_fail("Türkiye has zero population or income in the 1936 country overview")
	var turkey_relation_found := false
	var unknown_kazakhstan_found := false
	for relation_value in game_state.campaign_state.get("relations", []):
		if typeof(relation_value) != TYPE_DICTIONARY:
			continue
		var relation: Dictionary = relation_value
		if str(relation.get("id", "")) == "TR":
			turkey_relation_found = str(relation.get("name", "")) == "Турция" and str(relation.get("leader_name", "")) == "Mustafa Kemal Atatürk"
		if str(relation.get("id", "")) == "KZ":
			unknown_kazakhstan_found = str(relation.get("name", "")) == "unknown" and str(relation.get("leader_name", "")) == "unknown"
	if not turkey_relation_found or not unknown_kazakhstan_found:
		_fail("1936 relations exposed modern country names or leaders instead of scenario/unknown values")
	if game_state.campaign_state.is_empty():
		_fail("Canonical campaign state is empty")
		return
	if game_state.campaign_state.get("provinces", []).size() < 1500:
		_fail("Full local world provinces did not enter the campaign state")
		return
	if not game_state.campaign_state.has("legacy"):
		_fail("Legacy UI state was not namespaced under canonical campaign")
		return

	var map_canvas = MAP_CANVAS_SCRIPT.new()
	map_canvas.size = Vector2(1280.0, 720.0)
	add_child(map_canvas)
	await get_tree().process_frame
	await get_tree().process_frame
	if map_canvas.map_viewport == null or map_canvas.map_viewport.get_child_count() == 0:
		_fail("Map canvas did not create its cached local province viewport")
		return
	var map_renderer = map_canvas.map_viewport.get_child(0)
	if map_renderer.get("province_shapes").size() < 1500:
		_fail("Map renderer did not receive the full local province geometry")
		return
	await get_tree().process_frame
	map_canvas.queue_free()
	await get_tree().process_frame
	print("TEST: single-source aliases")
	game_state.campaign_state["shared_probe"] = "visible"
	if str(historical.state.get("shared_probe", "")) != "visible":
		_fail("Historical4X is not reading the same campaign Dictionary")
		return
	game_state.campaign_state.erase("shared_probe")
	var initial_gold := float(game_state.campaign_state.get("resources", {}).get("gold", 0.0))
	game_state.country_state.treasury = initial_gold + 1.0
	if not is_equal_approx(float(game_state.campaign_state.get("resources", {}).get("gold", 0.0)), initial_gold + 1.0):
		_fail("CountryState treasury is not backed by campaign resources")
		return
	game_state.country_state.treasury = initial_gold
	game_state.auto_turn_speed = 5
	game_state.auto_turn_enabled = true
	if int(game_state.campaign_state.get("auto_turn_speed", 0)) != 5 or not bool(game_state.campaign_state.get("auto_turn_enabled", false)):
		_fail("Auto-turn settings are not stored in canonical campaign")
		return
	game_state.auto_turn_enabled = false
	print("TEST: persistent user settings")
	GameState.set_user_setting("master_volume", 0.65)
	GameState.set_user_setting("auto_turn_speed", 3)
	GameState.set_user_setting("language", "en")
	var settings_config := ConfigFile.new()
	if settings_config.load("user://world_dominion_settings.cfg") != OK:
		_fail("Global user settings were not persisted")
		return
	if not is_equal_approx(float(settings_config.get_value("audio", "master_volume", 0.0)), 0.65) or int(settings_config.get_value("gameplay", "auto_turn_speed", 0)) != 3 or str(settings_config.get_value("interface", "language", "")) != "en":
		_fail("Saved audio, speed or language settings do not match the selected values")
		return
	GameState.set_user_setting("master_volume", 0.8)
	GameState.set_user_setting("auto_turn_speed", 5)
	GameState.set_user_setting("language", "ru")
	print("TEST: scenario map preview")
	var preview := Control.new()
	preview.set_script(load("res://Scripts/scenario_preview.gd"))
	preview.size = Vector2(640.0, 320.0)
	add_child(preview)
	await get_tree().process_frame
	if preview.get("shapes").size() < 1000:
		_fail("Scenario preview did not load the local province boundaries")
		return
	preview.call("set_scenario", "world_1914")
	await get_tree().process_frame
	if preview.get("shapes").size() < 1000:
		_fail("1914 scenario preview did not retain the start-border geometry")
		return
	preview.queue_free()
	await get_tree().process_frame

	print("TEST: stage three economy, diplomacy and armies")
	var campaign: Dictionary = game_state.campaign_state
	if int(campaign.get("diplomacy_points", 0)) < 12:
		_fail("Diplomacy points were not initialized")
		return
	var province_by_id: Dictionary = {}
	for province_value in campaign.get("provinces", []):
		if typeof(province_value) == TYPE_DICTIONARY:
			province_by_id[str(province_value.get("id", ""))] = province_value
	var border_province_id := ""
	var target_province_id := ""
	var target_country_id := ""
	var player_id := str(campaign.get("player_id", ""))
	for province_value in campaign.get("provinces", []):
		if typeof(province_value) != TYPE_DICTIONARY or str(province_value.get("owner", "")) != player_id:
			continue
		for neighbor_value in province_value.get("neighbors", []):
			var neighbor_id := str(neighbor_value)
			var neighbor: Dictionary = province_by_id.get(neighbor_id, {})
			if neighbor.is_empty() or str(neighbor.get("owner", "")) == player_id:
				continue
			for relation_value in campaign.get("relations", []):
				if typeof(relation_value) == TYPE_DICTIONARY and str(relation_value.get("id", "")) == str(neighbor.get("owner", "")):
					border_province_id = str(province_value.get("id", ""))
					target_province_id = neighbor_id
					target_country_id = str(neighbor.get("owner", ""))
					break
			if not target_country_id.is_empty():
				break
		if not target_country_id.is_empty():
			break
	if target_country_id.is_empty():
		_fail("Could not find a neighboring foreign province for the selected scenario")
		return
	var diplomacy_test_state: Dictionary = campaign.duplicate(true)
	var diplomacy_relations: Array = diplomacy_test_state.get("relations", [])
	var diplomacy_relation_index := -1
	for diplomacy_index in range(diplomacy_relations.size()):
		if typeof(diplomacy_relations[diplomacy_index]) == TYPE_DICTIONARY and str(diplomacy_relations[diplomacy_index].get("id", "")) == target_country_id:
			diplomacy_relation_index = diplomacy_index
			break
	if diplomacy_relation_index < 0:
		_fail("Could not prepare a diplomatic action test relation")
		return
	var diplomacy_relation: Dictionary = diplomacy_relations[diplomacy_relation_index]
	diplomacy_relation["status"] = "peace"
	diplomacy_relation["trust"] = 90
	diplomacy_relation["non_aggression"] = false
	diplomacy_relation["trade"] = false
	diplomacy_relation["guaranteed"] = false
	diplomacy_relation["military_access"] = false
	diplomacy_relations[diplomacy_relation_index] = diplomacy_relation
	diplomacy_test_state["relations"] = diplomacy_relations
	var diplomacy_test_resources: Dictionary = diplomacy_test_state.get("resources", {}).duplicate(true)
	diplomacy_test_resources["gold"] = 100.0
	diplomacy_test_state["resources"] = diplomacy_test_resources
	diplomacy_test_state["diplomacy_points"] = 20
	var diplomacy_actions := [
		{"id":"non_aggression","cost":2},
		{"id":"alliance","cost":5},
		{"id":"trade","cost":3},
		{"id":"guarantee","cost":3},
		{"id":"access","cost":2},
		{"id":"gift","cost":2}
	]
	var expected_diplomacy_points := 20
	for action_value in diplomacy_actions:
		var action_id := str(action_value["id"])
		if not Stage3Systems4X.diplomatic_action(diplomacy_test_state, target_country_id, action_id):
			_fail("Diplomatic action was rejected despite valid conditions: " + action_id)
			return
		expected_diplomacy_points -= int(action_value["cost"])
		if int(diplomacy_test_state.get("diplomacy_points", -1)) != expected_diplomacy_points:
			_fail("Diplomatic action did not deduct the documented cost: " + action_id)
			return
	var vassal_test_state: Dictionary = campaign.duplicate(true)
	vassal_test_state["diplomacy_points"] = 10
	vassal_test_state["military_power"] = 200.0
	var vassal_relations: Array = vassal_test_state.get("relations", [])
	for vassal_index in range(vassal_relations.size()):
		if typeof(vassal_relations[vassal_index]) != TYPE_DICTIONARY or str(vassal_relations[vassal_index].get("id", "")) != target_country_id:
			continue
		var vassal_relation: Dictionary = vassal_relations[vassal_index]
		vassal_relation["status"] = "peace"
		vassal_relation["trust"] = 95
		vassal_relation["power"] = 40.0
		vassal_relations[vassal_index] = vassal_relation
		break
	vassal_test_state["relations"] = vassal_relations
	if not Stage3Systems4X.diplomatic_action(vassal_test_state, target_country_id, "vassal") or int(vassal_test_state.get("diplomacy_points", -1)) != 0:
		_fail("Vassalization did not enforce its 10-point diplomatic cost")
		return
	vassal_test_state["diplomacy_points"] = 2
	if not Stage3Systems4X.diplomatic_action(vassal_test_state, target_country_id, "release_vassal") or int(vassal_test_state.get("diplomacy_points", -1)) != 0:
		_fail("Releasing a vassal did not enforce its 2-point diplomatic cost")
		return
	if not historical.file_territorial_claim(target_country_id, target_province_id):
		_fail("Could not file a territorial claim on a neighboring province")
		return
	if not historical.justify_war(target_country_id, "territorial_claim", target_province_id):
		_fail("War justification did not consume diplomacy points")
		return
	if not historical.declare_war(target_country_id):
		_fail("War could not be declared after a valid casus belli")
		return
	var unit_id := ""
	for unit_value in historical.data.get("units", []):
		if typeof(unit_value) == TYPE_DICTIONARY and str(unit_value.get("era", "industrial")) == str(campaign.get("era", "industrial")):
			unit_id = str(unit_value.get("id", ""))
			break
	if unit_id.is_empty():
		_fail("No recruitable unit was found for the current era")
		return
	var before_recruit: int = campaign.get("armies", []).size()
	if not historical.recruit(unit_id, border_province_id) or not historical.recruit(unit_id, border_province_id):
		_fail("Recruitment in an owned province failed")
		return
	var new_armies: Array = []
	for army_value in campaign.get("armies", []):
		if typeof(army_value) == TYPE_DICTIONARY and str(army_value.get("owner", "")) == player_id and str(army_value.get("location", "")) == border_province_id:
			new_armies.append(army_value)
	if new_armies.size() < 2:
		_fail("New armies were not placed in the requested province")
		return
	var merge_first := int(new_armies[new_armies.size() - 2].get("id", -1))
	var merge_second := int(new_armies[new_armies.size() - 1].get("id", -1))
	if not historical.merge_armies(merge_first, merge_second):
		_fail("Army stacks at the same province could not be merged")
		return
	if campaign.get("armies", []).size() != before_recruit + 1:
		_fail("Army merge did not remove the redundant stack")
		return
	var split_source: Dictionary = {}
	for army_value in campaign.get("armies", []):
		if typeof(army_value) == TYPE_DICTIONARY and int(army_value.get("id", -1)) == merge_first:
			split_source = army_value
			break
	var split_strength_before := float(split_source.get("strength", 0.0))
	var split_new_id := int(campaign.get("next_army_id", 1))
	if not historical.split_army(merge_first):
		_fail("Army stack could not be split")
		return
	var split_strength_after := 0.0
	for army_value in campaign.get("armies", []):
		if typeof(army_value) == TYPE_DICTIONARY and int(army_value.get("id", -1)) in [merge_first, split_new_id]:
			split_strength_after += float(army_value.get("strength", 0.0))
	if absf(split_strength_after - split_strength_before) > 0.1:
		_fail("Army split did not preserve total stack strength")
		return
	var movement_options: Array = historical.movement_targets(merge_first)
	var can_reach_target := false
	for movement_value in movement_options:
		if typeof(movement_value) == TYPE_DICTIONARY and str(movement_value.get("id", "")) == target_province_id:
			can_reach_target = true
	if not can_reach_target or not historical.move_army(merge_first, target_province_id):
		_fail("Army movement did not use the generated province adjacency graph")
		return
	var battle_state: Dictionary = campaign.duplicate(true)
	battle_state["statistics"] = {}
	battle_state["battle_history"] = []
	var battle_target: Dictionary = {}
	for battle_province_value in battle_state.get("provinces", []):
		if typeof(battle_province_value) == TYPE_DICTIONARY and str(battle_province_value.get("id", "")) == target_province_id:
			battle_target = battle_province_value
			break
	if battle_target.is_empty():
		_fail("Could not copy the target province for a battle simulation")
		return
	battle_target["fort_level"] = 0
	battle_target["garrison"] = 0.0
	battle_target["garrison_morale"] = 100
	battle_target["terrain"] = "plains"
	var battle_attacker := {"id":900001,"owner":player_id,"location":border_province_id,"destination":target_province_id,"unit_id":unit_id,"strength":500.0,"morale":100,"movement_progress":1}
	var battle_defender := {"id":900002,"owner":target_country_id,"location":target_province_id,"unit_id":unit_id,"strength":30.0,"morale":55,"movement_progress":0}
	battle_state["armies"] = [battle_attacker, battle_defender]
	Military4X._resolve_province_battle(battle_state, battle_attacker, battle_target, target_province_id, historical.data)
	if battle_state.get("battle_history", []).size() != 1 or int(battle_state.get("statistics", {}).get("battles_won", 0)) != 1:
		_fail("Battle result was not recorded in the campaign statistics")
		return
	if str(battle_target.get("occupied_by", "")) != player_id or str(battle_attacker.get("location", "")) != target_province_id:
		_fail("Winning a battle did not occupy the target province")
		return
	if float(battle_attacker.get("strength", 500.0)) >= 500.0 or int(battle_attacker.get("morale", 100)) >= 100:
		_fail("Battle casualties or morale losses were not applied to the winning army")
		return
	var peace_test_state: Dictionary = campaign.duplicate(true)
	peace_test_state["diplomacy_points"] = 10
	for peace_relation_value in peace_test_state.get("relations", []):
		if typeof(peace_relation_value) == TYPE_DICTIONARY and str(peace_relation_value.get("id", "")) == target_country_id:
			peace_relation_value["status"] = "war"
			peace_relation_value["peace_offer"] = {}
	for peace_province_value in peace_test_state.get("provinces", []):
		if typeof(peace_province_value) == TYPE_DICTIONARY and str(peace_province_value.get("id", "")) == target_province_id:
			peace_province_value["occupied_by"] = player_id
	var diplomacy_points_before_offer := int(peace_test_state.get("diplomacy_points", 0))
	if not Diplomacy4X.offer_peace(peace_test_state, target_country_id, [target_province_id], 0.0, "annexation"):
		_fail("Peace conference could not submit a selected occupied province")
		return
	var peace_relation: Dictionary = {}
	for peace_relation_value in peace_test_state.get("relations", []):
		if typeof(peace_relation_value) == TYPE_DICTIONARY and str(peace_relation_value.get("id", "")) == target_country_id:
			peace_relation = peace_relation_value
			break
	var peace_offer: Dictionary = peace_relation.get("peace_offer", {})
	if peace_offer.get("province_ids", []) != [target_province_id] or int(peace_test_state.get("diplomacy_points", 0)) != diplomacy_points_before_offer - 2:
		_fail("Peace conference did not preserve province selection or spend diplomacy points")
		return
	for settlement_value in ["vassal", "contribution"]:
		var settlement_state: Dictionary = campaign.duplicate(true)
		settlement_state["diplomacy_points"] = 10
		for settlement_relation_value in settlement_state.get("relations", []):
			if typeof(settlement_relation_value) == TYPE_DICTIONARY and str(settlement_relation_value.get("id", "")) == target_country_id:
				settlement_relation_value["status"] = "war"
				settlement_relation_value["peace_offer"] = {}
		var requested_reparations := 30.0 if settlement_value == "contribution" else 0.0
		if not Diplomacy4X.offer_peace(settlement_state, target_country_id, [], requested_reparations, settlement_value):
			_fail("Peace conference could not submit " + settlement_value + " settlement")
			return
		var settlement_relation: Dictionary = {}
		for settlement_relation_value in settlement_state.get("relations", []):
			if typeof(settlement_relation_value) == TYPE_DICTIONARY and str(settlement_relation_value.get("id", "")) == target_country_id:
				settlement_relation = settlement_relation_value
				break
		var settlement_offer: Dictionary = settlement_relation.get("peace_offer", {})
		if str(settlement_offer.get("settlement", "")) != settlement_value or float(settlement_offer.get("reparations", 0.0)) > 25.0:
			_fail("Peace settlement type or reparations cap was not saved correctly")
			return
	var economy_test_state: Dictionary = campaign.duplicate(true)
	var economy_resources: Dictionary = economy_test_state.get("resources", {})
	economy_resources["gold"] = 500.0
	economy_resources["materials"] = 500.0
	economy_test_state["resources"] = economy_resources
	if not Economy4X.queue_construction(economy_test_state, border_province_id, "market"):
		_fail("Economy could not queue a market in an owned province")
		return
	if economy_test_state.get("construction_queue", []).is_empty() or str(economy_test_state["construction_queue"][0].get("province_id", "")) != border_province_id:
		_fail("Construction queue did not retain the target province ID")
		return
	for _construction_month in range(2):
		Economy4X.process_month(economy_test_state, historical.data)
	var market_completed := false
	for economy_province_value in economy_test_state.get("provinces", []):
		if typeof(economy_province_value) != TYPE_DICTIONARY or str(economy_province_value.get("id", "")) != border_province_id:
			continue
		for building_value in economy_province_value.get("buildings", []):
			if typeof(building_value) == TYPE_DICTIONARY and str(building_value.get("id", "")) == "market":
				market_completed = true
	if not market_completed:
		_fail("Queued market did not complete after its construction time")
		return
	var debt_before := float(campaign.get("debt", 0.0))
	if not historical.take_loan(25.0) or not is_equal_approx(float(campaign.get("debt", 0.0)), debt_before + 25.0):
		_fail("Public loan did not increase saved debt")
		return
	if not historical.repay_debt(10.0) or not is_equal_approx(float(campaign.get("debt", 0.0)), debt_before + 15.0):
		_fail("Debt repayment did not reduce the outstanding balance")
		return
	if not Diplomacy4X.act(campaign, target_country_id, "peace"):
		_fail("The headless military integration test could not close its temporary war")
		return
	for army_value in campaign.get("armies", []):
		if typeof(army_value) == TYPE_DICTIONARY and str(army_value.get("owner", "")) == player_id:
			army_value["destination"] = ""
			army_value["movement_progress"] = 0

	print("TEST: migrate legacy v3 save")
	var legacy_save := {
		"version": 3,
		"current_turn": 4,
		"current_year": 1936,
		"current_month": 4,
		"country_profile": profile,
		"country_state": {
			"id": "DEU", "name": "Germany", "population": 83000000,
			"area_km2": 357000, "development": 60, "industry": 55,
			"agriculture": 45, "infrastructure": 50, "stability": 62,
			"treasury": 125.0, "resources": []
		},
		"armies": [{"id": 7, "name": "1-я армия", "location": "Berlin", "soldiers": 3000, "morale": 65}],
		"buildings": [{"city":"Berlin","id":"factory","name":"Фабрика","upkeep":1.0}],
		"city_buildings": {"Berlin":[{"id":"road","name":"Дорога","upkeep":0.2}]},
		"construction_queue": [{"target_type":"city","city":"Berlin","building":{"id":"school","name":"Школа","upkeep":0.5},"days_remaining":30}],
		"relations": [{"id": "FRA", "name": "France", "map_name": "France", "relation": 70, "trade": true}],
		"campaign_state": {
			"turn": 4, "year": 1936, "month": 4, "player_id": "DEU", "player_name": "Germany",
			"resources": {"gold": 80.0, "food": 40.0, "materials": 20.0},
			"provinces": [{"id": "P01", "name": "Berlin", "owner": "DEU", "capital": true}],
			"relations": [{"id": "FRA", "name": "France", "status": "peace", "trust": 50}],
			"armies": []
		}
	}
	var migrated: Dictionary = MIGRATOR.migrate(legacy_save)
	var migrated_state: Dictionary = migrated.get("campaign_state", {})
	if int(migrated.get("version", 0)) != MIGRATOR.CURRENT_VERSION:
		_fail("Legacy save version was not upgraded")
		return
	if str(migrated_state.get("legacy", {}).get("country_profile", {}).get("id", "")) != "DE":
		_fail("Legacy country profile was lost during migration")
		return
	var debug_army_location := str(migrated_state.get("armies", [])[0].get("location", "")) if not migrated_state.get("armies", []).is_empty() else "EMPTY"
	if migrated_state.get("armies", []).is_empty() or not debug_army_location.begins_with("DEU-"):
		_fail("Legacy army was not mapped to the generated German province: " + debug_army_location)
		return
	if migrated_state.get("legacy", {}).has("armies"):
		_fail("A second legacy army collection remains after migration")
		return
	if migrated_state.get("legacy", {}).get("legacy_relations", []).is_empty() or str(migrated_state["legacy"]["legacy_relations"][0].get("id", "")) != "FR":
		_fail("Legacy diplomatic fields were not preserved and normalized for relation merge")
		return
	var migrated_army_location := str(migrated_state.get("armies", [])[0].get("location", ""))
	var migrated_target: Dictionary = {}
	for migrated_province_value in migrated_state.get("provinces", []):
		if typeof(migrated_province_value) == TYPE_DICTIONARY and str(migrated_province_value.get("id", "")) == migrated_army_location:
			migrated_target = migrated_province_value
			break
	if migrated_target.is_empty() or migrated_target.get("buildings", []).size() != 2:
		_fail("Legacy completed buildings were not preserved on the mapped world province")
		return
	if migrated_state.get("construction_queue", []).is_empty() or str(migrated_state["construction_queue"][0].get("building_id", "")) != "school":
		_fail("Legacy construction queue was not migrated into the 4X economy")
		return
	if str(migrated_state["construction_queue"][0].get("province_id", "")) != migrated_army_location:
		_fail("Legacy construction project did not follow its province ID migration")
		return
	if str(migrated_state.get("player_id", "")) != "DE":
		_fail("Legacy ISO3 country ID was not normalized to the profile ISO2 ID")
		return
	if migrated_state.get("legacy", {}).has("construction_queue") or migrated_state.get("legacy", {}).has("city_buildings"):
		_fail("Duplicate legacy construction state remains after migration")
		return

	var old_world_v1_save := {
		"version": 6,
		"campaign_state": {
			"world_map_version": 1,
			"player_id": "DE",
			"player_name": "Germany",
			"provinces": [
				{"id":"DEU-01-001","name":"Old Berlin cell","owner":"DE","province_of":"DE","original_owner":"DE","center":[13.4,52.5],"population":12.0,"income":4.0,"gold":4.0,"buildings":[{"id":"factory"}]},
				{"id":"DEU-01-002","name":"Old Munich cell","owner":"DE","province_of":"DE","original_owner":"DE","center":[11.5,48.8],"population":8.0,"income":2.0,"gold":2.0,"buildings":[]}
			],
			"armies": [{"id": 3, "owner": "DE", "location": "DEU-01-001", "destination": "DEU-01-002"}],
			"construction_queue": [{"province_id":"DEU-01-002","building_id":"factory"}]
		}
	}
	var migrated_world_v1: Dictionary = MIGRATOR.migrate(old_world_v1_save)
	var migrated_world_state: Dictionary = migrated_world_v1.get("campaign_state", {})
	if int(migrated_world_state.get("world_map_version", 0)) != 2:
		_fail("Existing version-1 province saves were not migrated to admin-1 map version 2")
		return
	var migrated_world_armies: Array = migrated_world_state.get("armies", [])
	if migrated_world_armies.is_empty() or not str(migrated_world_armies[0].get("location", "")).begins_with("DEU-ADM1-"):
		_fail("Existing army locations were not remapped to Natural Earth admin-1 province IDs")
		return
	if str(migrated_world_armies[0].get("destination", "")) == "DEU-01-002":
		_fail("Existing army destination retained an obsolete province ID")
		return
	if migrated_world_state.get("construction_queue", []).is_empty() or str(migrated_world_state["construction_queue"][0].get("province_id", "")) == "DEU-01-002":
		_fail("Existing construction projects retained obsolete province IDs")
		return

	var legacy_only_save := {
		"version": 2,
		"current_turn": 7,
		"current_year": 1940,
		"current_month": 6,
		"country_profile": profile,
		"country_state": {"id":"DEU","name":"Germany","population":83000000,"treasury":90.0}
	}
	var migrated_legacy_only: Dictionary = MIGRATOR.migrate(legacy_only_save)
	if bool(migrated_legacy_only.get("campaign_initialized", true)):
		_fail("Pre-4X save was incorrectly marked as an initialized 4X campaign")
		return
	if int(migrated_legacy_only.get("campaign_state", {}).get("turn", 0)) != 54:
		_fail("Pre-4X daily clock was not converted to monthly turns")
		return
	var initial_relation_count: int = game_state.relations.size()
	game_state.relations.append({"id":"TEST_SHARED_RELATION","status":"peace","trust":50})
	if game_state.campaign_state.get("relations", []).size() != initial_relation_count + 1:
		_fail("Legacy diplomacy API is not backed by canonical relations")
		return
	game_state.relations.pop_back()

	print("TEST: advance 12 monthly turns")
	var initial_turn := int(game_state.campaign_state.get("turn", 0))
	for _index in range(12):
		game_state.advance_turn()
	if int(game_state.campaign_state.get("turn", 0)) != initial_turn + 12:
		print("DEBUG 12-TURN STOP: initial=%d actual=%d outcome=%s victory=%s defeat=%s gold=%.2f bankruptcy=%d owned=%d target=%d prestige=%d" % [initial_turn, int(game_state.campaign_state.get("turn", 0)), str(game_state.campaign_state.get("outcome", "")), str(game_state.campaign_state.get("victory_reason", "")), str(game_state.campaign_state.get("defeat_reason", "")), float(game_state.campaign_state.get("resources", {}).get("gold", 0.0)), int(game_state.campaign_state.get("bankruptcy_months", 0)), int(game_state.campaign_state.get("owned_provinces", 0)), int(game_state.campaign_state.get("victory_province_control", 0)), int(game_state.campaign_state.get("prestige", 0))])
		var capital_id_debug := str(game_state.campaign_state.get("player_capital_id", ""))
		var capital_owner_debug := ""
		for province_debug in game_state.campaign_state.get("provinces", []):
			if typeof(province_debug) == TYPE_DICTIONARY and str(province_debug.get("id", "")) == capital_id_debug:
				capital_owner_debug = str(province_debug.get("owner", "")) + "/" + str(province_debug.get("occupied_by", ""))
		print("DEBUG CAPITAL %s owner=%s player=%s wars=%d" % [capital_id_debug, capital_owner_debug, str(game_state.campaign_state.get("player_id", "")), int(game_state.campaign_state.get("ai_metrics", {}).get("wars_started", 0))])
		for relation_debug in game_state.campaign_state.get("relations", []):
			if typeof(relation_debug) == TYPE_DICTIONARY and str(relation_debug.get("status", "peace")) == "war":
				print("DEBUG WAR RELATION %s %s" % [str(relation_debug.get("id", "")), str(relation_debug.get("war_started_turn", 0))])
		print("DEBUG NEWS %s" % str(game_state.campaign_state.get("world_news", []).slice(0, 5)))
		_fail("12 strategic turns did not advance")
		return
	if int(game_state.current_day) != 1:
		_fail("Strategic clock must not simulate individual days")
		return
	if game_state.current_turn != int(game_state.campaign_state.get("turn", 0)):
		_fail("Legacy clock property is not an alias of the canonical turn")
		return

	print("TEST: save and reload canonical payload")
	if not game_state.save_game():
		_fail("Save failed")
		return
	var save_file := FileAccess.open("user://global_strategy_save.json", FileAccess.READ)
	if save_file == null:
		_fail("Save file was not created")
		return
	var saved_payload = JSON.parse_string(save_file.get_as_text())
	if typeof(saved_payload) != TYPE_DICTIONARY or int(saved_payload.get("version", 0)) != MIGRATOR.CURRENT_VERSION:
		_fail("Save payload does not match the current migration version")
		return
	if saved_payload.has("country_state") or saved_payload.has("armies") or saved_payload.has("relations"):
		_fail("Save payload still contains parallel top-level legacy state")
		return
	var saved_turn := int(game_state.campaign_state.get("turn", 0))
	game_state.campaign_state["turn"] = saved_turn + 1
	if not game_state.load_game():
		_fail("Load failed")
		return
	if int(game_state.campaign_state.get("turn", 0)) != saved_turn:
		_fail("Save/load did not restore the turn")
		return
	if game_state.campaign_state != historical.state:
		_fail("GameState and Historical4X do not share the canonical state")
		return
	if game_state.auto_turn_enabled:
		_fail("Loaded campaign must resume paused")
		return
	var restored_gold := float(game_state.campaign_state.get("resources", {}).get("gold", 0.0))
	if not is_equal_approx(game_state.country_state.treasury, restored_gold):
		_fail("CountryState view was not rebound after loading")
		return
	if game_state.relations.size() != game_state.campaign_state.get("relations", []).size():
		_fail("Legacy diplomacy UI is not using the canonical relation array")
		return

	print("TEST: deterministic 100-turn world AI simulation")
	var ai_state: Dictionary = game_state.campaign_state.duplicate(true)
	ai_state["ai_seed"] = 73421
	AI4X.initialize_world(ai_state)
	var initial_owners: Dictionary = {}
	for province_value in ai_state.get("provinces", []):
		if typeof(province_value) == TYPE_DICTIONARY:
			initial_owners[str(province_value.get("owner", ""))] = true
	var initial_country_count := initial_owners.size()
	var minimum_ai_relations := 8 if str(ai_state.get("scenario_id", "")) == "world_1936" else 50
	if ai_state.get("relations", []).size() < minimum_ai_relations:
		_fail("World AI was not initialized for the selected scenario country roster")
		return
	if AI4X._seeded_roll("DE", 12, "war", 73421) != AI4X._seeded_roll("DE", 12, "war", 73421):
		_fail("AI seeded decisions are not deterministic")
		return
	var deterministic_a: Dictionary = ai_state.duplicate(true)
	var deterministic_b: Dictionary = ai_state.duplicate(true)
	for _deterministic_turn in range(3):
		TurnManager4X.advance(deterministic_a, historical.data)
		TurnManager4X.advance(deterministic_b, historical.data)
	if deterministic_a.get("ai_diplomacy", []) != deterministic_b.get("ai_diplomacy", []) or deterministic_a.get("ai_metrics", {}) != deterministic_b.get("ai_metrics", {}):
		_fail("Identical AI seeds produced different diplomatic decisions")
		return
	if deterministic_a.get("armies", []) != deterministic_b.get("armies", []) or deterministic_a.get("provinces", []) != deterministic_b.get("provinces", []):
		_fail("Identical AI seeds produced different military or territorial results")
		return
	var countries_after_20: Dictionary = {}
	var simulation_start_turn := int(ai_state.get("turn", 0))
	for ai_turn in range(100):
		TurnManager4X.advance(ai_state, historical.data)
		if ai_turn == 59:
			if int(ai_state.get("turn", 0)) != simulation_start_turn + 60:
				_fail("Full-world 60-turn simulation did not advance exactly 60 turns")
				return
			var simulated_province_ids: Dictionary = {}
			for simulated_province_value in ai_state.get("provinces", []):
				if typeof(simulated_province_value) == TYPE_DICTIONARY:
					simulated_province_ids[str(simulated_province_value.get("id", ""))] = true
			var simulated_army_ids: Dictionary = {}
			for simulated_army_value in ai_state.get("armies", []):
				if typeof(simulated_army_value) != TYPE_DICTIONARY:
					_fail("60-turn simulation produced a non-dictionary army")
					return
				var simulated_army: Dictionary = simulated_army_value
				var simulated_army_id := int(simulated_army.get("id", -1))
				var simulated_location := str(simulated_army.get("location", ""))
				var simulated_destination := str(simulated_army.get("destination", ""))
				if simulated_army_id < 0 or simulated_army_ids.has(simulated_army_id):
					_fail("60-turn simulation produced a missing or duplicate army ID")
					return
				simulated_army_ids[simulated_army_id] = true
				if not simulated_province_ids.has(simulated_location) or (not simulated_destination.is_empty() and not simulated_province_ids.has(simulated_destination)):
					_fail("60-turn simulation produced an army with an invalid province route")
					return
				if float(simulated_army.get("strength", -1.0)) < 0.0 or float(simulated_army.get("morale", -1.0)) < 0.0 or float(simulated_army.get("morale", 101.0)) > 100.0:
					_fail("60-turn simulation produced invalid army strength or morale")
					return
			var simulated_resources: Dictionary = ai_state.get("resources", {})
			for resource_key in ["gold", "food", "materials"]:
				var resource_amount := float(simulated_resources.get(resource_key, 0.0))
				if is_nan(resource_amount) or is_inf(resource_amount):
					_fail("60-turn simulation produced a non-finite " + resource_key + " balance")
					return
			var simulated_inflation := float(ai_state.get("inflation", 0.0))
			if is_nan(simulated_inflation) or is_inf(simulated_inflation) or simulated_inflation < 0.0 or simulated_inflation > 50.0:
				_fail("60-turn simulation produced invalid inflation")
				return
			if float(ai_state.get("debt", 0.0)) < 0.0:
				_fail("60-turn simulation produced negative public debt")
				return
			print("HEADLESS 60-TURN SIMULATION: PASS")
		if ai_turn == 19:
			for province_value in ai_state.get("provinces", []):
				if typeof(province_value) == TYPE_DICTIONARY:
					countries_after_20[str(province_value.get("owner", ""))] = true
					if str(province_value.get("occupied_by", "")) != "":
						countries_after_20[str(province_value.get("owner", ""))] = true
	if int(ai_state.get("turn", 0)) != simulation_start_turn + 100:
		_fail("Full-world 100-turn simulation did not advance exactly 100 turns")
		return
	var final_simulated_resources: Dictionary = ai_state.get("resources", {})
	for resource_key in ["gold", "food", "materials", "oil", "coal"]:
		var resource_amount := float(final_simulated_resources.get(resource_key, 0.0))
		if is_nan(resource_amount) or is_inf(resource_amount):
			_fail("100-turn simulation produced a non-finite " + resource_key + " balance")
			return
	var final_inflation := float(ai_state.get("inflation", 0.0))
	var final_debt := float(ai_state.get("debt", 0.0))
	if is_nan(final_inflation) or is_inf(final_inflation) or final_inflation < 0.0 or final_inflation > 50.0 or is_nan(final_debt) or is_inf(final_debt) or final_debt < 0.0:
		_fail("100-turn simulation produced invalid inflation or debt")
		return
	for final_army_value in ai_state.get("armies", []):
		if typeof(final_army_value) != TYPE_DICTIONARY:
			_fail("100-turn simulation produced an invalid army record")
			return
		var final_army: Dictionary = final_army_value
		var final_morale := float(final_army.get("morale", -1.0))
		var final_strength := float(final_army.get("strength", -1.0))
		if is_nan(final_morale) or is_inf(final_morale) or final_morale < 0.0 or final_morale > 100.0 or is_nan(final_strength) or is_inf(final_strength) or final_strength < 0.0:
			_fail("100-turn simulation produced invalid army morale or strength")
			return
	var ai_metrics: Dictionary = ai_state.get("ai_metrics", {})
	var final_owners: Dictionary = {}
	var largest_country_provinces := 0
	var final_province_count := 0
	var owner_totals: Dictionary = {}
	for province_value in ai_state.get("provinces", []):
		if typeof(province_value) != TYPE_DICTIONARY:
			continue
		var province_owner := str(province_value.get("owner", ""))
		if province_owner.is_empty():
			continue
		final_owners[province_owner] = true
		owner_totals[province_owner] = int(owner_totals.get(province_owner, 0)) + 1
		final_province_count += 1
	for owner_value in owner_totals.keys():
		largest_country_provinces = maxi(largest_country_provinces, int(owner_totals[owner_value]))
	if int(ai_state.get("turn", 0)) < int(game_state.campaign_state.get("turn", 0)) + 100:
		_fail("AI simulation did not advance all 100 turns")
		return
	if str(ai_state.get("scenario_id", "")) != "world_1936" and int(ai_metrics.get("wars_started", 0)) < 1:
		_fail("World AI did not start any wars during the 100-turn simulation") 
		return
	if countries_after_20.size() < maxi(5, int(float(initial_country_count) * 0.6)):
		_fail("The world collapsed too quickly: too few countries remained after 20 turns")
		return
	if final_province_count > 0 and float(largest_country_provinces) / float(final_province_count) > 0.55:
		_fail("The world collapsed into a single dominant country during the 100-turn simulation")
		return
	print("AI 100-TURN SUMMARY: wars=%d captures=%d alliances=%d countries=%d->%d" % [int(ai_metrics.get("wars_started", 0)), int(ai_metrics.get("provinces_captured", 0)), int(ai_metrics.get("alliances_formed", 0)), initial_country_count, final_owners.size()])
	if int(ai_metrics.get("turns_simulated", 0)) < 100:
		_fail("AI did not make a strategic decision every turn")
		return
	print("TEST: 60-turn simulations for 1914 and 2025 scenario rosters")
	for scenario_case in [
		{"id":"world_1914","profile":{"id":"DEU","iso3":"DEU","name":"German Empire","map_name":"Germany","capital":"Berlin","population":0,"area_km2":0}},
		{"id":"world_2025","profile":{"id":"DE","iso3":"DEU","name":"Germany","map_name":"Germany","capital":"Berlin","population":83000000,"area_km2":357000}}
	]:
		GameState.pending_scenario_id = str(scenario_case["id"])
		historical._load_data()
		var scenario_data: Dictionary = historical.data.get("scenario", {})
		for required_array in ["nations", "relations", "armies", "goals", "start_events"]:
			if typeof(scenario_data.get(required_array, null)) != TYPE_ARRAY:
				_fail("Scenario JSON normalization failed for %s: %s is not an array" % [str(scenario_case["id"]), required_array])
				return
		if typeof(scenario_data.get("leaders", null)) != TYPE_DICTIONARY or typeof(scenario_data.get("victory", null)) != TYPE_DICTIONARY:
			_fail("Scenario JSON normalization failed for leaders/victory in " + str(scenario_case["id"]))
			return
		game_state.start_new_game(scenario_case["profile"], WorldMapData.country_profiles)
		var active_goal: Dictionary = game_state.campaign_state.get("country_goal", {})
		if active_goal.is_empty() or str(active_goal.get("country_id", "")) != str(game_state.campaign_state.get("player_id", "")):
			_fail("Country-specific objective was not selected for " + str(scenario_case["id"]))
			return
		var scenario_sim: Dictionary = game_state.campaign_state.duplicate(true)
		AI4X.initialize_world(scenario_sim)
		var scenario_initial_owners: Dictionary = {}
		for province_value in scenario_sim.get("provinces", []):
			if typeof(province_value) == TYPE_DICTIONARY:
				var owner := str(province_value.get("owner", ""))
				if not owner.is_empty():
					scenario_initial_owners[owner] = true
		var scenario_countries_at_20: Dictionary = {}
		for scenario_turn in range(60):
			TurnManager4X.advance(scenario_sim, historical.data)
			if scenario_turn == 19:
				for province_value in scenario_sim.get("provinces", []):
					if typeof(province_value) == TYPE_DICTIONARY:
						var owner := str(province_value.get("owner", ""))
						if not owner.is_empty():
							scenario_countries_at_20[owner] = true
			if typeof(scenario_sim.get("provinces", null)) != TYPE_ARRAY or typeof(scenario_sim.get("relations", null)) != TYPE_ARRAY or typeof(scenario_sim.get("armies", null)) != TYPE_ARRAY:
				_fail("World simulation corrupted campaign collections in " + str(scenario_case["id"]))
				return
		var scenario_final_owners: Dictionary = {}
		var scenario_owner_counts: Dictionary = {}
		var scenario_total_provinces := 0
		var scenario_largest_country := 0
		for province_value in scenario_sim.get("provinces", []):
			if typeof(province_value) != TYPE_DICTIONARY:
				continue
			var owner := str(province_value.get("owner", ""))
			if owner.is_empty():
				continue
			scenario_final_owners[owner] = true
			scenario_owner_counts[owner] = int(scenario_owner_counts.get(owner, 0)) + 1
			scenario_total_provinces += 1
		for owner_value in scenario_owner_counts.keys():
			scenario_largest_country = maxi(scenario_largest_country, int(scenario_owner_counts[owner_value]))
		if int(scenario_sim.get("turn", 0)) < 61 or int(scenario_sim.get("ai_metrics", {}).get("turns_simulated", 0)) < 60:
			_fail("60 turns did not complete for " + str(scenario_case["id"]))
			return
		if scenario_countries_at_20.size() < mini(5, scenario_initial_owners.size()):
			_fail("The world collapsed before turn 20 in " + str(scenario_case["id"]))
			return
		if scenario_total_provinces > 0 and float(scenario_largest_country) / float(scenario_total_provinces) > 0.70:
			_fail("One country absorbed too much of the world in " + str(scenario_case["id"]))
			return
		print("SCENARIO 60-TURN SUMMARY: %s countries=%d->%d wars=%d" % [str(scenario_case["id"]), scenario_initial_owners.size(), scenario_final_owners.size(), int(scenario_sim.get("ai_metrics", {}).get("wars_started", 0))])
	GameState.pending_scenario_id = "world_1936"
	historical._load_data()
	print("HEADLESS CAMPAIGN TESTS: PASS")
	get_tree().quit(0)
