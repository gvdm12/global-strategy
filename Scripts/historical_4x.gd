extends Node

signal campaign_changed
signal event_available(event_data: Dictionary)

const SCENARIO_PATH := "res://Data/4x/scenario_1936.json"
const TECH_PATH := "res://Data/4x/technologies.json"
const LAW_PATH := "res://Data/4x/laws.json"
const EVENT_PATH := "res://Data/4x/events.json"
const CONDITIONAL_EVENT_PATH := "res://Data/4x/conditional_events.json"
const UNIT_PATH := "res://Data/4x/units.json"

const TURN_SCRIPT = preload("res://Scripts/4x/turn_manager_4x.gd")
const RESEARCH_SCRIPT = preload("res://Scripts/4x/research_4x.gd")
const POLITICS_SCRIPT = preload("res://Scripts/4x/politics_4x.gd")
const DIPLOMACY_SCRIPT = preload("res://Scripts/4x/diplomacy_4x.gd")
const MILITARY_SCRIPT = preload("res://Scripts/4x/military_4x.gd")
const EVENT_SCRIPT = preload("res://Scripts/4x/event_system_4x.gd")
const ECONOMY_SCRIPT = preload("res://Scripts/4x/economy_4x.gd")
const STAGE3_SCRIPT = preload("res://Scripts/4x/stage3_systems_4x.gd")
const AI_SCRIPT = preload("res://Scripts/4x/ai_4x.gd")

var data: Dictionary = {}
var state: Dictionary:
	get:
		return GameState.campaign_state
	set(value):
		GameState.campaign_state = value
var initialized: bool:
	get:
		return bool(GameState.campaign_state.get("campaign_initialized", false))
	set(value):
		GameState.campaign_state["campaign_initialized"] = value

func _ready() -> void:
	_load_data()

func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("Historical4X: missing data file " + path)
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}

func _scenario_path() -> String:
	match GameState.pending_scenario_id:
		"world_1914":
			return "res://Data/4x/scenario_1914.json"
		"world_2025":
			return "res://Data/4x/scenario_2025.json"
		_:
			return SCENARIO_PATH

func _normalize_scenario(source: Dictionary) -> Dictionary:
	var scenario := source.duplicate(true)
	var start_date := str(scenario.get("start_date", ""))
	var date_parts := start_date.split("-")
	if not scenario.has("start_year"):
		scenario["start_year"] = int(date_parts[0]) if not date_parts.is_empty() and date_parts[0].is_valid_int() else 1936
	if not scenario.has("starting_month"):
		scenario["starting_month"] = int(date_parts[1]) if date_parts.size() > 1 and date_parts[1].is_valid_int() else 1
	if not scenario.has("starting_day"):
		scenario["starting_day"] = int(date_parts[2]) if date_parts.size() > 2 and date_parts[2].is_valid_int() else 1
	scenario["schema_version"] = maxi(1, int(scenario.get("schema_version", 1)))
	for field in ["nations", "relations", "armies", "goals", "start_events"]:
		if not scenario.has(field) or typeof(scenario.get(field)) != TYPE_ARRAY:
			scenario[field] = []
	if not scenario.has("leaders") or typeof(scenario.get("leaders")) != TYPE_DICTIONARY:
		scenario["leaders"] = {}
	if not scenario.has("victory") or typeof(scenario.get("victory")) != TYPE_DICTIONARY:
		scenario["victory"] = {}
	if not scenario.has("province_owners") or typeof(scenario.get("province_owners")) != TYPE_STRING:
		scenario["province_owners"] = ""
	var victory: Dictionary = scenario["victory"]
	var goals: Array = scenario["goals"]
	var country_goals_value = victory.get("country_goals", [])
	var country_goals: Array = country_goals_value if typeof(country_goals_value) == TYPE_ARRAY else []
	if country_goals.is_empty() and not goals.is_empty():
		country_goals = goals.duplicate(true)
	if country_goals.is_empty():
		for nation_value in scenario["nations"]:
			if typeof(nation_value) != TYPE_DICTIONARY:
				continue
			var nation: Dictionary = nation_value
			var nation_id := str(nation.get("province_owner_id", nation.get("id", "")))
			if nation_id.is_empty():
				continue
			var personality := str(nation.get("personality", "cautious"))
			var province_count := maxi(1, int(nation.get("province_count", 15)))
			var goal := {"country_id":nation_id,"description":"","min_prestige":80}
			match personality:
				"aggressor":
					goal["min_additional_provinces"] = maxi(3, roundi(float(province_count) * 0.1))
					goal["min_prestige"] = 100
					goal["description"] = "Укрепить державу: расширить территорию и достичь престижа 100."
				"trader":
					goal["min_treasury"] = 150.0
					goal["min_prestige"] = 120
					goal["description"] = "Торговое лидерство: накопить 150 золота и достичь престижа 120."
				_:
					goal["survival_turns"] = 120
					goal["description"] = "Сохранить независимость государства в течение 120 ходов."
			country_goals.append(goal)
	victory["country_goals"] = country_goals
	scenario["victory"] = victory
	return scenario

func _load_data() -> void:
	var events: Array = _load_json(EVENT_PATH).get("events", [])
	var conditional_events: Array = _load_json(CONDITIONAL_EVENT_PATH).get("events", [])
	events.append_array(conditional_events)
	data = {
		"scenario": _normalize_scenario(_load_json(_scenario_path())),
		"province_ownership": _load_scenario_ownership(),
		"technologies": _load_json(TECH_PATH).get("technologies", []),
		"laws": _load_json(LAW_PATH).get("laws", []),
		"events": events,
		"units": _load_json(UNIT_PATH).get("units", [])
	}

