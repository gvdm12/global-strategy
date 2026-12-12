extends Node

const MIGRATOR = preload("res://Scripts/save_migrator.gd")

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
	var sample_province: Dictionary = WorldMapData.provinces[0]
	if str(sample_province.get("id", "")).is_empty() or sample_province.get("points", PackedVector2Array()).size() < 3:
		_fail("Local province geometry is incomplete")
		return
	var sample_center: Vector2 = sample_province.get("center_point", Vector2.ZERO)
	if str(WorldMapData.get_province_at(sample_center).get("id", "")) != str(sample_province.get("id", "")):
		_fail("Province spatial grid did not resolve a known province center")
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
	game_state.start_new_game(profile, [])
	if not historical.initialized:
		_fail("Scenario campaign did not initialize")
		return
	if game_state.campaign_state.is_empty():
		_fail("Canonical campaign state is empty")
		return
	if game_state.campaign_state.get("provinces", []).size() < 1500:
		_fail("Full local world provinces did not enter the campaign state")
		return
	if not game_state.campaign_state.has("legacy"):
		_fail("Legacy UI state was not namespaced under canonical campaign")
		return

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
	print("MIGRATED LEGACY ARMY LOCATION: ", debug_army_location, " / player=", str(migrated_state.get("player_id", "")), " / world=", int(migrated_state.get("world_map_version", 0)))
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
	print("TURN DEBUG BEFORE: turn=", int(game_state.campaign_state.get("turn", 0)), " owned=", int(game_state.campaign_state.get("owned_provinces", 0)), " prestige=", int(game_state.campaign_state.get("prestige", 0)), " gold=", float(game_state.campaign_state.get("resources", {}).get("gold", 0.0)), " outcome=", str(game_state.campaign_state.get("outcome", "")))
	var initial_turn := int(game_state.campaign_state.get("turn", 0))
	for _index in range(12):
		game_state.advance_turn()
	print("TURN DEBUG AFTER: turn=", int(game_state.campaign_state.get("turn", 0)), " owned=", int(game_state.campaign_state.get("owned_provinces", 0)), " prestige=", int(game_state.campaign_state.get("prestige", 0)), " gold=", float(game_state.campaign_state.get("resources", {}).get("gold", 0.0)), " outcome=", str(game_state.campaign_state.get("outcome", "")), " bankruptcy=", int(game_state.campaign_state.get("bankruptcy_months", 0)))
	if int(game_state.campaign_state.get("turn", 0)) != initial_turn + 12:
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
	if typeof(saved_payload) != TYPE_DICTIONARY or int(saved_payload.get("version", 0)) != 5:
		_fail("Save payload is not version 5")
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

	print("HEADLESS CAMPAIGN TESTS: PASS")
	get_tree().quit(0)
