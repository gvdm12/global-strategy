extends Node

signal state_changed
signal log_added(message: String)

const COUNTRY_STATE_MODEL = preload("res://Scripts/country_state.gd")
const SAVE_MIGRATOR = preload("res://Scripts/save_migrator.gd")
const LEADERS_PATH := "res://Data/current_leaders.json"
const SAVE_PATH := "user://global_strategy_save.json"

# The campaign dictionary is the only mutable game-state root. Historical4X
# exposes this exact Dictionary; legacy UI fields below are views into it.
var campaign_state: Dictionary = {}
var auto_turn_enabled: bool:
	get: return bool(campaign_state.get("auto_turn_enabled", false))
	set(value): campaign_state["auto_turn_enabled"] = value
var auto_turn_speed: int:
	get: return int(campaign_state.get("auto_turn_speed", 1))
	set(value): campaign_state["auto_turn_speed"] = clampi(value, 1, 5)

var _country_state: CountryState
var country_state: CountryState:
	get: return _country_state
	set(value):
		_country_state = value
		if _country_state != null and not campaign_state.is_empty():
			_country_state.bind_state(campaign_state)

var country_profile: Dictionary:
	get: return _legacy_dict("country_profile")
	set(value): _legacy_set("country_profile", value)
var country_profiles: Array:
	get: return _legacy_array("country_profiles")
	set(value): _legacy_set("country_profiles", value)

var current_turn: int:
	get: return int(campaign_state.get("turn", 1))
	set(value): campaign_state["turn"] = maxi(1, value)
var current_year: int:
	get: return int(campaign_state.get("year", 1936))
	set(value): campaign_state["year"] = maxi(1, value)
var current_month: int:
	get: return int(campaign_state.get("month", 1))
	set(value): campaign_state["month"] = clampi(value, 1, 12)
var current_day: int:
	get: return 1
	set(_value): campaign_state["day"] = 1
var days_elapsed: int:
	get: return maxi(0, (current_turn - 1) * 30)
	set(_value): pass

var armies: Array[Dictionary]:
	get: return _legacy_dict_array("armies")
	set(value): _legacy_set("armies", value)
var next_army_id: int:
	get: return int(_legacy_get("next_army_id", 1))
	set(value): _legacy_set("next_army_id", maxi(1, value))
var conflicts: Array[Dictionary]:
	get: return _legacy_dict_array("conflicts")
	set(value): _legacy_set("conflicts", value)
var world_diplomacy: Dictionary:
	get: return _legacy_dict("world_diplomacy")
	set(value): _legacy_set("world_diplomacy", value)
var world_conflicts: Array[Dictionary]:
	get: return _legacy_dict_array("world_conflicts")
	set(value): _legacy_set("world_conflicts", value)

var tax_rate: int:
	get: return roundi(float(campaign_state.get("tax_rate", 15)))
	set(value): campaign_state["tax_rate"] = clampf(float(value), 5.0, 35.0)
var happiness: int:
	get: return int(campaign_state.get("happiness", 55))
	set(value): campaign_state["happiness"] = clampi(value, 0, 100)
var government_trust: int:
	get: return int(campaign_state.get("government_trust", 50))
	set(value): campaign_state["government_trust"] = clampi(value, 0, 100)
var president_name: String:
	get: return str(_legacy_get("president_name", "Глава государства не назначен"))
	set(value): _legacy_set("president_name", value)
var government_name: String:
	get: return str(_legacy_get("government_name", "Национальное правительство"))
	set(value): _legacy_set("government_name", value)
var political_course: String:
	get: return str(_legacy_get("political_course", "Сбалансированное развитие"))
	set(value): _legacy_set("political_course", value)
var monthly_income: float:
	get: return float(campaign_state.get("last_economy", {}).get("income", 0.0))
	set(value): _legacy_set("monthly_income_override", value)
var monthly_expenses: float:
	get: return float(campaign_state.get("last_economy", {}).get("upkeep", 0.0))
	set(value): _legacy_set("monthly_expenses_override", value)
var public_debt: float:
	get: return float(campaign_state.get("public_debt", 0.0))
	set(value): campaign_state["public_debt"] = maxf(0.0, value)
var budget_breakdown: Dictionary:
	get: return _legacy_dict("budget_breakdown")
	set(value): _legacy_set("budget_breakdown", value)
var education_budget: int:
	get: return roundi(float(campaign_state.get("education_budget", 8)))
	set(value): campaign_state["education_budget"] = clampf(float(value), 0.0, 30.0)
var healthcare_budget: int:
	get: return roundi(float(campaign_state.get("healthcare_budget", 7)))
	set(value): campaign_state["healthcare_budget"] = clampf(float(value), 0.0, 30.0)
var infrastructure_budget: int:
	get: return roundi(float(campaign_state.get("infrastructure_budget", 6)))
	set(value): campaign_state["infrastructure_budget"] = clampf(float(value), 0.0, 30.0)
var defense_budget: int:
	get: return roundi(float(campaign_state.get("defense_budget", 8)))
	set(value): campaign_state["defense_budget"] = clampf(float(value), 0.0, 30.0)
var construction_queue: Array[Dictionary]:
	get: return _legacy_dict_array("construction_queue")
	set(value): _legacy_set("construction_queue", value)
var trade_bonus: float:
	get: return float(_legacy_get("trade_bonus", 0.0))
	set(value): _legacy_set("trade_bonus", value)
var policy_expense_modifier: float:
	get: return float(_legacy_get("policy_expense_modifier", 0.0))
	set(value): _legacy_set("policy_expense_modifier", value)
var buildings: Array[Dictionary]:
	get: return _legacy_dict_array("buildings")
	set(value): _legacy_set("buildings", value)
var city_buildings: Dictionary:
	get: return _legacy_dict("city_buildings")
	set(value): _legacy_set("city_buildings", value)
var relations: Array[Dictionary]:
	get: return _legacy_dict_array("legacy_relations")
	set(value): _legacy_set("legacy_relations", value)
var world_states: Dictionary:
	get: return _legacy_dict("world_states")
	set(value): _legacy_set("world_states", value)
var current_leaders: Dictionary = {}
var head_of_state_title: String:
	get: return str(_legacy_get("head_of_state_title", "Глава государства"))
	set(value): _legacy_set("head_of_state_title", value)
var head_of_government_name: String:
	get: return str(_legacy_get("head_of_government_name", ""))
	set(value): _legacy_set("head_of_government_name", value)
var head_of_government_title: String:
	get: return str(_legacy_get("head_of_government_title", "Глава правительства"))
	set(value): _legacy_set("head_of_government_title", value)
var region_states: Dictionary:
	get: return _legacy_dict("region_states")
	set(value): _legacy_set("region_states", value)
var region_country_id: String:
	get: return str(_legacy_get("region_country_id", ""))
	set(value): _legacy_set("region_country_id", value)
var active_research: String:
	get: return str(campaign_state.get("active_technology", ""))
	set(value): campaign_state["active_technology"] = value
var research_progress: int:
	get: return roundi(float(campaign_state.get("research_progress", 0.0)))
	set(value): campaign_state["research_progress"] = float(maxi(0, value))
var completed_research: Array[String]:
	get: return _campaign_string_array("completed_technologies")
	set(value): campaign_state["completed_technologies"] = value
var technologies: Array:
	get: return Historical4X.data.get("technologies", [])
var event_log: Array[String]:
	get: return _legacy_string_array("event_log")
	set(value): _legacy_set("event_log", value)

func _legacy_state() -> Dictionary:
	if not campaign_state.has("legacy") or typeof(campaign_state.get("legacy")) != TYPE_DICTIONARY:
		campaign_state["legacy"] = {}
	return campaign_state["legacy"]

func _legacy_get(key: String, fallback: Variant = null) -> Variant:
	return _legacy_state().get(key, fallback)

func _legacy_set(key: String, value: Variant) -> void:
	var legacy := _legacy_state()
	legacy[key] = value
	campaign_state["legacy"] = legacy

func _legacy_dict(key: String) -> Dictionary:
	var legacy := _legacy_state()
	var value = legacy.get(key, {})
	if typeof(value) != TYPE_DICTIONARY:
		value = {}
		legacy[key] = value
		campaign_state["legacy"] = legacy
	return value

func _legacy_array(key: String) -> Array:
	var legacy := _legacy_state()
	var value = legacy.get(key, [])
	if typeof(value) != TYPE_ARRAY:
		value = []
		legacy[key] = value
		campaign_state["legacy"] = legacy
	return value

func _legacy_dict_array(key: String) -> Array[Dictionary]:
	var legacy := _legacy_state()
	var value = legacy.get(key, null)
	if value is Array and value.is_typed():
		return value
	var result: Array[Dictionary] = []
	if value is Array:
		for item in value:
			if typeof(item) == TYPE_DICTIONARY:
				result.append(item)
	legacy[key] = result
	campaign_state["legacy"] = legacy
	return result

func _legacy_string_array(key: String) -> Array[String]:
	var legacy := _legacy_state()
	var value = legacy.get(key, null)
	if value is Array and value.is_typed():
		return value
	var result: Array[String] = []
	if value is Array:
		for item in value:
			result.append(str(item))
	legacy[key] = result
	campaign_state["legacy"] = legacy
	return result

func _campaign_string_array(key: String) -> Array[String]:
	var value = campaign_state.get(key, null)
	if value is Array and value.is_typed():
		return value
	var result: Array[String] = []
	if value is Array:
		for item in value:
			result.append(str(item))
	campaign_state[key] = result
	return result

const SAVE_PATH := "user://global_strategy_save.json"

func _ready() -> void:
	_load_current_leaders()
	if not state_changed.is_connected(save_game):
		state_changed.connect(save_game)