func _load_scenario_ownership() -> Dictionary:
	var scenario := _load_json(_scenario_path())
	var relative_path := str(scenario.get("province_owners", ""))
	if relative_path.is_empty() or relative_path == "unknown" or relative_path.begins_with("source:"):
		return {}
	var path := relative_path if relative_path.begins_with("res://") else "res://" + relative_path
	if not FileAccess.file_exists(path):
		var scenario_id := str(scenario.get("id", ""))
		if scenario_id == "world_2025":
			WorldMapData.ensure_loaded()
			var fallback_owners: Dictionary = {}
			for province_value in WorldMapData.provinces:
				if typeof(province_value) != TYPE_DICTIONARY:
					continue
				var province: Dictionary = province_value
				var owner_id := str(province.get("owner", province.get("country", "")))
				if not owner_id.is_empty():
					fallback_owners[str(province.get("id", ""))] = owner_id
			return {"scenario_id":scenario_id,"source_status":"current_map_fallback","owners":fallback_owners}
		push_warning("Historical4X: scenario ownership overlay is missing: " + path)
		return {}
	return _load_json(path)

func start_campaign(player_id: String, selected_profile: Dictionary = {}) -> void:
	var legacy_state: Dictionary = GameState.campaign_state.get("legacy", {}).duplicate(true)
	var previous_relations: Array = GameState.campaign_state.get("relations", []).duplicate(true)
	var country_seed: Dictionary = GameState.country_state.to_dictionary() if GameState.country_state != null else {}
	if data.is_empty():
		_load_data()
	else:
		data["scenario"] = _normalize_scenario(_load_json(_scenario_path()))
		data["province_ownership"] = _load_scenario_ownership()
	WorldMapData.ensure_loaded()
	var player_iso3 := str(selected_profile.get("iso3", ""))
	if player_iso3.is_empty():
		for profile_value in WorldMapData.country_profiles:
			if str(profile_value.get("id", "")) == player_id:
				player_iso3 = str(profile_value.get("iso3", ""))
				break
	var scenario: Dictionary = data.get("scenario", {})
	var scenario_id := str(scenario.get("id", ""))
	var nations: Array = scenario.get("nations", [])
	var scenario_leaders_value = scenario.get("leaders", {})
	var scenario_leaders: Dictionary = scenario_leaders_value if typeof(scenario_leaders_value) == TYPE_DICTIONARY else {}
	var player: Dictionary = {}
	var relations: Array = []
	for nation_value in nations:
		if typeof(nation_value) != TYPE_DICTIONARY:
			continue
		var nation: Dictionary = nation_value
		var nation_iso3 := str(nation.get("id", ""))
		var nation_profile: Dictionary = {}
		for profile_value in WorldMapData.country_profiles:
			if str(profile_value.get("iso3", "")) == nation_iso3 or (nation_iso3 == "SOV" and str(profile_value.get("iso3", "")) == "RUS"):
				nation_profile = profile_value
				break
		if nation_iso3 == player_iso3 or (nation_iso3 == "SOV" and player_iso3 == "RUS") or nation_iso3 == player_id:
			player = nation
		else:
			var is_1914 := str(scenario.get("id", "")) == "world_1914"
			var is_1936 := str(scenario.get("id", "")) == "world_1936"
			var relation_id := nation_iso3 if is_1914 else str(nation.get("province_owner_id", nation_profile.get("id", nation_iso3)))
			var historical_leader_value = scenario_leaders.get(nation_iso3, {})
			var historical_leader: Dictionary = historical_leader_value if typeof(historical_leader_value) == TYPE_DICTIONARY else {}
			relations.append({
				"id": relation_id,
				"name": ScenarioNames.country_name(nation_iso3, str(nation.get("name", "unknown")), str(scenario.get("id", ""))) if is_1914 or is_1936 else str(nation_profile.get("name", nation.get("name", "unknown"))),
				"map_name": str(nation.get("name", "unknown")) if is_1914 or is_1936 else str(nation_profile.get("map_name", nation_profile.get("name", "unknown"))),
				"leader_name": str(historical_leader.get("head_of_state", nation.get("leader", "unknown"))) if is_1914 else (str(historical_leader.get("head_of_state", "unknown")) if is_1936 else str(nation_profile.get("leader_name", "unknown"))),
				"head_of_state": str(historical_leader.get("head_of_state", nation.get("leader", ""))) if is_1914 else (str(historical_leader.get("head_of_state", "unknown")) if is_1936 else ""),
				"head_of_state_title": str(historical_leader.get("title", "Глава государства")) if is_1914 else (str(historical_leader.get("head_of_state_title", "unknown")) if is_1936 else ""),
				"head_of_government": str(historical_leader.get("head_of_government", "unknown")) if is_1936 else "",
				"head_of_government_title": str(historical_leader.get("head_of_government_title", "unknown")) if is_1936 else "",
				"status": "peace",
				"trust": 50,
				"personality": str(nation.get("personality", "cautious")),
				"power": float(nation.get("power", 50)),
				"benefit": 20.0,
				"trade": false,
				"ai_treasury": 45.0 + float(nation.get("power", 40)) * 0.65,
				"ai_food": 35.0,
				"ai_industry": float(nation.get("power", 40)),
				"ai_science": 3.0,
				"ai_research_progress": 0.0,
				"ai_completed_technologies": [],
				"ai_strategy": "balanced",
				"ai_last_action": "Ожидание первого месячного решения",
				"ai_mobilization": 0,
				"ai_tax_rate": 15.0,
				"ai_active_laws": [],
				"ai_unrest": 35.0,
				"ai_happiness": 65.0,
				"ai_government_form": "parliamentary",
				"ai_government_cooldown": 0,
				"ai_factions": {"people":35.0,"merchants":30.0,"nobility":35.0},
				"ai_ideology_support": {"communism":7.0,"socialism":12.0,"social_democracy":20.0,"liberalism":18.0,"conservatism":17.0,"nationalism":10.0,"fascism":4.0,"agrarianism":8.0,"monarchism":4.0},
				"ai_government_ideology": "social_democracy",
				"ai_ruling_faction": "people",
				"ai_political_leader": "Народная коалиция",
				"ai_months_to_election": 48,
				"ai_political_crisis": false,
				"ai_military_influence": 28.0,
				"ai_party_support": {"social_democrats":30.0,"liberals":22.0,"conservatives":22.0,"nationalists":16.0,"agrarians":10.0},
				"ai_parliament": {},
				"ai_ruling_party": "social_democrats",
				"ai_cabinet": {}
			})
	if player.is_empty():
		player = {
			"id": player_id,
			"name": str(selected_profile.get("name", selected_profile.get("map_name", player_id))),
			"capital": str(selected_profile.get("capital", "Столица")),
			"personality": "cautious",
			"power": 38,
			"prestige": 30
		}
	state = {
		"version": 2,
		"world_map_version": 2,
		"scenario_id": str(scenario.get("id", "world_1936")),
		"historical_accuracy": str(scenario.get("historical_accuracy", "unknown")),
		"scenario_data_status": str(scenario.get("data_status", "unknown")),
		"scenario_leaders": scenario.get("leaders", "unknown"),
		"scenario_start_events": scenario.get("start_events", "unknown"),
		"difficulty": GameState.pending_difficulty,
		"historicity": GameState.pending_historicity,
		"player_id": player_id,
		"player_name": str(player.get("name", "unknown")) if not player.is_empty() else ("unknown" if str(scenario.get("id", "")) == "world_1936" else str(selected_profile.get("name", player_id))),
		"capital": str(player.get("capital", "unknown" if str(scenario.get("id", "")) == "world_1936" else "Столица")),
		"turn": 1,
		"year": int(scenario.get("start_year", 1936)),
		"month": int(scenario.get("starting_month", 1)),
		"era": "industrial",
		"resources": {"gold": 120.0, "food": 85.0, "materials": 65.0, "oil": 8.0, "coal": 4.0},
		"tax_rate": 15.0,
		"army_budget": 6.0,
		"inflation": 0.0,
		"manpower": 12.0,
		"manpower_capacity": 24.0,
		"war_exhaustion": {},
		"education_budget": 8.0,
		"healthcare_budget": 7.0,
		"infrastructure_budget": 6.0,
		"defense_budget": 8.0,
		"social_budget": 4.0,
		"construction_queue": [],
		"next_project_id": 1,
		"happiness": 55,
		"government_trust": 50,
		"population": 5.0,
		"science": 4.0,
		"stability": 1,
		"prestige": int(player.get("prestige", 30)),
		"army_count": 2,
		"building_upkeep": 0.0,
		"provinces": WorldMapData.get_campaign_provinces(),
		"relations": relations,
		"world_news": scenario.get("start_events", []) if typeof(scenario.get("start_events", [])) == TYPE_ARRAY else [],
		"armies": [],
		"next_army_id": 1,
		"active_technology": "",
		"research_progress": 0.0,
		"technology_modifiers": {},
		"technology_branch_count": {},
		"completed_technologies": [],
		"active_laws": [],
		"factions": {"nobility": 35.0, "merchants": 30.0, "people": 35.0},
		"ideology_support": {"communism":7.0,"socialism":12.0,"social_democracy":20.0,"liberalism":18.0,"conservatism":17.0,"nationalism":10.0,"fascism":4.0,"agrarianism":8.0,"monarchism":4.0},
		"government_ideology": "social_democracy",
		"dominant_ideology": "social_democracy",
		"active_political_movement": "",
		"movement_pressure": 0.0,
		"ideology_change_cooldown": 0,
		"national_spirit": "national_unity",
		"government_form": "parliamentary",
		"government_change_cooldown": 0,
		"ruling_faction": "people",
		"political_leader": "Народная коалиция",
		"months_to_election": 48,
		"political_crisis": {},
		"political_legitimacy": 52.3,
		"military_influence": 30.0,
		"regime_change_count": 0,
		"parliament": {"party_support":{"social_democrats":30.0,"liberals":22.0,"conservatives":22.0,"nationalists":16.0,"agrarians":10.0},"seats":{"social_democrats":30,"liberals":22,"conservatives":22,"nationalists":16,"agrarians":10},"total_seats":100,"ruling_party":"social_democrats","coalition":["social_democrats","liberals"],"majority_seats":52,"opposition_seats":48},
		"cabinet": {},
		"cabinet_effects": {},
		"pending_political_event": {},
		"state_control": 45.0,
		"national_spirit_choices": [],
		"fired_events": [],
		"pending_event": {},
		"last_economy": {},
		"last_unlock": "",
		"bankruptcy_months": 0,
		"outcome": "",
		"autosave_interval_turns": 5,
		"military_power": float(player.get("power", 45)),
		"sieges": []
	}
	var owner_lookup: Dictionary = data.get("province_ownership", {}).get("owners", {})
	var apply_scenario_owners := scenario_id == "world_1914" or (scenario_id == "world_1936" and not owner_lookup.is_empty()) or (scenario_id == "world_2025" and not owner_lookup.is_empty())
	if apply_scenario_owners:
		var capital_lookup: Dictionary = data.get("province_ownership", {}).get("capital_province_ids", scenario.get("capital_province_ids", {})) if scenario_id == "world_1914" or scenario_id == "world_1936" else {}
		var owner_name_by_id: Dictionary = {}
		var owner_capital_by_id: Dictionary = {}
		for owner_nation_value in scenario.get("nations", []):
			if typeof(owner_nation_value) != TYPE_DICTIONARY:
				continue
			var owner_nation: Dictionary = owner_nation_value
			var owner_nation_id := str(owner_nation.get("id", ""))
			var owner_nation_name := ScenarioNames.country_name(owner_nation_id, str(owner_nation.get("name", "unknown")), scenario_id)
			var owner_nation_capital := str(owner_nation.get("capital", "unknown"))
			owner_name_by_id[owner_nation_id] = owner_nation_name
			owner_capital_by_id[owner_nation_id] = owner_nation_capital
			var province_owner_id := str(owner_nation.get("province_owner_id", ""))
			if not province_owner_id.is_empty():
				owner_name_by_id[province_owner_id] = owner_nation_name
				owner_capital_by_id[province_owner_id] = owner_nation_capital
		var scenario_provinces: Array = state.get("provinces", [])
		for province_index in range(scenario_provinces.size()):
			if typeof(scenario_provinces[province_index]) != TYPE_DICTIONARY:
				continue
			var scenario_province: Dictionary = scenario_provinces[province_index]
			var province_id := str(scenario_province.get("id", ""))
			var scenario_owner := str(owner_lookup.get(province_id, ""))
			scenario_province["owner"] = scenario_owner
			scenario_province["country"] = scenario_owner
			scenario_province["country_name"] = str(owner_name_by_id.get(scenario_owner, "unknown"))
			scenario_province["province_of"] = scenario_owner
			scenario_province["original_owner"] = scenario_owner
			scenario_province["owner_unknown"] = scenario_owner.is_empty()
			scenario_province["capital"] = (scenario_id == "world_1914" or scenario_id == "world_1936") and str(capital_lookup.get(scenario_owner, "")) == province_id and not scenario_owner.is_empty()
			scenario_province["capital_source"] = "scenario_data" if bool(scenario_province["capital"]) else "unknown"
			if bool(scenario_province["capital"]):
				scenario_province["capital_city"] = str(owner_capital_by_id.get(scenario_owner, "unknown"))
			scenario_provinces[province_index] = scenario_province
		state["provinces"] = scenario_provinces
	for province_value in state.get("provinces", []):
		if typeof(province_value) == TYPE_DICTIONARY:
			var province: Dictionary = province_value
			var province_id := str(province.get("id", ""))
			province["name"] = ScenarioNames.province_name(province_id, str(province.get("name", province_id)), scenario_id)
			province["province_of"] = str(province.get("owner", ""))
			province["original_owner"] = str(province.get("owner", ""))
	if typeof(scenario.get("start_events", [])) == TYPE_ARRAY:
		for start_event_value in scenario.get("start_events", []):
			if typeof(start_event_value) != TYPE_DICTIONARY:
				continue
			var start_event: Dictionary = start_event_value
			var event_date := str(start_event.get("date", ""))
			var event_title := str(start_event.get("title", "Историческое событие"))
			var event_description := str(start_event.get("description", ""))
			var event_entry := "%s — %s: %s" % [event_date, event_title, event_description]
			if not GameState.event_log.has(event_entry):
				GameState.event_log.append(event_entry)
		while GameState.event_log.size() > 250:
			GameState.event_log.pop_back()
	if scenario_id == "world_1936":
		var player_leader_value = scenario_leaders.get(player_iso3, {})
		var player_leader: Dictionary = player_leader_value if typeof(player_leader_value) == TYPE_DICTIONARY else {}
		legacy_state["president_name"] = str(player_leader.get("head_of_state", "unknown"))
		legacy_state["head_of_state_title"] = str(player_leader.get("head_of_state_title", "unknown"))
		legacy_state["head_of_government_name"] = str(player_leader.get("head_of_government", "unknown"))
		legacy_state["head_of_government_title"] = str(player_leader.get("head_of_government_title", "unknown"))
	state["player_capital_id"] = ""
	for province_value in state.get("provinces", []):
		if typeof(province_value) == TYPE_DICTIONARY:
			var province: Dictionary = province_value
			if str(province.get("owner", "")) == player_id and bool(province.get("capital", false)):
				state["player_capital_id"] = str(province.get("id", ""))
				break
	# Keep one diplomatic relation array: merge legacy UI fields into the
	# scenario/AI relations instead of maintaining a second relation model.
	var scenario_relations: Array = state.get("relations", [])
	for old_value in previous_relations:
		if typeof(old_value) != TYPE_DICTIONARY:
			continue
		var old_relation: Dictionary = old_value
		var found := false
		for index in range(scenario_relations.size()):
			if typeof(scenario_relations[index]) != TYPE_DICTIONARY:
				continue
			var relation: Dictionary = scenario_relations[index]
			if str(relation.get("id", "")) != str(old_relation.get("id", "")):
				continue
			for key in old_relation.keys():
				if scenario_id == "world_1936" and ["name", "map_name", "leader_name", "head_of_state", "head_of_state_title", "head_of_government", "head_of_government_title"].has(str(key)):
					continue
				relation[key] = old_relation[key]
			relation["trust"] = int(old_relation.get("relation", relation.get("trust", 50)))
			scenario_relations[index] = relation
			found = true
			break
		if not found:
			if scenario_id == "world_1936":
				var unknown_relation := old_relation.duplicate(true)
				for field in ["name", "map_name", "leader_name", "head_of_state", "head_of_state_title", "head_of_government", "head_of_government_title"]:
					unknown_relation[field] = "unknown"
				scenario_relations.append(unknown_relation)
			else:
				scenario_relations.append(old_relation.duplicate(true))
	state["relations"] = scenario_relations
	legacy_state.erase("legacy_relations")
	state["legacy"] = legacy_state
	state["campaign_initialized"] = true
	STAGE3_SCRIPT.initialize(state)
	AI_SCRIPT.initialize_world(state)
	state["auto_turn_enabled"] = false
	state["auto_turn_speed"] = int(GameState.user_settings.get("auto_turn_speed", 1))
	GameState.country_state.bind_state(state, country_seed)
	MILITARY_SCRIPT.initialize_armies(state)
	_sync_player_provinces()
	var victory_rules: Dictionary = scenario.get("victory", {})
	state["victory_initial_owned_provinces"] = int(state.get("owned_provinces", 0))
	state["victory_province_control"] = maxi(int(victory_rules.get("province_control", 15)), int(state.get("owned_provinces", 0)) * 2)
	state["country_goal"] = {}
	var country_goals_value = victory_rules.get("country_goals", [])
	if typeof(country_goals_value) == TYPE_ARRAY:
		for goal_value in country_goals_value:
			if typeof(goal_value) == TYPE_DICTIONARY and str(goal_value.get("country_id", "")) == player_id:
				state["country_goal"] = goal_value.duplicate(true)
				break
	if state["country_goal"].is_empty():
		state["country_goal"] = {
			"country_id":player_id,
			"survival_turns":120,
			"description":"Сохранить независимость государства в течение 120 ходов."
		}
	campaign_changed.emit()

func absorb_legacy_relations() -> void:
	var legacy: Dictionary = GameState.campaign_state.get("legacy", {})
	var previous_relations: Array = legacy.get("legacy_relations", [])
	if previous_relations.is_empty():
		return
	var scenario_relations: Array = GameState.campaign_state.get("relations", [])
	for old_value in previous_relations:
		if typeof(old_value) != TYPE_DICTIONARY:
			continue
		var old_relation: Dictionary = old_value
		var found := false
		for index in range(scenario_relations.size()):
			if typeof(scenario_relations[index]) != TYPE_DICTIONARY:
				continue
			var relation: Dictionary = scenario_relations[index]
			if str(relation.get("id", "")) != str(old_relation.get("id", "")):
				continue
			for key in old_relation.keys():
				relation[key] = old_relation[key]
			relation["trust"] = int(old_relation.get("relation", relation.get("trust", 50)))
			scenario_relations[index] = relation
			found = true
			break
		if not found:
			scenario_relations.append(old_relation.duplicate(true))
	GameState.campaign_state["relations"] = scenario_relations
	legacy.erase("legacy_relations")
	GameState.campaign_state["legacy"] = legacy

func _sync_player_provinces() -> void:
	var count := 0
	var total_population := 0.0
	var total_income := 0.0
	var country_totals: Dictionary = {}
	for province_value in state.get("provinces", []):
		if typeof(province_value) != TYPE_DICTIONARY:
			continue
		var province: Dictionary = province_value
		var owner_id := str(province.get("owner", ""))
		if owner_id.is_empty():
			continue
		var population := maxf(0.0, float(province.get("population", 0.0)))
		var income := maxf(0.0, float(province.get("income", province.get("gold", 0.0))))
		var totals: Dictionary = country_totals.get(owner_id, {"population": 0.0, "income": 0.0, "province_count": 0})
		totals["population"] = float(totals.get("population", 0.0)) + population
		totals["income"] = float(totals.get("income", 0.0)) + income
		totals["province_count"] = int(totals.get("province_count", 0)) + 1
		country_totals[owner_id] = totals
		if owner_id == str(state.get("player_id", "")):
			count += 1
			total_population += population
			total_income += income
	state["owned_provinces"] = count
	state["population"] = total_population
	state["income"] = total_income
	state["country_totals"] = country_totals
	var country_value = state.get("country", {})
	var country: Dictionary = country_value if typeof(country_value) == TYPE_DICTIONARY else {}
	country["population"] = total_population
	country["income"] = total_income
	state["country"] = country