func _load_current_leaders() -> void:
	current_leaders.clear()
	if not FileAccess.file_exists(LEADERS_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(LEADERS_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var leaders_value = parsed.get("leaders", {})
	if typeof(leaders_value) == TYPE_DICTIONARY:
		current_leaders = leaders_value

func _apply_profile_leaders(country_id: String) -> void:
	var leader_value = current_leaders.get(country_id, {})
	var leader: Dictionary = leader_value if typeof(leader_value) == TYPE_DICTIONARY else {}
	president_name = str(leader.get("head_of_state", "Нет данных в справочной базе"))
	head_of_state_title = str(leader.get("head_of_state_title", "Глава государства"))
	head_of_government_name = str(leader.get("head_of_government", ""))
	head_of_government_title = str(leader.get("head_of_government_title", "Глава правительства"))

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		save_game()

func start_new_game(profile: Dictionary, all_profiles: Array) -> void:
	country_profile = profile.duplicate(true)
	country_profiles = all_profiles.duplicate(true)
	country_state = COUNTRY_STATE_MODEL.from_profile(country_profile)
	country_state.treasury = maxf(500.0, 600.0 + (country_state.population / 1000000.0) * 20.0)
	current_turn = 1
	current_year = 1936
	current_month = 1
	current_day = 1
	days_elapsed = 0
	armies.clear()
	next_army_id = 1
	conflicts.clear()
	world_diplomacy.clear()
	world_conflicts.clear()
	tax_rate = 15
	happiness = 62
	government_trust = 55
	_apply_profile_leaders(country_state.country_id)
	government_name = "Национальное правительство"
	region_states.clear()
	region_country_id = country_state.country_id
	political_course = "Сбалансированное развитие"
	monthly_income = 0.0
	monthly_expenses = 0.0
	public_debt = 0.0
	budget_breakdown.clear()
	education_budget = 12
	healthcare_budget = 12
	infrastructure_budget = 10
	defense_budget = 14
	construction_queue.clear()
	trade_bonus = 0.0
	policy_expense_modifier = 0.0
	buildings.clear()
	city_buildings.clear()
	relations.clear()
	active_research = ""
	research_progress = 0
	completed_research.clear()
	technologies = [
		{"id":"agriculture", "name":"Современное сельское хозяйство", "cost":180, "effect":"Сельское хозяйство +5"},
		{"id":"education", "name":"Реформа образования", "cost":220, "effect":"Развитие +4, доверие +2"},
		{"id":"industry", "name":"Промышленная автоматизация", "cost":300, "effect":"Промышленность +6"},
		{"id":"energy", "name":"Энергетическая эффективность", "cost":260, "effect":"Инфраструктура +4"}
	]
	event_log.clear()
	_calculate_budget()
	_build_relations()
	_build_world_states()
	_build_world_diplomacy()
	Historical4X.start_campaign(country_state.country_id, country_profile)
	campaign_state = Historical4X.state
	current_turn = int(campaign_state.get("turn", 1))
	current_year = int(campaign_state.get("year", 1936))
	current_month = int(campaign_state.get("month", 1))
	current_day = 1
	days_elapsed = 0
	auto_turn_enabled = false
	auto_turn_speed = 1
	_add_log("Начало нового государства: %s." % country_state.country_name)
	state_changed.emit()

func _build_relations() -> void:
	var neighbor_ids: Array = country_profile.get("neighbors", [])
	for profile in country_profiles:
		if typeof(profile) != TYPE_DICTIONARY:
			continue
		var foreign_id := str(profile.get("id", ""))
		if foreign_id.is_empty() or foreign_id == country_state.country_id:
			continue
		var leader_value = current_leaders.get(foreign_id, {})
		var leader: Dictionary = leader_value if typeof(leader_value) == TYPE_DICTIONARY else {}
		relations.append({
			"id": foreign_id,
			"name": str(profile.get("name", "Неизвестная страна")),
			"map_name": str(profile.get("map_name", profile.get("name", ""))),
			"relation": 50,
			"trade": false,
			"trade_offer": false,
			"aid_received": 0,
			"leader_name": str(profile.get("leader_name", leader.get("head_of_state", "Не указано"))),
			"head_of_state": str(leader.get("head_of_state", "")),
			"head_of_state_title": str(leader.get("head_of_state_title", "Глава государства")),
			"head_of_government": str(leader.get("head_of_government", "")),
			"head_of_government_title": str(leader.get("head_of_government_title", "Глава правительства")),
			"is_neighbor": neighbor_ids.has(foreign_id),
			"non_aggression": false,
			"alliance": false,
			"alliance_type": "none",
			"transit_rights": false,
			"trade_volume": 0.0,
			"tariff_percent": 5,
			"war_support": 0.0,
			"last_action": "Нет соглашений"
		})

func _build_world_states() -> void:
	world_states.clear()
	for profile in country_profiles:
		if typeof(profile) != TYPE_DICTIONARY:
			continue
		var country_id := str(profile.get("id", ""))
		if country_id.is_empty():
			continue
		var gameplay_value = profile.get("gameplay", {})
		var gameplay: Dictionary = gameplay_value if typeof(gameplay_value) == TYPE_DICTIONARY else {}
		var population := roundi(_number_or(profile.get("population", null), 0.0))
		var development := clampi(roundi(_number_or(gameplay.get("development", null), 45.0)), 0, 100)
		var industry := clampi(roundi(_number_or(gameplay.get("industry", null), 40.0)), 0, 100)
		var stability := clampi(roundi(_number_or(gameplay.get("stability", null), 50.0)), 0, 100)
		var economy_index := clampf(development * 0.45 + industry * 0.55, 1.0, 100.0)
		world_states[country_id] = {
			"id": country_id,
			"name": str(profile.get("name", "Государство")),
			"map_name": str(profile.get("map_name", profile.get("name", ""))),
			"population": population,
			"development": development,
			"industry": industry,
			"stability": stability,
			"happiness": 55,
			"economy_index": economy_index,
			"treasury": maxf(10.0, float(population) / 1000000.0 * 2.0 + industry * 0.5),
			"ai_policy": "balanced",
			"diplomatic_influence": 50,
			"army_size": clampi(roundi(float(population) / 4000.0), 1000, 250000),
			"army_readiness": 65
		}
	_sync_player_world_state()

func _sync_player_world_state() -> void:
	if country_state == null:
		return
	var player_army_size := 0
	for army in armies:
		player_army_size += roundi(_number_or(army.get("soldiers", 0), 0.0))
	world_states[country_state.country_id] = {
		"id": country_state.country_id,
		"name": country_state.country_name,
		"map_name": str(country_profile.get("map_name", country_state.country_name)),
		"population": country_state.population,
		"development": country_state.development,
		"industry": country_state.industry,
		"stability": country_state.stability,
		"happiness": happiness,
		"economy_index": clampf(float(country_state.development) * 0.45 + float(country_state.industry) * 0.55, 1.0, 100.0),
		"treasury": country_state.treasury,
		"army_size": player_army_size,
		"army_readiness": 70
	}

func get_world_state_for_map_name(map_name: String) -> Dictionary:
	for state_value in world_states.values():
		if typeof(state_value) == TYPE_DICTIONARY and str(state_value.get("map_name", "")) == map_name:
			return state_value
	return {}

func _advance_world_simulation() -> void:
	for country_id in world_states.keys():
		if str(country_id) == country_state.country_id:
			continue
		var state: Dictionary = world_states[country_id]
		var population := roundi(_number_or(state.get("population", 0), 0.0))
		var development := roundi(_number_or(state.get("development", 45), 45.0))
		var industry := roundi(_number_or(state.get("industry", 40), 40.0))
		var stability := roundi(_number_or(state.get("stability", 50), 50.0))
		var happiness_value := roundi(_number_or(state.get("happiness", 55), 55.0))
		var growth_rate := 0.000015 + float(development) * 0.00000015
		if happiness_value < 30:
			growth_rate = -0.000005
		population = maxi(0, population + roundi(float(population) * growth_rate))
		var economic_index := _number_or(state.get("economy_index", 45.0), 45.0)
		economic_index = clampf(economic_index + (float(industry) - 45.0) * 0.0008 + (float(stability) - 50.0) * 0.0003, 1.0, 100.0)
		var treasury := _number_or(state.get("treasury", 10.0), 10.0)
		treasury = maxf(0.0, treasury + float(population) / 1000000.0 * 0.025 + (economic_index - 45.0) * 0.015)
		if current_month % 6 == 0 and treasury >= 20.0:
			if stability < 38:
				state["ai_policy"] = "stability"
				stability = mini(100, stability + 2)
				happiness_value = mini(100, happiness_value + 1)
				treasury -= 12.0
			elif happiness_value < 42:
				state["ai_policy"] = "social"
				happiness_value = mini(100, happiness_value + 3)
				stability = mini(100, stability + 1)
				treasury -= 14.0
			elif economic_index < 60.0 and industry < 90:
				state["ai_policy"] = "economic_growth"
				industry += 1
				economic_index = minf(100.0, economic_index + 0.8)
				treasury -= 18.0
			elif development < 90:
				state["ai_policy"] = "education_and_development"
				development += 1
				treasury -= 15.0
			else:
				state["ai_policy"] = "balanced"
		state["population"] = population
		state["development"] = development
		state["industry"] = industry
		state["stability"] = stability
		var army_size := roundi(_number_or(state.get("army_size", 1000), 1000.0))
		if current_month % 6 == 0:
			if treasury > 45.0 and stability >= 30:
				army_size = mini(250000, army_size + 1000 + roundi(float(population) / 10000000.0) * 1000)
				treasury = maxf(0.0, treasury - 8.0)
				state["army_readiness"] = mini(100, roundi(_number_or(state.get("army_readiness", 65), 65.0)) + 2)
			elif treasury < 8.0 or stability < 20:
				army_size = maxi(1000, army_size - 1000)
				state["army_readiness"] = maxi(20, roundi(_number_or(state.get("army_readiness", 65), 65.0)) - 3)
		state["army_size"] = army_size
		state["happiness"] = happiness_value
		state["economy_index"] = economic_index
		state["treasury"] = treasury
		world_states[country_id] = state
	_sync_player_world_state()



func _build_world_diplomacy() -> void:
	world_diplomacy.clear()
	var known_ids: Dictionary = {}
	for profile_value in country_profiles:
		if typeof(profile_value) == TYPE_DICTIONARY:
			var profile: Dictionary = profile_value
			known_ids[str(profile.get("id", ""))] = true
	for profile_value in country_profiles:
		if typeof(profile_value) != TYPE_DICTIONARY:
			continue
		var profile: Dictionary = profile_value
		var country_id := str(profile.get("id", ""))
		var neighbors: Array = profile.get("neighbors", [])
		for neighbor_value in neighbors:
			var neighbor_id := str(neighbor_value)
			if neighbor_id.is_empty() or not known_ids.has(neighbor_id) or neighbor_id == country_id:
				continue
			var first_id := country_id if country_id < neighbor_id else neighbor_id
			var second_id := neighbor_id if country_id < neighbor_id else country_id
			var pair_key := first_id + "|" + second_id
			if not world_diplomacy.has(pair_key):
				world_diplomacy[pair_key] = {
					"a": first_id,
					"b": second_id,
					"relation": 50,
					"trade": false,
					"alliance": false
				}

func _has_world_conflict(pair_key: String) -> bool:
	for conflict in world_conflicts:
		if str(conflict.get("pair_key", "")) == pair_key and str(conflict.get("status", "")) == "active":
			return true
	return false

func _process_world_diplomacy() -> void:
	for pair_key_value in world_diplomacy.keys():
		var pair_key := str(pair_key_value)
		var pair: Dictionary = world_diplomacy[pair_key]
		var first_id := str(pair.get("a", ""))
		var second_id := str(pair.get("b", ""))
		if first_id == country_state.country_id or second_id == country_state.country_id:
			continue
		var first_state: Dictionary = world_states.get(first_id, {})
		var second_state: Dictionary = world_states.get(second_id, {})
		if first_state.is_empty() or second_state.is_empty():
			continue
		var relation_score := roundi(_number_or(pair.get("relation", 50), 50.0))
		var stability_gap := absf(_number_or(first_state.get("stability", 50), 50.0) - _number_or(second_state.get("stability", 50), 50.0))
		var trend_roll := posmod(absi(hash(pair_key + str(current_year) + str(current_month))), 100)
		if stability_gap < 18.0 and trend_roll < 56:
			relation_score += 1
		elif trend_roll > 91:
			relation_score -= 2
		if bool(pair.get("trade", false)):
			relation_score += 1
		if bool(pair.get("alliance", false)):
			relation_score += 1
		relation_score = clampi(relation_score, 0, 100)
		if relation_score >= 72:
			pair["trade"] = true
		if relation_score >= 88:
			pair["alliance"] = true
		if relation_score <= 18 and not _has_world_conflict(pair_key) and current_month % 3 == 0:
			var conflict_roll := posmod(absi(hash(pair_key + "world_conflict" + str(current_turn))), 100)
			if conflict_roll < 12:
				world_conflicts.append({
					"pair_key": pair_key,
					"a": first_id,
					"b": second_id,
					"score": 0.0,
					"days": 0,
					"status": "active"
				})
				pair["trade"] = false
				pair["alliance"] = false
				_add_log("Мировые события: между %s и %s начался международный конфликт." % [str(first_state.get("name", first_id)), str(second_state.get("name", second_id))])
		pair["relation"] = relation_score
		world_diplomacy[pair_key] = pair
	for index in range(world_conflicts.size()):
		var conflict: Dictionary = world_conflicts[index]
		if str(conflict.get("status", "")) != "active":
			continue
		var a_id := str(conflict.get("a", ""))
		var b_id := str(conflict.get("b", ""))
		var a_state: Dictionary = world_states.get(a_id, {})
		var b_state: Dictionary = world_states.get(b_id, {})
		if a_state.is_empty() or b_state.is_empty():
			continue
		var a_strength := _number_or(a_state.get("army_size", 1000), 1000.0) * 0.001 + _number_or(a_state.get("economy_index", 40), 40.0) * 0.25 + _number_or(a_state.get("stability", 50), 50.0) * 0.2
		var b_strength := _number_or(b_state.get("army_size", 1000), 1000.0) * 0.001 + _number_or(b_state.get("economy_index", 40), 40.0) * 0.25 + _number_or(b_state.get("stability", 50), 50.0) * 0.2
		var score := _number_or(conflict.get("score", 0.0), 0.0)
		score = clampf(score + (a_strength - b_strength) / maxf(10.0, a_strength + b_strength) * 35.0, -100.0, 100.0)
		conflict["score"] = score
		conflict["days"] = roundi(_number_or(conflict.get("days", 0), 0.0)) + 30
		if score >= 100.0 or score <= -100.0:
			var winner_id := a_id if score >= 100.0 else b_id
			var loser_id := b_id if score >= 100.0 else a_id
			if not _capture_world_province(loser_id, winner_id):
				var loser_state: Dictionary = world_states.get(loser_id, {})
				var pending: Array = loser_state.get("pending_conquests", [])
				pending.append(winner_id)
				loser_state["pending_conquests"] = pending
				world_states[loser_id] = loser_state
			conflict["status"] = "peace"
			conflict["winner"] = winner_id
			var pair: Dictionary = world_diplomacy.get(str(conflict.get("pair_key", "")), {})
			pair["relation"] = 30
			pair["trade"] = false
			pair["alliance"] = false
			world_diplomacy[str(conflict.get("pair_key", ""))] = pair
			_add_log("Мировой конфликт завершён: %s добилось преимущества над %s." % [str(world_states.get(winner_id, {}).get("name", winner_id)), str(world_states.get(loser_id, {}).get("name", loser_id))])
		world_conflicts[index] = conflict

func _capture_world_province(loser_id: String, winner_id: String) -> bool:
	var candidates: Array[String] = []
	for region_id_value in region_states.keys():
		var region_id := str(region_id_value)
		var region: Dictionary = region_states[region_id]
		if str(region.get("owner_id", "")) == loser_id and str(region.get("province_of", "")) == loser_id:
			candidates.append(region_id)
	if candidates.is_empty():
		return false
	candidates.sort()
	var selected_id := candidates[posmod(absi(hash(loser_id + winner_id + str(current_turn))), candidates.size())]
	transfer_region_ownership(selected_id, winner_id, false)
	return true

func _apply_pending_conquests(country_id: String) -> void:
	var state: Dictionary = world_states.get(country_id, {})
	var pending: Array = state.get("pending_conquests", [])
	if pending.is_empty():
		return
	for winner_value in pending:
		if _capture_world_province(country_id, str(winner_value)):
			continue
	state["pending_conquests"] = []
	world_states[country_id] = state

func _process_world_events() -> void:
	if world_states.is_empty():
		return
	var foreign_ids: Array = []
	for country_id in world_states.keys():
		if str(country_id) != country_state.country_id:
			foreign_ids.append(str(country_id))
	if foreign_ids.is_empty():
		return
	var selector := posmod(absi(hash(str(current_year) + ":" + str(current_month) + ":world")), foreign_ids.size())
	var country_id := str(foreign_ids[selector])
	var state: Dictionary = world_states[country_id]
	var roll := posmod(absi(hash(country_id + str(current_year) + str(current_month) + "event")), 100)
	if roll >= 24:
		return
	match roll % 3:
		0:
			state["industry"] = mini(100, roundi(_number_or(state.get("industry", 40), 40.0)) + 2)
			state["economy_index"] = minf(100.0, _number_or(state.get("economy_index", 45.0), 45.0) + 1.5)
			state["treasury"] = maxf(0.0, _number_or(state.get("treasury", 0.0), 0.0) - 12.0)
			_add_log("Мировые события: %s привлекло инвестиции и ускорило промышленный рост." % str(state.get("name", "Государство")))
		1:
			state["stability"] = maxi(0, roundi(_number_or(state.get("stability", 50), 50.0)) - 4)
			state["happiness"] = maxi(0, roundi(_number_or(state.get("happiness", 55), 55.0)) - 3)
			_add_log("Мировые события: политический кризис снизил стабильность в государстве %s." % str(state.get("name", "Государство")))
		2:
			state["development"] = mini(100, roundi(_number_or(state.get("development", 45), 45.0)) + 2)
			state["happiness"] = mini(100, roundi(_number_or(state.get("happiness", 55), 55.0)) + 2)
			_add_log("Мировые события: социальная реформа улучшила развитие в государстве %s." % str(state.get("name", "Государство")))
	world_states[country_id] = state

func _number_or(value: Variant, fallback: float) -> float:
	var value_type := typeof(value)
	if value_type == TYPE_INT or value_type == TYPE_FLOAT:
		return value
	if value_type == TYPE_STRING:
		var text_value: String = value
		if text_value.is_valid_float():
			return text_value.to_float()
	return fallback

func _calculate_budget() -> void:
	if country_state == null:
		return
	var population_millions := float(country_state.population) / 1000000.0
	var regional_tax_income := 0.0
	var regional_population := 0
	for region_value in region_states.values():
		if typeof(region_value) != TYPE_DICTIONARY:
			continue
		var region: Dictionary = region_value
		if str(region.get("owner_id", country_state.country_id)) != country_state.country_id:
			continue
		var region_population := maxi(0, roundi(_number_or(region.get("population", 0), 0.0)))
		var region_tax := clampi(roundi(_number_or(region.get("tax_rate", tax_rate), float(tax_rate))), 5, 35)
		regional_population += region_population
		regional_tax_income += float(region_population) / 1000000.0 * float(region_tax) * 0.22
	var household_tax := regional_tax_income if regional_population > 0 else population_millions * float(tax_rate) * 0.22
	var corporate_tax := float(country_state.industry) * 0.24
	var agriculture_income := float(country_state.agriculture) * 0.16
	var resource_income := float(country_state.resources.size()) * 0.8
	var building_income := 0.0
	var building_upkeep := 0.0
	for building in buildings:
		building_income += _number_or(building.get("income", 0.0), 0.0)
		building_upkeep += _number_or(building.get("upkeep", 0.0), 0.0)
	var army_upkeep := 0.0
	for army in armies:
		army_upkeep += float(roundi(_number_or(army.get("soldiers", 0), 0.0))) / 1000.0 * 1.2
	var administration := 12.0 + population_millions * 0.30
	var education := float(education_budget) * (0.25 + population_millions * 0.025)
	var healthcare := float(healthcare_budget) * (0.30 + population_millions * 0.03)
	var infrastructure := float(infrastructure_budget) * (0.35 + float(country_state.infrastructure) * 0.012)
	var defense := float(defense_budget) * 0.45 + army_upkeep
	var trade_income := trade_bonus
	for relation in relations:
		if bool(relation.get("trade", false)):
			var volume := _number_or(relation.get("trade_volume", 0.0), 0.0)
			var tariff := clampf(float(relation.get("tariff_percent", 5)) / 100.0, 0.0, 0.5)
			trade_income += volume * (1.0 - tariff)
	var debt_interest := public_debt * 0.0025
	var total_income := household_tax + corporate_tax + agriculture_income + resource_income + trade_income + building_income
	var total_expenses := administration + education + healthcare + infrastructure + defense + building_upkeep + policy_expense_modifier + debt_interest
	budget_breakdown = {
		"income": {"household_taxes":household_tax,"corporate_taxes":corporate_tax,"agriculture":agriculture_income,"resources":resource_income,"trade":trade_income,"buildings":building_income},
		"expenses": {"administration":administration,"education":education,"healthcare":healthcare,"infrastructure":infrastructure,"defense":defense,"building_maintenance":building_upkeep,"policy":policy_expense_modifier,"debt_interest":debt_interest}
	}
	monthly_income = maxf(0.0, total_income)
	monthly_expenses = maxf(0.0, total_expenses)

func _process_construction_queue() -> void:
	var completed: Array[Dictionary] = []
	for index in range(construction_queue.size() - 1, -1, -1):
		var project: Dictionary = construction_queue[index]
		project["days_remaining"] = maxi(0, roundi(_number_or(project.get("days_remaining", 1), 1.0)) - 1)
		if int(project["days_remaining"]) <= 0:
			completed.append(project)
			construction_queue.remove_at(index)
		else:
			construction_queue[index] = project
	for project in completed:
		var building: Dictionary = project.get("building", {})
		if str(project.get("target_type", "city")) == "region":
			var region_id := str(project.get("region_id", ""))
			if region_states.has(region_id):
				var region: Dictionary = region_states[region_id]
				var region_buildings: Array = region.get("buildings", [])
				region_buildings.append(building)
				region["buildings"] = region_buildings
				match str(building.get("id", "")):
					"road", "power":
						region["infrastructure"] = mini(100, roundi(_number_or(region.get("infrastructure", 40), 40.0)) + 3)
					"port":
						region["industry"] = mini(100, roundi(_number_or(region.get("industry", 40), 40.0)) + 2)
					"farm":
						region["agriculture"] = mini(100, roundi(_number_or(region.get("agriculture", 40), 40.0)) + 4)
					"factory":
						region["industry"] = mini(100, roundi(_number_or(region.get("industry", 40), 40.0)) + 3)
					"school", "university", "research":
						region["development"] = mini(100, roundi(_number_or(region.get("development", 40), 40.0)) + 3)
					"hospital", "housing":
						region["happiness"] = mini(100, roundi(_number_or(region.get("happiness", 55), 55.0)) + 2)
				region_states[region_id] = region
				buildings.append(building)
				_add_log("Завершено строительство в провинции %s: %s." % [str(region.get("name", "")), str(building.get("name", "объект"))])
		else:
			var city := str(project.get("city", ""))
			if not city_buildings.has(city):
				city_buildings[city] = []
			city_buildings[city].append(building)
			buildings.append(building)
			_apply_building_effect(str(building.get("id", "")))
			_add_log("Завершено строительство: %s — %s." % [city, str(building.get("name", "объект"))])
	_calculate_budget()
	if not completed.is_empty():
		state_changed.emit()

func _apply_building_effect(building_id: String) -> void:
	match building_id:
		"road":
			country_state.infrastructure = mini(100, country_state.infrastructure + 4)
		"school":
			country_state.development = mini(100, country_state.development + 2)
			government_trust = mini(100, government_trust + 1)
		"university":
			country_state.development = mini(100, country_state.development + 4)
		"hospital":
			happiness = mini(100, happiness + 3)
		"housing":
			happiness = mini(100, happiness + 2)
		"factory":
			country_state.industry = mini(100, country_state.industry + 4)
		"farm":
			country_state.agriculture = mini(100, country_state.agriculture + 4)
		"port":
			country_state.infrastructure = mini(100, country_state.infrastructure + 2)
			country_state.industry = mini(100, country_state.industry + 2)
		"power":
			country_state.infrastructure = mini(100, country_state.infrastructure + 3)
		"research":
			country_state.development = mini(100, country_state.development + 2)
		"civil_protection":
			country_state.infrastructure = mini(100, country_state.infrastructure + 2)
			happiness = mini(100, happiness + 1)

func set_budget_allocation(category: String, value: int) -> void:
	var allocation := clampi(value, 1, 40)
	match category:
		"education": education_budget = allocation
		"healthcare": healthcare_budget = allocation
		"infrastructure": infrastructure_budget = allocation
		"defense": defense_budget = allocation
		_: return
	_calculate_budget()
	_add_log("Изменено финансирование: %s — %d пунктов." % [category, allocation])
	state_changed.emit()

func _process_diplomatic_ai() -> void:
	for index in range(relations.size()):
		var relation: Dictionary = relations[index]
		var score := roundi(_number_or(relation.get("relation", 50), 50.0))
		var conflict_active := not get_conflict_for_country(str(relation.get("id", ""))).is_empty()
		if conflict_active:
			score = maxi(0, score - 2)
		elif bool(relation.get("alliance", false)) or bool(relation.get("trade", false)):
			score = mini(100, score + 1)
		var foreign := get_world_state_for_map_name(str(relation.get("map_name", "")))
		if absf(float(country_state.stability) - _number_or(foreign.get("stability", 50), 50.0)) < 20.0:
			score = mini(100, score + 1)
		var roll := posmod(absi(hash(str(relation.get("id", "")) + str(current_year) + str(current_month) + "diplomacy")), 100)
		if not conflict_active and not bool(relation.get("trade", false)) and score >= 62 and roll < 12:
			relation["trade_offer"] = true
			relation["last_action"] = "Предложение о торговом соглашении"
		if not conflict_active and score >= 78 and not bool(relation.get("non_aggression", false)) and roll < 8:
			relation["non_aggression"] = true
			relation["last_action"] = "Пакт о ненападении предложен ИИ"
		relation["relation"] = clampi(score, 0, 100)
		relations[index] = relation

func appoint_president(name: String) -> void:
	var cleaned_name := name.strip_edges()
	if cleaned_name.is_empty():
		return
	president_name = cleaned_name
	_add_log("Назначен глава государства: %s." % president_name)
	state_changed.emit()

func initialize_regions(country_map_name: String, regions: Array, cities: Array) -> void:
	if country_state == null or country_map_name.is_empty():
		return
	var own_map_name := str(country_profile.get("map_name", country_state.country_name))
	var owner_id := ""
	var owner_name := country_map_name
	var owner_population := 0
	if country_map_name == own_map_name:
		owner_id = country_state.country_id
		owner_name = country_state.country_name
		owner_population = country_state.population
	else:
		for profile_value in country_profiles:
			if typeof(profile_value) != TYPE_DICTIONARY:
				continue
			var profile: Dictionary = profile_value
			if str(profile.get("map_name", profile.get("name", ""))) == country_map_name:
				owner_id = str(profile.get("id", ""))
				owner_name = str(profile.get("name", country_map_name))
				var foreign_state: Dictionary = world_states.get(owner_id, {})
				owner_population = roundi(_number_or(foreign_state.get("population", profile.get("population", 0)), 0.0))
				break
	if owner_id.is_empty():
		return
	var added_count := 0
	for region_value in regions:
		if typeof(region_value) != TYPE_DICTIONARY:
			continue
		var region: Dictionary = region_value
		var region_id := str(region.get("id", ""))
		if region_id.is_empty() or region_states.has(region_id):
			continue
		var polygons_value = region.get("polygons", [])
		var polygons: Array = polygons_value if typeof(polygons_value) == TYPE_ARRAY else []
		var city_population := 0
		var city_count := 0
		for city_value in cities:
			if typeof(city_value) != TYPE_DICTIONARY:
				continue
			var city: Dictionary = city_value
			var city_country := str(city.get("country", ""))
			if city_country != country_map_name and city_country != owner_name:
				continue
			var point := Vector2(
				_number_or(city.get("longitude", null), 0.0),
				_number_or(city.get("latitude", null), 0.0)
			)
			for polygon_value in polygons:
				if polygon_value is PackedVector2Array and Geometry2D.is_point_in_polygon(point, polygon_value):
					var population := roundi(_number_or(city.get("population", 0), 0.0))
					if population > 0:
						city_population += population
						city_count += 1
					break
		region_states[region_id] = {
			"id": region_id,
			"name": str(region.get("name", "Провинция")),
			"type": str(region.get("type", "Административная провинция")),
			"area_km2": _number_or(region.get("area_km2", 0), 0.0),
			"population": 0,
			"city_population": city_population,
			"population_source": "Оценка по распределению городов",
			"city_count": city_count,
			"owner_id": owner_id,
			"owner_name": owner_name,
			"original_owner_id": owner_id,
			"province_of": owner_id,
			"map_country": country_map_name,
			"tax_rate": tax_rate,
			"development": 45,
			"industry": 40,
			"infrastructure": 40,
			"investments": 0,
			"buildings": []
		}
		added_count += 1
	_apply_pending_conquests(owner_id)
	if added_count > 0:
		_redistribute_region_population(owner_id)
		region_country_id = owner_id
		_add_log("Загружены провинции государства %s: %d." % [owner_name, added_count])
		_calculate_budget()
		state_changed.emit()

func _redistribute_region_population(country_id: String = "") -> void:
	if country_state == null or region_states.is_empty():
		return
	var target_country_id := country_state.country_id if country_id.is_empty() else country_id
	var target_population := country_state.population
	if target_country_id != country_state.country_id:
		var target_state: Dictionary = world_states.get(target_country_id, {})
		target_population = roundi(_number_or(target_state.get("population", 0), 0.0))
	var region_ids: Array = []
	var total_city_population := 0.0
	var positive_city_regions := 0
	for region_id in region_states.keys():
		var region: Dictionary = region_states[region_id]
		if str(region.get("owner_id", country_state.country_id)) != target_country_id:
			continue
		region_ids.append(region_id)
		var city_population := _number_or(region.get("city_population", 0), 0.0)
		if city_population > 0.0:
			total_city_population += city_population
			positive_city_regions += 1
	if region_ids.is_empty():
		return
	var average_city_population := total_city_population / maxf(1.0, float(positive_city_regions))
	var weights: Dictionary = {}
	var total_weight := 0.0
	for region_id in region_ids:
		var region: Dictionary = region_states[region_id]
		var city_population := _number_or(region.get("city_population", 0), 0.0)
		var weight := city_population if city_population > 0.0 else (average_city_population * 0.15 if average_city_population > 0.0 else 1.0)
		weights[region_id] = weight
		total_weight += weight
	if total_weight <= 0.0:
		total_weight = float(region_ids.size())
		for region_id in region_ids:
			weights[region_id] = 1.0
	var remaining_population := maxi(0, target_population)
	var remaining_weight := total_weight
	for index in range(region_ids.size()):
		var region_id: String = str(region_ids[index])
		var region: Dictionary = region_states[region_id]
		var share := remaining_population if index == region_ids.size() - 1 else roundi(float(target_population) * float(weights[region_id]) / total_weight)
		share = clampi(share, 0, remaining_population)
		region["population"] = share
		region["population_source"] = "Оценка по городам" if _number_or(region.get("city_population", 0), 0.0) > 0.0 else "Расчётная оценка"
		region_states[region_id] = region
		remaining_population -= share
		remaining_weight -= float(weights[region_id])

func set_region_tax_rate(region_id: String, value: int) -> void:
	if not region_states.has(region_id):
		return
	var region: Dictionary = region_states[region_id]
	if str(region.get("owner_id", country_state.country_id)) != country_state.country_id:
		return
	var previous_rate := roundi(_number_or(region.get("tax_rate", tax_rate), float(tax_rate)))
	region["tax_rate"] = clampi(value, 5, 35)
	region_states[region_id] = region
	_calculate_budget()
	_add_log("Налоговая ставка региона %s: %d%% → %d%%." % [str(region.get("name", "Регион")), previous_rate, int(region["tax_rate"])])
	state_changed.emit()

func transfer_region_ownership(region_id: String, target_country_id: String, notify: bool = true) -> void:
	if country_state == null or not region_states.has(region_id):
		return
	var region: Dictionary = region_states[region_id]
	var old_owner_id := str(region.get("owner_id", country_state.country_id))
	if old_owner_id == target_country_id:
		return
	var target_name := ""
	if target_country_id == country_state.country_id:
		target_name = country_state.country_name
	else:
		var target_state_value = world_states.get(target_country_id, {})
		if typeof(target_state_value) == TYPE_DICTIONARY:
			target_name = str(target_state_value.get("name", ""))
		if target_name.is_empty():
			for profile_value in country_profiles:
				if typeof(profile_value) == TYPE_DICTIONARY and str(profile_value.get("id", "")) == target_country_id:
					target_name = str(profile_value.get("name", ""))
					break
	if target_name.is_empty():
		return
	var region_population := maxi(0, roundi(_number_or(region.get("population", 0), 0.0)))
	if old_owner_id == country_state.country_id:
		country_state.population = maxi(0, country_state.population - region_population)
	else:
		var old_state_value = world_states.get(old_owner_id, {})
		if typeof(old_state_value) == TYPE_DICTIONARY:
			var old_state: Dictionary = old_state_value
			old_state["population"] = maxi(0, roundi(_number_or(old_state.get("population", 0), 0.0)) - region_population)
			world_states[old_owner_id] = old_state
	if target_country_id == country_state.country_id:
		country_state.population += region_population
	else:
		var target_state_value = world_states.get(target_country_id, {})
		if typeof(target_state_value) == TYPE_DICTIONARY:
			var target_state: Dictionary = target_state_value
			target_state["population"] = roundi(_number_or(target_state.get("population", 0), 0.0)) + region_population
			world_states[target_country_id] = target_state
	region["owner_id"] = target_country_id
	region["owner_name"] = target_name
	region_states[region_id] = region
	_sync_player_world_state()
	_calculate_budget()
	_add_log("Провинция %s перешла под контроль государства: %s." % [str(region.get("name", "Провинция")), target_name])
	if notify:
		state_changed.emit()


func get_region_building_slots(region_id: String) -> int:
	return 3

func get_region_pending_construction_count(region_id: String) -> int:
	var count := 0
	for project in construction_queue:
		if str(project.get("target_type", "")) == "region" and str(project.get("region_id", "")) == region_id:
			count += 1
	return count

func build_in_region(region_id: String, building: Dictionary) -> bool:
	if country_state == null or not region_states.has(region_id):
		return false
	var region: Dictionary = region_states[region_id]
	if str(region.get("owner_id", "")) != country_state.country_id:
		return false
	var building_id := str(building.get("id", ""))
	if building_id == "fortification" or building_id == "barracks":
		_add_log("Этот тип объекта недоступен в гражданской программе строительства.")
		state_changed.emit()
		return false
	var region_buildings: Array = region.get("buildings", [])
	var occupied_slots := region_buildings.size() + get_region_pending_construction_count(region_id)
	if occupied_slots >= get_region_building_slots(region_id):
		_add_log("В регионе %s закончились строительные слоты." % str(region.get("name", "Регион")))
		state_changed.emit()
		return false
	var cost := _number_or(building.get("cost", 0.0), 0.0)
	if cost <= 0.0 or country_state.treasury < cost:
		_add_log("Недостаточно средств для строительства в регионе.")
		state_changed.emit()
		return false
	var entry := {
		"region_id": region_id,
		"region": str(region.get("name", "Регион")),
		"name": str(building.get("name", "Объект")),
		"id": building_id,
		"category": str(building.get("category", "Развитие")),
		"cost": cost,
		"income": _number_or(building.get("income", 0.0), 0.0),
		"upkeep": _number_or(building.get("upkeep", 0.0), 0.0)
	}
	var duration := clampi(roundi(cost / 8.0), 10, 90)
	country_state.treasury -= cost
	construction_queue.append({
		"target_type":"region",
		"region_id":region_id,
		"building":entry,
		"name":str(building.get("name", "Объект")),
		"cost":cost,
		"days_remaining":duration
	})
	_calculate_budget()
	_add_log("Начато строительство в провинции %s: %s. Срок — %d дней." % [str(region.get("name", "Регион")), str(building.get("name", "объект")), duration])
	state_changed.emit()
	return true

func invest_in_region(region_id: String, investment_type: String) -> void:
	if country_state == null or not region_states.has(region_id):
		return
	var region: Dictionary = region_states[region_id]
	var cost := 100.0
	var effect_text := ""
	match investment_type:
		"infrastructure":
			cost = 110.0
			region["infrastructure"] = mini(100, roundi(_number_or(region.get("infrastructure", 40), 40.0)) + 6)
			effect_text = "инфраструктура +6"
		"education":
			cost = 130.0
			region["development"] = mini(100, roundi(_number_or(region.get("development", 40), 40.0)) + 5)
			effect_text = "развитие +5"
		"industry":
			cost = 160.0
			region["industry"] = mini(100, roundi(_number_or(region.get("industry", 40), 40.0)) + 5)
			effect_text = "промышленность +5"
		_:
			return
	if country_state.treasury < cost:
		_add_log("Недостаточно средств для инвестиций в регион %s." % str(region.get("name", "")))
		state_changed.emit()
		return
	country_state.treasury -= cost
	region["investments"] = roundi(_number_or(region.get("investments", 0), 0.0)) + 1
	region_states[region_id] = region
	match investment_type:
		"infrastructure":
			country_state.infrastructure = mini(100, country_state.infrastructure + 1)
		"education":
			country_state.development = mini(100, country_state.development + 1)
			government_trust = mini(100, government_trust + 1)
		"industry":
			country_state.industry = mini(100, country_state.industry + 1)
	_calculate_budget()
	_add_log("Инвестиции в регион %s: %s." % [str(region.get("name", "")), effect_text])
	state_changed.emit()

func set_government_name(name: String) -> void:
	var cleaned_name := name.strip_edges()
	if cleaned_name.is_empty():
		return
	government_name = cleaned_name
	_add_log("Сформировано правительство: %s." % government_name)
	state_changed.emit()

func appoint_foreign_leader(country_id: String, name: String) -> void:
	var cleaned_name := name.strip_edges()
	if cleaned_name.is_empty():
		return
	for relation in relations:
		if str(relation.get("id", "")) == country_id:
			relation["leader_name"] = cleaned_name
			relation["head_of_state"] = cleaned_name
			_add_log("В игровой кампании назначен руководитель государства: %s." % str(relation.get("name", "")))
			state_changed.emit()
			return

func set_tax_rate(value: int) -> void:
	tax_rate = clampi(value, 5, 35)
	_calculate_budget()
	if tax_rate >= 27:
		happiness = maxi(0, happiness - 2)
		government_trust = maxi(0, government_trust - 1)
	elif tax_rate <= 10:
		happiness = mini(100, happiness + 1)
	_calculate_budget()
	_add_log("Налоговая ставка установлена на уровне %d%%." % tax_rate)
	state_changed.emit()

func apply_policy(policy: String) -> void:
	political_course = policy
	policy_expense_modifier = 0.0
	match policy:
		"Социальные инвестиции":
			happiness = mini(100, happiness + 4)
			government_trust = mini(100, government_trust + 3)
			policy_expense_modifier = 8.0
		"Экономический рост":
			country_state.industry = mini(100, country_state.industry + 3)
			country_state.development = mini(100, country_state.development + 2)
		"Инфраструктурное развитие":
			country_state.infrastructure = mini(100, country_state.infrastructure + 4)
			policy_expense_modifier = 5.0
		"Финансовая экономия":
			policy_expense_modifier = -8.0
			happiness = maxi(0, happiness - 1)
	_calculate_budget()
	_add_log("Правительство выбрало курс: %s." % policy)
	state_changed.emit()

func get_city_building_slots(city_name: String) -> int:
	return 3

func get_city_pending_construction_count(city_name: String) -> int:
	var count := 0
	for project in construction_queue:
		if str(project.get("target_type", "city")) == "city" and str(project.get("city", "")) == city_name:
			count += 1
	return count

func build_in_city(city_name: String, building: Dictionary) -> bool:
	if country_state == null:
		return false
	var existing: Array = city_buildings.get(city_name, [])
	var occupied_slots := existing.size() + get_city_pending_construction_count(city_name)
	if occupied_slots >= get_city_building_slots(city_name):
		_add_log("В городе %s закончились строительные слоты (%d/%d)." % [city_name, occupied_slots, get_city_building_slots(city_name)])
		state_changed.emit()
		return false
	var cost: float = _number_or(building.get("cost", 0.0), 0.0)
	if cost <= 0.0 or country_state.treasury < cost:
		_add_log("Недостаточно средств для строительства: %s." % str(building.get("name", "объект")))
		state_changed.emit()
		return false
	country_state.treasury -= cost
	var duration := clampi(roundi(cost / 8.0), 10, 90)
	var entry := {
		"city": city_name,
		"name": str(building.get("name", "Объект")),
		"category": str(building.get("category", "Городское развитие")),
		"cost": cost,
		"income": _number_or(building.get("income", 0.0), 0.0),
		"upkeep": _number_or(building.get("upkeep", 0.0), 0.0),
		"id": str(building.get("id", ""))
	}
	construction_queue.append({"target_type":"city","city":city_name,"building":entry,"name":str(building.get("name", "Объект")),"cost":cost,"days_remaining":duration})
	_calculate_budget()
	_add_log("Начато строительство в %s: %s. Срок — %d игровых дней." % [city_name, str(building.get("name", "объект")), duration])
	state_changed.emit()
	return true



func get_conflict_for_country(country_id: String) -> Dictionary:
	for conflict in conflicts:
		if str(conflict.get("country_id", "")) == country_id and str(conflict.get("status", "")) == "active":
			return conflict
	return {}

func declare_conflict(country_id: String) -> void:
	if country_state == null:
		return
	if not get_conflict_for_country(country_id).is_empty():
		_add_log("С этим государством уже идёт конфликт.")
		state_changed.emit()
		return
	var relation_index := -1
	for index in range(relations.size()):
		if str(relations[index].get("id", "")) == country_id:
			relation_index = index
			break
	if relation_index < 0:
		return
	var total_soldiers := 0
	for army in armies:
		total_soldiers += roundi(_number_or(army.get("soldiers", 0), 0.0))
	if total_soldiers < 1000:
		_add_log("Для начала конфликта требуется хотя бы одна сформированная армия.")
		state_changed.emit()
		return
	var relation: Dictionary = relations[relation_index]
	var opponent_state := get_world_state_for_map_name(str(relation.get("map_name", "")))
	var opponent_economy := _number_or(opponent_state.get("economy_index", 45.0), 45.0)
	var opponent_stability := _number_or(opponent_state.get("stability", 50.0), 50.0)
	var opponent_population := minf(100.0, _number_or(opponent_state.get("population", 0), 0.0) / 1000000.0)
	var our_strength := float(total_soldiers) / 1000.0 * 2.0 + float(country_state.development) * 0.5 + float(country_state.stability) * 0.2
	var opponent_army_size := _number_or(opponent_state.get("army_size", 1000), 1000.0)
	var opponent_strength := opponent_army_size / 1000.0 * 1.8 + opponent_economy * 0.25 + opponent_stability * 0.2 + opponent_population * 0.1
	conflicts.append({
		"country_id": country_id,
		"country_name": str(relation.get("name", "Государство")),
		"status": "active",
		"score": 0.0,
		"our_strength": our_strength,
		"opponent_strength": opponent_strength,
		"days": 0,
		"next_capture_threshold": 25,
		"captured_provinces": []
	})
	relation["relation"] = maxi(0, roundi(_number_or(relation.get("relation", 50), 50.0)) - 25)
	relation["last_action"] = "Государственный конфликт"
	relations[relation_index] = relation
	_add_log("Начался абстрактный государственный конфликт с %s. Итог зависит от силы армий и устойчивости стран." % str(relation.get("name", "государством")))
	state_changed.emit()

func _process_conflicts() -> void:
	for index in range(conflicts.size()):
		var conflict: Dictionary = conflicts[index]
		if str(conflict.get("status", "")) != "active":
			continue
		var total_soldiers := 0
		for army in armies:
			total_soldiers += roundi(_number_or(army.get("soldiers", 0), 0.0))
		var our_strength := float(total_soldiers) / 1000.0 * 2.0 + float(country_state.development) * 0.5 + float(country_state.stability) * 0.2
		var opponent_strength := maxf(1.0, _number_or(conflict.get("opponent_strength", 50.0), 50.0))
		var score := _number_or(conflict.get("score", 0.0), 0.0)
		score = clampf(score + (our_strength - opponent_strength) / maxf(10.0, opponent_strength) * 8.0, -100.0, 100.0)
		conflict["score"] = score
		conflict["our_strength"] = our_strength
		conflict["days"] = roundi(_number_or(conflict.get("days", 0), 0.0)) + 5
		var threshold := _number_or(conflict.get("next_capture_threshold", 25), 25.0)
		var target_id := str(conflict.get("country_id", ""))
		if score >= threshold:
			if _capture_conflict_province(conflict, target_id, country_state.country_id):
				conflict["next_capture_threshold"] = threshold + 25.0
		elif score <= -threshold:
			if _capture_conflict_province(conflict, country_state.country_id, target_id):
				conflict["next_capture_threshold"] = threshold + 25.0
		conflicts[index] = conflict
		if score >= 100.0 or score <= -100.0:
			_finish_conflict(index, true)
	_calculate_budget()

func _capture_conflict_province(conflict: Dictionary, previous_owner_id: String, new_owner_id: String) -> bool:
	var candidates: Array[String] = []
	for region_id_value in region_states.keys():
		var region_id := str(region_id_value)
		var region: Dictionary = region_states[region_id]
		var owner_id := str(region.get("owner_id", ""))
		var province_of := str(region.get("province_of", region.get("original_owner_id", owner_id)))
		if owner_id == previous_owner_id and province_of == previous_owner_id:
			candidates.append(region_id)
	if candidates.is_empty():
		return false
	candidates.sort()
	var selector := posmod(absi(hash(str(conflict.get("country_id", "")) + str(conflict.get("days", 0)))), candidates.size())
	var selected_id := candidates[selector]
	var selected_region: Dictionary = region_states[selected_id]
	var previous_name := str(selected_region.get("owner_name", "Государство"))
	transfer_region_ownership(selected_id, new_owner_id, false)
	var captured: Array = conflict.get("captured_provinces", [])
	captured.append({
		"id": selected_id,
		"name": str(selected_region.get("name", "Провинция")),
		"previous_owner": previous_owner_id,
		"new_owner": new_owner_id
	})
	conflict["captured_provinces"] = captured
	_add_log("Изменился контроль над провинцией %s: %s." % [str(selected_region.get("name", "Провинция")), previous_name])
	return true

func propose_peace(country_id: String) -> void:
	for index in range(conflicts.size()):
		var conflict: Dictionary = conflicts[index]
		if str(conflict.get("country_id", "")) != country_id or str(conflict.get("status", "")) != "active":
			continue
		var relation_score := 50
		for relation in relations:
			if str(relation.get("id", "")) == country_id:
				relation_score = roundi(_number_or(relation.get("relation", 50), 50.0))
				break
		var score := _number_or(conflict.get("score", 0.0), 0.0)
		var acceptance := clampi(roundi(50.0 + score * 0.45 + float(relation_score - 50) * 0.2), 5, 95)
		var roll := posmod(absi(hash(country_id + "peace" + str(current_turn))), 100)
		if roll < acceptance:
			_finish_conflict(index, true)
		else:
			_add_log("%s отклонило предложение о мире. Переговоры можно повторить позже." % str(conflict.get("country_name", "Государство")))
			state_changed.emit()
		return

func _finish_conflict(index: int, treaty_signed: bool) -> void:
	if index < 0 or index >= conflicts.size():
		return
	var conflict: Dictionary = conflicts[index]
	conflict["status"] = "peace"
	conflict["peace_day"] = current_day
	conflict["peace_month"] = current_month
	conflict["peace_year"] = current_year
	conflicts[index] = conflict
	var country_id := str(conflict.get("country_id", ""))
	for relation in relations:
		if str(relation.get("id", "")) == country_id:
			relation["relation"] = mini(100, roundi(_number_or(relation.get("relation", 50), 50.0)) + 18)
			relation["last_action"] = "Мирный договор"
			break
	if treaty_signed:
		var captured: Array = conflict.get("captured_provinces", [])
		_add_log("Подписан мирный договор с %s. Изменение контроля закреплено: %d провинций." % [str(conflict.get("country_name", "государством")), captured.size()])
	state_changed.emit()

func get_city_garrison(city_name: String) -> int:
	var total := 0
	for army in armies:
		if str(army.get("location", "")) == city_name and str(army.get("destination", "")).is_empty():
			total += roundi(_number_or(army.get("soldiers", 0), 0.0))
	return total

func get_city_defense(city_name: String) -> int:
	var garrison := get_city_garrison(city_name)
	var fortifications := 0
	for building in city_buildings.get(city_name, []):
		if str(building.get("id", "")) == "fortification":
			fortifications += 1
	return clampi(roundi(float(garrison) / 1000.0 * 2.0) + fortifications * 15, 0, 100)

func recruit_army(city_name: String, soldiers: int) -> bool:
	if country_state == null:
		return false
	var count := clampi(soldiers, 1000, 100000)
	count = int(ceil(float(count) / 1000.0)) * 1000
	var cost := float(count) / 1000.0 * 25.0
	var city_building_list: Array = city_buildings.get(city_name, [])
	for city_building in city_building_list:
		if str(city_building.get("id", "")) == "barracks":
			cost *= 0.85
	if country_state.treasury < cost:
		_add_log("Недостаточно средств для формирования армии.")
		state_changed.emit()
		return false
	country_state.treasury -= cost
	var army_name := "Армия %d" % next_army_id
	armies.append({
		"id": next_army_id,
		"name": army_name,
		"location": city_name,
		"destination": "",
		"soldiers": count,
		"morale": 70,
		"movement_days": 0
	})
	next_army_id += 1
	_calculate_budget()
	_add_log("%s сформирована в городе %s: %s военнослужащих." % [army_name, city_name, str(count)])
	state_changed.emit()
	return true

func move_army(army_id: int, destination: String) -> void:
	for army in armies:
		if int(army.get("id", -1)) != army_id:
			continue
		if destination.is_empty() or destination == str(army.get("location", "")):
			return
		army["destination"] = destination
		army["movement_days"] = 3
		_add_log("%s начала передислокацию: %s → %s (3 дня)." % [str(army.get("name", "Армия")), str(army.get("location", "")), destination])
		state_changed.emit()
		return

func disband_army(army_id: int) -> void:
	for index in range(armies.size()):
		if int(armies[index].get("id", -1)) == army_id:
			var army_name := str(armies[index].get("name", "Армия"))
			armies.remove_at(index)
			_calculate_budget()
			_add_log("Расформирована %s." % army_name)
			state_changed.emit()
			return

func establish_trade(country_id: String) -> void:
	for relation in relations:
		if str(relation.get("id", "")) != country_id:
			continue
		if bool(relation.get("trade", false)):
			_add_log("Торговое соглашение уже действует.")
			state_changed.emit()
			return
		if bool(relation.get("trade_offer", false)):
			relation["trade_offer"] = false
			relation["trade"] = true
			relation["relation"] = mini(100, roundi(_number_or(relation.get("relation", 50), 50.0)) + 8)
			relation["last_action"] = "Принято входящее торговое предложение"
			var foreign_state := get_world_state_for_map_name(str(relation.get("map_name", "")))
			var foreign_economy := _number_or(foreign_state.get("economy_index", 40.0), 40.0)
			var local_economy := float(country_state.industry) * 0.45 + float(country_state.development) * 0.55
			relation["trade_volume"] = clampf(2.0 + minf(foreign_economy, local_economy) * 0.10, 2.0, 14.0)
			relation["tariff_percent"] = 5
			_add_log("Принято торговое предложение государства %s. Расчётный объём торговли: %.1f млн/мес." % [str(relation.get("name", "страны")), float(relation["trade_volume"])])
		else:
			var score := roundi(_number_or(relation.get("relation", 50), 50.0))
			var acceptance := clampi(score + (12 if bool(relation.get("is_neighbor", false)) else 0) + int(country_state.development / 10) - 35, 5, 90)
			var roll := posmod(absi(hash(country_id + str(current_turn) + str(current_year))), 100)
			if roll < acceptance:
				relation["trade"] = true
				relation["relation"] = mini(100, score + 8)
				relation["last_action"] = "Торговое соглашение"
				var foreign_state := get_world_state_for_map_name(str(relation.get("map_name", "")))
				var foreign_economy := _number_or(foreign_state.get("economy_index", 40.0), 40.0)
				var local_economy := float(country_state.industry) * 0.45 + float(country_state.development) * 0.55
				var proximity_bonus := 2.0 if bool(relation.get("is_neighbor", false)) else 0.0
				relation["trade_volume"] = clampf(2.0 + minf(foreign_economy, local_economy) * 0.10 + proximity_bonus, 2.0, 16.0)
				relation["tariff_percent"] = 5
				_add_log("%s приняла торговое соглашение. Расчётный объём: %.1f млн/мес." % [str(relation.get("name", "Страна")), float(relation["trade_volume"])])
			else:
				relation["relation"] = maxi(0, score - 2)
				relation["last_action"] = "Отклонено торговое предложение"
				_add_log("%s отклонила торговое предложение." % str(relation.get("name", "Страна")))
		_calculate_budget()
		state_changed.emit()
		return

func sign_non_aggression(country_id: String) -> void:
	for relation in relations:
		if str(relation.get("id", "")) != country_id:
			continue
		if bool(relation.get("non_aggression", false)):
			_add_log("Пакт о ненападении уже действует.")
			state_changed.emit()
			return
		var score := roundi(_number_or(relation.get("relation", 50), 50.0))
		var acceptance := clampi(score - 35, 5, 80)
		var roll := posmod(absi(hash(country_id + "nap" + str(current_turn))), 100)
		if roll < acceptance:
			relation["non_aggression"] = true
			relation["relation"] = mini(100, score + 5)
			relation["last_action"] = "Пакт о ненападении"
			_add_log("Подписан пакт о ненападении с %s." % str(relation.get("name", "государством")))
		else:
			relation["relation"] = maxi(0, score - 1)
			_add_log("%s отказалась от пакта о ненападении." % str(relation.get("name", "Страна")))
		state_changed.emit()
		return

func form_alliance(country_id: String) -> void:
	for relation in relations:
		if str(relation.get("id", "")) != country_id:
			continue
		if not bool(relation.get("trade", false)) or not bool(relation.get("non_aggression", false)):
			_add_log("Для союза сначала нужны торговое соглашение и пакт о ненападении.")
			state_changed.emit()
			return
		if bool(relation.get("alliance", false)):
			_add_log("Союз уже создан.")
			state_changed.emit()
			return
		var score := roundi(_number_or(relation.get("relation", 50), 50.0))
		var acceptance := clampi(score - 45, 5, 75)
		var roll := posmod(absi(hash(country_id + "alliance" + str(current_turn))), 100)
		if roll < acceptance:
			relation["alliance"] = true
			relation["relation"] = mini(100, score + 10)
			relation["last_action"] = "Экономическое партнёрство"
			relation["trade_volume"] = minf(25.0, _number_or(relation.get("trade_volume", 0.0), 0.0) + 4.0)
			_add_log("Создано экономическое партнёрство с %s: расширены торговые связи и совместные программы." % str(relation.get("name", "государством")))
		else:
			relation["relation"] = maxi(0, score - 2)
			_add_log("%s пока не готова к союзу." % str(relation.get("name", "Страна")))
		state_changed.emit()
		return

func _process_foreign_turn() -> void:
	for relation in relations:
		var score := roundi(_number_or(relation.get("relation", 50), 50.0))
		var neighbor := bool(relation.get("is_neighbor", false))
		if bool(relation.get("trade", false)):
			score = mini(100, score + 1)
		elif score > 25:
			score = maxi(0, score - (1 if current_turn % 4 == 0 else 0))
		if bool(relation.get("alliance", false)):
			score = mini(100, score + 1)
		relation["relation"] = clampi(score, 0, 100)
		if not bool(relation.get("trade", false)) and score >= 72:
			var chance := posmod(absi(hash(str(relation.get("id", "")) + "offer" + str(current_turn))), 100)
			if chance < (8 if neighbor else 3) and not bool(relation.get("trade_offer", false)):
				relation["trade_offer"] = true
				relation["last_action"] = "Входящее торговое предложение"
				_add_log("%s направила торговое предложение. Решение за вами." % str(relation.get("name", "Страна")))
	_calculate_budget()

func set_trade_tariff(country_id: String, value: int) -> void:
	for index in range(relations.size()):
		var relation: Dictionary = relations[index]
		if str(relation.get("id", "")) != country_id or not bool(relation.get("trade", false)):
			continue
		relation["tariff_percent"] = clampi(value, 0, 30)
		relations[index] = relation
		_calculate_budget()
		_add_log("Торговая пошлина с %s установлена на уровне %d%%." % [str(relation.get("name", "партнёром")), int(relation["tariff_percent"])])
		state_changed.emit()
		return

func send_reconstruction_aid(country_id: String, amount: float) -> void:
	var aid_amount := clampf(amount, 10.0, 200.0)
	if country_state == null or country_state.treasury < aid_amount:
		_add_log("Недостаточно средств для программы восстановления.")
		state_changed.emit()
		return
	for index in range(relations.size()):
		var relation: Dictionary = relations[index]
		if str(relation.get("id", "")) != country_id:
			continue
		country_state.treasury -= aid_amount
		relation["relation"] = mini(100, roundi(_number_or(relation.get("relation", 50), 50.0)) + 5)
		relation["last_action"] = "Гражданская помощь и восстановление"
		var foreign_state: Variant = world_states.get(country_id, {})
		if typeof(foreign_state) == TYPE_DICTIONARY:
			foreign_state["stability"] = mini(100, roundi(_number_or(foreign_state.get("stability", 50), 50.0)) + 2)
			foreign_state["happiness"] = mini(100, roundi(_number_or(foreign_state.get("happiness", 55), 55.0)) + 3)
			foreign_state["treasury"] = _number_or(foreign_state.get("treasury", 0.0), 0.0) + aid_amount * 0.7
			world_states[country_id] = foreign_state
		relations[index] = relation
		_add_log("Направлена гражданская помощь на восстановление %s: %.0f млн." % [str(relation.get("name", "государства")), aid_amount])
		state_changed.emit()
		return

func send_humanitarian_aid(neighbor_id: String) -> void:
	if country_state == null or country_state.treasury < 50.0:
		_add_log("Недостаточно средств для гуманитарной помощи.")
		state_changed.emit()
		return
	for relation in relations:
		if str(relation.get("id", "")) == neighbor_id:
			country_state.treasury -= 50.0
			relation["relation"] = mini(100, roundi(_number_or(relation.get("relation", 50), 50.0)) + 12)
			government_trust = mini(100, government_trust + 1)
			_add_log("Гуманитарная помощь отправлена: %s." % str(relation.get("name", "сосед")))
			state_changed.emit()
			return

func start_research(technology_id: String) -> void:
	if not active_research.is_empty():
		_add_log("Сначала завершите текущее исследование.")
		state_changed.emit()
		return
	for technology in technologies:
		if str(technology.get("id", "")) == technology_id and not completed_research.has(technology_id):
			var cost: float = _number_or(technology.get("cost", 0), 0.0)
			if country_state.treasury < cost:
				_add_log("Недостаточно средств для исследования.")
				state_changed.emit()
				return
			country_state.treasury -= cost
			active_research = technology_id
			research_progress = 0
			_add_log("Начато исследование: %s." % str(technology.get("name", "")))
			state_changed.emit()
			return

	# Compatibility entry point: one strategic turn represents one calendar month.
func advance_day() -> void:
	advance_turn()

func advance_turn() -> void:
	if country_state == null or campaign_state.is_empty():
		return
	if not str(campaign_state.get("outcome", "")).is_empty():
		return
	Historical4X.advance_month()
	campaign_state = Historical4X.state
	current_turn = int(campaign_state.get("turn", current_turn + 1))
	current_year = int(campaign_state.get("year", current_year))
	current_month = int(campaign_state.get("month", current_month))
	current_day = 1
	days_elapsed = (current_turn - 1) * 30
	_sync_legacy_snapshot_from_campaign()
	_add_log("Завершён стратегический ход: %02d.%04d." % [current_month, current_year])
	state_changed.emit()

# Compatibility alias; all time progression goes through advance_turn().
func advance_month() -> void:
	advance_turn()

func _sync_legacy_snapshot_from_campaign() -> void:
	if country_state == null or campaign_state.is_empty():
		return
	var resources: Dictionary = campaign_state.get("resources", {})
	country_state.treasury = float(resources.get("gold", country_state.treasury))
	var population_millions := float(campaign_state.get("population", 0.0))
	if population_millions > 0.0:
		country_state.population = roundi(population_millions * 1000000.0)
	country_state.stability = clampi(int(campaign_state.get("stability", country_state.stability)) * 20 + 50, 0, 100)
	happiness = clampi(int(campaign_state.get("happiness", happiness)), 0, 100)
	government_trust = clampi(int(campaign_state.get("government_trust", government_trust)), 0, 100)
	_calculate_budget()

func _process_domestic_events() -> void:
	# A small, deterministic event system keeps each campaign reproducible.
	var event_roll := posmod(absi(hash(str(country_state.country_id) + str(current_year) + str(current_month))), 100)
	if event_roll >= 18:
		return
	match event_roll % 4:
		0:
			country_state.agriculture = mini(100, country_state.agriculture + 1)
			happiness = mini(100, happiness + 2)
			_add_log("Хороший урожай укрепил продовольственную безопасность.")
		1:
			country_state.industry = mini(100, country_state.industry + 1)
			country_state.apply_gdp_growth(0.08)
			_add_log("Частные инвестиции поддержали промышленность и экономический рост.")
		2:
			if happiness < 55:
				country_state.change_stability(-2)
				government_trust = maxi(0, government_trust - 2)
				_add_log("Общественное недовольство снизило стабильность и доверие.")
			else:
				happiness = mini(100, happiness + 1)
				_add_log("Общественная программа немного повысила уровень удовлетворённости.")
		3:
			country_state.development = mini(100, country_state.development + 1)
			government_trust = mini(100, government_trust + 1)
			_add_log("Образовательная инициатива улучшила человеческий капитал.")

func _complete_research() -> void:
	for technology in technologies:
		if str(technology.get("id", "")) == active_research:
			completed_research.append(active_research)
			match active_research:
				"agriculture":
					country_state.agriculture = mini(100, country_state.agriculture + 5)
				"education":
					country_state.development = mini(100, country_state.development + 4)
					government_trust = mini(100, government_trust + 2)
				"industry":
					country_state.industry = mini(100, country_state.industry + 6)
				"energy":
					country_state.infrastructure = mini(100, country_state.infrastructure + 4)
			_add_log("Исследование завершено: %s." % str(technology.get("name", "")))
			break
	active_research = ""
	research_progress = 0


func list_scenarios() -> Array[String]:
	var result: Array[String] = []
	var root := DirAccess.open("user://")
	if root == null:
		return result
	root.make_dir_recursive("scenarios")
	var directory := DirAccess.open("user://scenarios")
	if directory == null:
		return result
	directory.list_dir_begin()
	var file_name := directory.get_next()
	while not file_name.is_empty():
		if not directory.current_is_dir() and file_name.ends_with(".json"):
			result.append(file_name)
		file_name = directory.get_next()
	directory.list_dir_end()
	result.sort()
	return result

func save_scenario(name: String, year: int, month: int, day: int) -> bool:
	if country_state == null:
		return false
	var scenario_name := name.strip_edges()
	if scenario_name.is_empty():
		return false
	var safe_name := scenario_name.replace("/", "_").replace("\\", "_").replace(":", "_").replace("*", "_").replace("?", "_").replace("\"", "_").replace("<", "_").replace(">", "_").replace("|", "_").replace(" ", "_")
	if safe_name.is_empty():
		return false
	current_year = clampi(year, 1, 9999)
	current_month = clampi(month, 1, 12)
	current_day = clampi(day, 1, 30)
	_add_log("Сценарий сохранён: %s." % scenario_name)
	save_game()
	var payload_file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if payload_file == null:
		return false
	var payload = JSON.parse_string(payload_file.get_as_text())
	if typeof(payload) != TYPE_DICTIONARY:
		return false
	payload["scenario_name"] = scenario_name
	payload["scenario_date"] = "%04d-%02d-%02d" % [current_year, current_month, current_day]
	var root := DirAccess.open("user://")
	if root == null:
		return false
	root.make_dir_recursive("scenarios")
	var output := FileAccess.open("user://scenarios/%s.json" % safe_name, FileAccess.WRITE)
	if output == null:
		return false
	output.store_string(JSON.stringify(payload))
	state_changed.emit()
	return true

func load_scenario(file_name: String) -> bool:
	if file_name.contains("/") or file_name.contains("\\") or not file_name.ends_with(".json"):
		return false
	var path := "user://scenarios/" + file_name
	if not FileAccess.file_exists(path):
		return false
	var input := FileAccess.open(path, FileAccess.READ)
	if input == null:
		return false
	var content := input.get_as_text()
	var payload = JSON.parse_string(content)
	if typeof(payload) != TYPE_DICTIONARY or not payload.has("country_state"):
		return false
	var output := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if output == null:
		return false
	output.store_string(content)
	return load_game()

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func save_game() -> bool:
	if country_state == null:
		return false
	var payload := {
		"version": 3,
		"campaign_state": campaign_state.duplicate(true),
		"country_profile": country_profile.duplicate(true),
		"country_profiles": country_profiles.duplicate(true),
		"country_state": country_state.to_dictionary(),
		"current_turn": current_turn,
		"current_year": current_year,
		"current_month": current_month,
		"current_day": current_day,
		"days_elapsed": days_elapsed,
		"armies": armies,
		"next_army_id": next_army_id,
		"conflicts": conflicts,
		"world_diplomacy": world_diplomacy,
		"world_conflicts": world_conflicts,
		"tax_rate": tax_rate,
		"happiness": happiness,
		"government_trust": government_trust,
		"president_name": president_name,
		"head_of_state_title": head_of_state_title,
		"head_of_government_name": head_of_government_name,
		"head_of_government_title": head_of_government_title,
		"government_name": government_name,
		"political_course": political_course,
		"monthly_income": monthly_income,
		"monthly_expenses": monthly_expenses,
		"public_debt": public_debt,
		"budget_breakdown": budget_breakdown,
		"education_budget": education_budget,
		"healthcare_budget": healthcare_budget,
		"infrastructure_budget": infrastructure_budget,
		"defense_budget": defense_budget,
		"construction_queue": construction_queue,
		"trade_bonus": trade_bonus,
		"policy_expense_modifier": policy_expense_modifier,
		"buildings": buildings,
		"city_buildings": city_buildings,
		"relations": relations,
		"world_states": world_states,
		"region_states": region_states,
		"region_country_id": region_country_id,
		"active_research": active_research,
		"research_progress": research_progress,
		"completed_research": completed_research,
		"technologies": technologies,
		"event_log": event_log
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Не удалось создать файл сохранения.")
		return false
	file.store_string(JSON.stringify(payload))
	return true

func load_game() -> bool:
	if not has_save():
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return false
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	parsed = SAVE_MIGRATOR.migrate(parsed)
	var saved_profile = parsed.get("country_profile", {})
	var saved_state = parsed.get("country_state", {})
	if typeof(saved_profile) != TYPE_DICTIONARY or typeof(saved_state) != TYPE_DICTIONARY:
		return false
	country_profile = saved_profile.duplicate(true)
	var saved_profiles = parsed.get("country_profiles", [])
	country_profiles = saved_profiles.duplicate(true) if typeof(saved_profiles) == TYPE_ARRAY else []
	country_state = COUNTRY_STATE_MODEL.from_profile(country_profile)
	country_state.country_id = str(saved_state.get("id", country_state.country_id))
	country_state.country_name = str(saved_state.get("name", country_state.country_name))
	country_state.population = roundi(_number_or(saved_state.get("population", null), country_state.population))
	country_state.area_km2 = _number_or(saved_state.get("area_km2", null), country_state.area_km2)
	country_state.gdp_usd = _number_or(saved_state.get("gdp_usd", null), country_state.gdp_usd)
	country_state.gdp_year = roundi(_number_or(saved_state.get("gdp_year", null), country_state.gdp_year))
	country_state.unemployment_percent = _number_or(saved_state.get("unemployment_percent", null), country_state.unemployment_percent)
	country_state.stability = roundi(_number_or(saved_state.get("stability", null), country_state.stability))
	country_state.development = roundi(_number_or(saved_state.get("development", null), country_state.development))
	country_state.industry = roundi(_number_or(saved_state.get("industry", null), country_state.industry))
	country_state.agriculture = roundi(_number_or(saved_state.get("agriculture", null), country_state.agriculture))
	country_state.infrastructure = roundi(_number_or(saved_state.get("infrastructure", null), country_state.infrastructure))
	country_state.treasury = _number_or(saved_state.get("treasury", null), country_state.treasury)
	var saved_resources = saved_state.get("resources", [])
	country_state.resources = saved_resources.duplicate(true) if typeof(saved_resources) == TYPE_ARRAY else []
	current_turn = roundi(_number_or(parsed.get("current_turn", 1), 1.0))
	current_year = roundi(_number_or(parsed.get("current_year", 1936), 1936.0))
	current_month = clampi(roundi(_number_or(parsed.get("current_month", 1), 1.0)), 1, 12)
	current_day = clampi(roundi(_number_or(parsed.get("current_day", 1), 1.0)), 1, 30)
	days_elapsed = maxi(0, roundi(_number_or(parsed.get("days_elapsed", 0), 0.0)))
	next_army_id = maxi(1, roundi(_number_or(parsed.get("next_army_id", 1), 1.0)))
	armies.clear()
	for army_value in parsed.get("armies", []):
		if typeof(army_value) == TYPE_DICTIONARY:
			armies.append(army_value.duplicate(true))
	conflicts.clear()
	for conflict_value in parsed.get("conflicts", []):
		if typeof(conflict_value) == TYPE_DICTIONARY:
			conflicts.append(conflict_value.duplicate(true))
	var saved_world_diplomacy = parsed.get("world_diplomacy", {})
	world_diplomacy = saved_world_diplomacy.duplicate(true) if typeof(saved_world_diplomacy) == TYPE_DICTIONARY else {}
	world_conflicts.clear()
	for world_conflict_value in parsed.get("world_conflicts", []):
		if typeof(world_conflict_value) == TYPE_DICTIONARY:
			world_conflicts.append(world_conflict_value.duplicate(true))
	tax_rate = clampi(roundi(_number_or(parsed.get("tax_rate", 15), 15.0)), 5, 35)
	happiness = clampi(roundi(_number_or(parsed.get("happiness", 62), 62.0)), 0, 100)
	government_trust = clampi(roundi(_number_or(parsed.get("government_trust", 55), 55.0)), 0, 100)
	president_name = str(parsed.get("president_name", "Нет данных в справочной базе"))
	head_of_state_title = str(parsed.get("head_of_state_title", "Глава государства"))
	head_of_government_name = str(parsed.get("head_of_government_name", ""))
	head_of_government_title = str(parsed.get("head_of_government_title", "Глава правительства"))
	if president_name == "Глава государства не назначен":
		_apply_profile_leaders(country_state.country_id)
	government_name = str(parsed.get("government_name", "Национальное правительство"))
	political_course = str(parsed.get("political_course", "Сбалансированное развитие"))
	monthly_income = _number_or(parsed.get("monthly_income", 0), 0.0)
	monthly_expenses = _number_or(parsed.get("monthly_expenses", 0), 0.0)
	public_debt = maxf(0.0, _number_or(parsed.get("public_debt", 0.0), 0.0))
	var saved_budget = parsed.get("budget_breakdown", {})
	budget_breakdown = saved_budget.duplicate(true) if typeof(saved_budget) == TYPE_DICTIONARY else {}
	education_budget = clampi(roundi(_number_or(parsed.get("education_budget", 12), 12.0)), 1, 40)
	healthcare_budget = clampi(roundi(_number_or(parsed.get("healthcare_budget", 12), 12.0)), 1, 40)
	infrastructure_budget = clampi(roundi(_number_or(parsed.get("infrastructure_budget", 10), 10.0)), 1, 40)
	defense_budget = clampi(roundi(_number_or(parsed.get("defense_budget", 14), 14.0)), 1, 40)
	construction_queue.clear()
	for item in parsed.get("construction_queue", []):
		if typeof(item) == TYPE_DICTIONARY:
			construction_queue.append(item.duplicate(true))
	trade_bonus = _number_or(parsed.get("trade_bonus", 0), 0.0)
	policy_expense_modifier = _number_or(parsed.get("policy_expense_modifier", 0), 0.0)
	buildings.clear()
	for item in parsed.get("buildings", []):
		if typeof(item) == TYPE_DICTIONARY:
			buildings.append(item.duplicate(true))
	var saved_city_buildings = parsed.get("city_buildings", {})
	city_buildings = saved_city_buildings.duplicate(true) if typeof(saved_city_buildings) == TYPE_DICTIONARY else {}
	relations.clear()
	for item in parsed.get("relations", []):
		if typeof(item) == TYPE_DICTIONARY:
			relations.append(item.duplicate(true))
	var saved_world_states = parsed.get("world_states", {})
	world_states = saved_world_states.duplicate(true) if typeof(saved_world_states) == TYPE_DICTIONARY else {}
	if world_diplomacy.is_empty():
		_build_world_diplomacy()
	var saved_regions = parsed.get("region_states", {})
	region_states = saved_regions.duplicate(true) if typeof(saved_regions) == TYPE_DICTIONARY else {}
	region_country_id = str(parsed.get("region_country_id", country_state.country_id))
	# Migrate province keys from older saves to the country-prefixed global format.
	var migrated_regions: Dictionary = {}
	var own_iso3 := str(country_profile.get("iso3", ""))
	var own_map_name := str(country_profile.get("map_name", country_state.country_name))
	for saved_region_key in region_states.keys():
		var saved_region: Dictionary = region_states[saved_region_key]
		var migrated_id := str(saved_region_key)
		if not migrated_id.contains("::") and not own_iso3.is_empty():
			migrated_id = own_iso3 + "::" + migrated_id
		saved_region["id"] = migrated_id
		saved_region["province_of"] = str(saved_region.get("province_of", saved_region.get("original_owner_id", country_state.country_id)))
		saved_region["original_owner_id"] = str(saved_region.get("original_owner_id", saved_region["province_of"]))
		saved_region["map_country"] = str(saved_region.get("map_country", own_map_name))
		migrated_regions[migrated_id] = saved_region
	region_states = migrated_regions
	if world_states.is_empty():
		_build_world_states()
	else:
		_sync_player_world_state()
	active_research = str(parsed.get("active_research", ""))
	research_progress = clampi(roundi(_number_or(parsed.get("research_progress", 0), 0.0)), 0, 100)
	completed_research.clear()
	for item in parsed.get("completed_research", []):
		completed_research.append(str(item))
	technologies.clear()
	for item in parsed.get("technologies", []):
		if typeof(item) == TYPE_DICTIONARY:
			technologies.append(item.duplicate(true))
	event_log.clear()
	for item in parsed.get("event_log", []):
		event_log.append(str(item))
	_calculate_budget()
	var saved_campaign = parsed.get("campaign_state", {})
	if typeof(saved_campaign) == TYPE_DICTIONARY and not saved_campaign.is_empty():
		Historical4X.from_dictionary({"initialized": true, "state": saved_campaign})
	else:
		Historical4X.start_campaign(country_state.country_id)
	campaign_state = Historical4X.state
	current_turn = int(campaign_state.get("turn", current_turn))
	current_year = int(campaign_state.get("year", current_year))
	current_month = int(campaign_state.get("month", current_month))
	current_day = 1
	days_elapsed = (current_turn - 1) * 30
	_sync_legacy_snapshot_from_campaign()
	state_changed.emit()
	return true

func _add_log(message: String) -> void:
	event_log.push_front(message)
	while event_log.size() > 12:
		event_log.pop_back()
	log_added.emit(message)