func advance_month() -> void:
	if not initialized or not str(state.get("outcome", "")).is_empty():
		return
	TURN_SCRIPT.advance(state, data)
	var scenario: Dictionary = data.get("scenario", {})
	for era_value in scenario.get("eras", []):
		if int(state.get("year", 1936)) >= int(era_value.get("from", 1936)) and int(state.get("year", 1936)) <= int(era_value.get("to", 1945)):
			state["era"] = str(era_value.get("id", "industrial"))
	_sync_player_provinces()
	STAGE3_SCRIPT.process_month(state)
	_sync_player_provinces()
	_record_campaign_statistics()
	if float(state.get("resources", {}).get("gold", 0.0)) <= 0.0:
		state["bankruptcy_months"] = int(state.get("bankruptcy_months", 0)) + 1
	else:
		state["bankruptcy_months"] = 0
	_check_outcome()
	var pending: Dictionary = state.get("pending_event", {})
	if not pending.is_empty():
		event_available.emit(pending)
	campaign_changed.emit()

func _record_campaign_statistics() -> void:
	var stats_value = state.get("statistics", {})
	var stats: Dictionary = stats_value if typeof(stats_value) == TYPE_DICTIONARY else {}
	var player_id := str(state.get("player_id", ""))
	var provinces: Array = state.get("provinces", [])
	var owned := 0
	var occupied := 0
	var population := 0.0
	for province_value in provinces:
		if typeof(province_value) != TYPE_DICTIONARY:
			continue
		var province: Dictionary = province_value
		if str(province.get("owner", "")) == player_id:
			owned += 1
			population += maxf(0.0, float(province.get("population", 0.0)))
		if str(province.get("occupied_by", "")) == player_id:
			occupied += 1
	var wars := 0
	for relation_value in state.get("relations", []):
		if typeof(relation_value) == TYPE_DICTIONARY and str(relation_value.get("status", "peace")) == "war":
			wars += 1
	stats["turns_survived"] = int(stats.get("turns_survived", 0)) + 1
	stats["owned_provinces"] = owned
	stats["occupied_provinces"] = occupied
	stats["population"] = population
	stats["wars_at_end"] = wars
	stats["prestige"] = int(state.get("prestige", 0))
	var armies_value = state.get("armies", [])
	stats["army_count"] = armies_value.size() if typeof(armies_value) == TYPE_ARRAY else 0
	stats["treasury"] = float(state.get("resources", {}).get("gold", 0.0))
	stats["year"] = int(state.get("year", 1936))
	stats["month"] = int(state.get("month", 1))
	state["statistics"] = stats

func _country_goal_met(goal: Dictionary) -> bool:
	var goal_country_id := str(goal.get("country_id", ""))
	if not goal_country_id.is_empty() and goal_country_id != str(state.get("player_id", "")):
		return false
	var owned := int(state.get("owned_provinces", 0))
	var initial_owned := int(state.get("victory_initial_owned_provinces", owned))
	if owned < int(goal.get("min_provinces", 0)):
		return false
	if owned < initial_owned + int(goal.get("min_additional_provinces", 0)):
		return false
	if int(state.get("prestige", 0)) < int(goal.get("min_prestige", 0)):
		return false
	if float(state.get("population", 0.0)) < float(goal.get("min_population", 0.0)):
		return false
	if float(state.get("resources", {}).get("gold", 0.0)) < float(goal.get("min_treasury", 0.0)):
		return false
	if int(state.get("statistics", {}).get("turns_survived", 0)) < int(goal.get("survival_turns", 0)):
		return false
	if int(state.get("year", 1936)) < int(goal.get("year", 0)):
		return false
	return true

func _check_outcome() -> void:
	if not str(state.get("outcome", "")).is_empty():
		return
	var victory: Dictionary = data.get("scenario", {}).get("victory", {})
	var owned := int(state.get("owned_provinces", 0))
	var province_target := int(state.get("victory_province_control", victory.get("province_control", 24)))
	if province_target > 0 and owned >= province_target:
		state["outcome"] = "victory"
		state["victory_reason"] = "Победа: под вашим контролем %d провинций из необходимых %d." % [owned, province_target]
		return
	var active_goal_value = state.get("country_goal", {})
	if typeof(active_goal_value) == TYPE_DICTIONARY and not active_goal_value.is_empty():
		var active_goal: Dictionary = active_goal_value
		if _country_goal_met(active_goal):
			state["outcome"] = "victory"
			state["victory_reason"] = str(active_goal.get("description", "Выполнены национальные цели государства."))
			state["completed_country_goal"] = active_goal.duplicate(true)
			return
	var country_goals_value = victory.get("country_goals", [])
	if typeof(country_goals_value) == TYPE_ARRAY:
		for goal_value in country_goals_value:
			if typeof(goal_value) != TYPE_DICTIONARY:
				continue
			var goal: Dictionary = goal_value
			if _country_goal_met(goal):
				state["outcome"] = "victory"
				state["victory_reason"] = str(goal.get("description", "Выполнены национальные цели государства."))
				state["completed_country_goal"] = goal.duplicate(true)
				return
	if int(state.get("prestige", 0)) >= int(victory.get("prestige", 180)):
		state["outcome"] = "victory"
		state["victory_reason"] = "Победа: достигнут престиж %d — государство признано ведущей мировой державой." % int(state.get("prestige", 0))
		return
	if int(state.get("bankruptcy_months", 0)) >= int(victory.get("bankruptcy_months", 6)):
		state["outcome"] = "defeat"
		state["defeat_reason"] = "Поражение: казна оставалась пустой слишком долго, а государство не смогло обслуживать расходы и долг."
		return
	var survival_turns := int(victory.get("survival_turns", 0))
	if survival_turns > 0 and int(state.get("statistics", {}).get("turns_survived", 0)) >= survival_turns:
		state["outcome"] = "victory"
		state["victory_reason"] = "Победа: государство пережило %d ходов и сохранило независимость." % survival_turns
		return
	var player_capital_id := str(state.get("player_capital_id", ""))
	if not player_capital_id.is_empty():
		for province in state.get("provinces", []):
			if str(province.get("id", "")) == player_capital_id and str(province.get("owner", "")) != str(state.get("player_id", "")):
				state["outcome"] = "defeat"
				state["defeat_reason"] = "Поражение: столица потеряна. Без контроля над столицей правительство больше не может управлять государством."
				return

func outcome_description() -> String:
	return STAGE3_SCRIPT.outcome_description(state)

func take_loan(amount: float) -> bool:
	var result := STAGE3_SCRIPT.take_loan(state, amount)
	if result:
		campaign_changed.emit()
	return result

func repay_debt(amount: float) -> bool:
	var result := STAGE3_SCRIPT.repay_debt(state, amount)
	if result:
		campaign_changed.emit()
	return result

func diplomatic_action(target_id: String, action: String) -> bool:
	var result := STAGE3_SCRIPT.diplomatic_action(state, target_id, action)
	if result:
		campaign_changed.emit()
	return result

func justify_war(target_id: String, reason: String, province_id: String = "") -> bool:
	var result := STAGE3_SCRIPT.justify_war(state, target_id, reason, province_id)
	if result:
		campaign_changed.emit()
	return result

func declare_war(target_id: String) -> bool:
	var result := STAGE3_SCRIPT.declare_war(state, target_id)
	if result:
		AudioFeedback.play("war")
		campaign_changed.emit()
	return result

func building_catalog() -> Dictionary:
	return ECONOMY_SCRIPT.building_catalog()

func queue_construction(province_id: String, building_id: String) -> bool:
	if not initialized:
		return false
	var result := ECONOMY_SCRIPT.queue_construction(state, province_id, building_id)
	if result:
		campaign_changed.emit()
	return result

func set_tax_rate(value: float) -> bool:
	if not initialized:
		return false
	ECONOMY_SCRIPT.set_tax_rate(state, value)
	campaign_changed.emit()
	return true

func set_budget(category: String, value: float) -> bool:
	if not initialized or not ECONOMY_SCRIPT.set_budget(state, category, value):
		return false
	campaign_changed.emit()
	return true

func is_technology_available(technology_id: String) -> bool:
	return initialized and RESEARCH_SCRIPT.is_available(state, technology_id, data)

func start_research(technology_id: String) -> bool:
	var result := RESEARCH_SCRIPT.start_research(state, technology_id, data)
	if result:
		campaign_changed.emit()
	return result

func toggle_law(law_id: String) -> bool:
	var result := POLITICS_SCRIPT.toggle_law(state, law_id, data)
	if result:
		campaign_changed.emit()
	return result

func recruit(unit_id: String, province_id: String = "") -> bool:
	for unit in data.get("units", []):
		if str(unit.get("id", "")) == unit_id and str(unit.get("era", "industrial")) == str(state.get("era", "industrial")):
			var result := MILITARY_SCRIPT.recruit(state, unit, province_id)
			if result:
				AudioFeedback.play("recruit")
				campaign_changed.emit()
			return result
	return false

func resolve_event(option_index: int) -> bool:
	var result := EVENT_SCRIPT.resolve(state, option_index)
	if result:
		campaign_changed.emit()
	return result

func set_government_form(value: String) -> bool:
	if not initialized or not ["parliamentary", "authoritarian", "technocratic"].has(value):
		return false
	if str(state.get("government_form", "parliamentary")) == value or int(state.get("government_change_cooldown", 0)) > 0:
		return false
	var previous := str(state.get("government_form", "parliamentary"))
	state["government_form"] = value
	state["government_change_cooldown"] = 6
	state["regime_change_count"] = int(state.get("regime_change_count", 0)) + 1
	var legitimacy_shift := 4.0 if value == "parliamentary" else (-5.0 if value == "authoritarian" else 2.0)
	state["political_legitimacy"] = clampf(float(state.get("political_legitimacy", 52.3)) + legitimacy_shift, 0.0, 100.0)
	state["government_ideology"] = "social_democracy" if value == "parliamentary" else ("conservatism" if value == "authoritarian" else "liberalism")
	var new_ruling_faction := "people" if value == "parliamentary" else ("merchants" if value == "technocratic" else "nobility")
	state["ruling_faction"] = new_ruling_faction
	state["political_leader"] = POLITICS_SCRIPT._faction_leader_title(new_ruling_faction)
	var factions: Dictionary = state.get("factions", {}).duplicate(true)
	match value:
		"parliamentary":
			factions["people"] = float(factions.get("people", 35.0)) + 5.0
			state["government_trust"] = mini(100, int(state.get("government_trust", 50)) + 3)
		"authoritarian":
			factions["nobility"] = float(factions.get("nobility", 35.0)) + 5.0
			state["state_control"] = clampf(float(state.get("state_control", 45.0)) + 12.0, 0.0, 100.0)
			state["happiness"] = maxi(0, int(state.get("happiness", 55)) - 3)
		"technocratic":
			factions["merchants"] = float(factions.get("merchants", 30.0)) + 5.0
			state["science"] = float(state.get("science", 4.0)) + 1.0
	state["factions"] = factions
	var news: Array = state.get("world_news", [])
	news.push_front({"turn":int(state.get("turn", 1)),"year":int(state.get("year", 1936)),"month":int(state.get("month", 1)),"category":"politics","headline":"Изменено государственное устройство","body":"Форма правления изменена: %s → %s. Следующая смена возможна через шесть месяцев." % [previous, value]})
	state["world_news"] = news.slice(0, 60)
	campaign_changed.emit()
	return true

func endorse_ideology(ideology_id: String) -> bool:
	if not initialized:
		return false
	var result := POLITICS_SCRIPT.endorse_ideology(state, ideology_id)
	if result:
		campaign_changed.emit()
	return result

func appoint_minister(portfolio: String, candidate_id: String) -> bool:
	if not initialized:
		return false
	var result := POLITICS_SCRIPT.appoint_minister(state, portfolio, candidate_id)
	if result:
		campaign_changed.emit()
	return result

func resolve_political_event(choice: String) -> bool:
	if not initialized:
		return false
	var result := POLITICS_SCRIPT.resolve_political_event(state, choice)
	if result:
		campaign_changed.emit()
	return result

func call_vote_of_no_confidence() -> bool:
	if not initialized:
		return false
	var result := POLITICS_SCRIPT.call_vote_of_no_confidence(state)
	if result:
		campaign_changed.emit()
	return result

func resolve_political_crisis(action: String) -> bool:
	if not initialized:
		return false
	var result := POLITICS_SCRIPT.resolve_political_crisis(state, action)
	if result:
		campaign_changed.emit()
	return result

func resolve_social_tension(action: String) -> bool:
	if not initialized:
		return false
	var result := POLITICS_SCRIPT.resolve_social_tension(state, action)
	if result:
		campaign_changed.emit()
	return result

func set_difficulty(value: String) -> bool:
	if not ["easy", "normal", "hard"].has(value):
		return false
	state["difficulty"] = value
	campaign_changed.emit()
	return true

func move_army(army_id: int, destination_province_id: String) -> bool:
	var result := MILITARY_SCRIPT.order_move(state, army_id, destination_province_id)
	if result:
		campaign_changed.emit()
	return result

func merge_armies(first_id: int, second_id: int) -> bool:
	var result := MILITARY_SCRIPT.merge_armies(state, first_id, second_id)
	if result:
		campaign_changed.emit()
	return result

func split_army(army_id: int, split_ratio: float = 0.5) -> bool:
	var result := MILITARY_SCRIPT.split_army(state, army_id, split_ratio)
	if result:
		campaign_changed.emit()
	return result

func disband_army(army_id: int) -> bool:
	var result := MILITARY_SCRIPT.disband(state, army_id)
	if result:
		campaign_changed.emit()
	return result

func movement_targets(army_id: int) -> Array:
	var army: Dictionary = {}
	for army_value in state.get("armies", []):
		if typeof(army_value) == TYPE_DICTIONARY and int(army_value.get("id", -1)) == army_id:
			army = army_value
			break
	if army.is_empty():
		return []
	var current := str(army.get("location", ""))
	var result: Array = []
	for target_id in MILITARY_SCRIPT.neighbor_ids(state, current):
		for province_value in state.get("provinces", []):
			if typeof(province_value) != TYPE_DICTIONARY or str(province_value.get("id", "")) != str(target_id):
				continue
			var owner := str(province_value.get("owner", ""))
			var allowed := owner == str(state.get("player_id", ""))
			for relation in state.get("relations", []):
				if str(relation.get("id", "")) == owner and (str(relation.get("status", "peace")) == "war" or bool(relation.get("military_access", false))):
					allowed = true
			if allowed:
				result.append(province_value)
			break
	return result

func start_siege(province_id: String) -> bool:
	var result := MILITARY_SCRIPT.start_siege(state, province_id)
	if result:
		campaign_changed.emit()
	return result

func transfer_province(province_id: String, new_owner: String) -> bool:
	var provinces: Array = state.get("provinces", [])
	for province in provinces:
		if str(province.get("id", "")) == province_id:
			province["owner"] = new_owner
			state["provinces"] = provinces
			_sync_player_provinces()
			campaign_changed.emit()
			return true
	return false

func choose_national_spirit(choice_id: String) -> bool:
	var choices: Array = state.get("national_spirit_choices", [])
	if choices.has(choice_id):
		return false
	if not ["unity", "industrial_drive", "diplomatic_balance"].has(choice_id):
		return false
	choices.append(choice_id)
	state["national_spirit_choices"] = choices
	state["national_spirit"] = choice_id
	match choice_id:
		"unity":
			state["stability"] = mini(3, int(state.get("stability", 0)) + 1)
		"industrial_drive":
			state["resources"]["materials"] = float(state["resources"].get("materials", 0.0)) + 12.0
		"diplomatic_balance":
			for relation in state.get("relations", []):
				relation["trust"] = mini(100, int(relation.get("trust", 50)) + 8)
	campaign_changed.emit()
	return true

func improve_relations(target_id: String) -> bool:
	var result := STAGE3_SCRIPT.diplomatic_action(state, target_id, "improve_relations")
	if result:
		campaign_changed.emit()
	return result

func insult_country(target_id: String) -> bool:
	var result := DIPLOMACY_SCRIPT.insult(state, target_id)
	if result:
		campaign_changed.emit()
	return result

func declare_rivalry(target_id: String) -> bool:
	var result := DIPLOMACY_SCRIPT.declare_rivalry(state, target_id)
	if result:
		campaign_changed.emit()
	return result

func file_territorial_claim(target_id: String, province_id: String) -> bool:
	var result := DIPLOMACY_SCRIPT.file_territorial_claim(state, target_id, province_id)
	if result:
		campaign_changed.emit()
	return result

func offer_peace(target_id: String, province_ids: Array = [], reparations: float = 0.0, settlement: String = "annexation") -> bool:
	var result := DIPLOMACY_SCRIPT.offer_peace(state, target_id, province_ids, reparations, settlement)
	if result:
		AudioFeedback.play("peace")
		campaign_changed.emit()
	return result

func respond_to_peace(target_id: String, accept: bool) -> bool:
	var result := DIPLOMACY_SCRIPT.respond_to_peace(state, target_id, accept)
	if result:
		_sync_player_provinces()
		campaign_changed.emit()
	return result

func world_news() -> Array:
	return state.get("world_news", []).duplicate(true)

func to_dictionary() -> Dictionary:
	return {"initialized": initialized, "state": state.duplicate(true)}

func from_dictionary(payload: Dictionary) -> void:
	var saved_state = payload.get("state", payload)
	initialized = bool(payload.get("initialized", not saved_state.is_empty()))
	state = saved_state.duplicate(true) if typeof(saved_state) == TYPE_DICTIONARY else {}
	if initialized:
		STAGE3_SCRIPT.initialize(state)
		AI_SCRIPT.initialize_world(state)
		if data.is_empty():
			_load_data()
		state["political_legitimacy"] = float(state.get("political_legitimacy", 52.3))
		state["military_influence"] = float(state.get("military_influence", 30.0))
		state["regime_change_count"] = int(state.get("regime_change_count", 0))
		if state.get("armies", []).is_empty():
			MILITARY_SCRIPT.initialize_armies(state)
		_sync_player_provinces()
		campaign_changed.emit()
