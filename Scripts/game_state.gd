extends Node

signal state_changed
signal turn_ended
signal province_owner_changed(province_ids: Array)
signal ui_dirty
signal log_added(message: String)

var _autosave_timer: Timer
var _autosave_thread: Thread
var _autosave_mutex := Mutex.new()

const COUNTRY_STATE_MODEL = preload("res://Scripts/country_state.gd")
const SAVE_MIGRATOR = preload("res://Scripts/save_migrator.gd")
const LEADERS_PATH := "res://Data/current_leaders.json"
const SAVE_PATH := "user://global_strategy_save.json"
const SETTINGS_PATH := "user://world_dominion_settings.cfg"

var pending_scenario_id: String = "world_1936"
var pending_difficulty: String = "normal"
var pending_historicity: String = "historical"
var user_settings: Dictionary = {"master_volume": 0.8, "auto_turn_speed": 1, "language": "ru"}

# The campaign dictionary is the only mutable game-state root. Historical4X
# exposes this exact Dictionary; legacy UI fields below are views into it.
var campaign_state: Dictionary = {}
var auto_turn_enabled: bool:
	get: return bool(campaign_state.get("auto_turn_enabled", false))
	set(value): campaign_state["auto_turn_enabled"] = value
var auto_turn_speed: int:
	get: return int(campaign_state.get("auto_turn_speed", user_settings.get("auto_turn_speed", 1)))
	set(value):
		var speed := clampi(value, 1, 5)
		campaign_state["auto_turn_speed"] = speed
		user_settings["auto_turn_speed"] = speed
		save_user_settings()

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
	get: return _campaign_dict_array("armies")
	set(value): campaign_state["armies"] = value
var next_army_id: int:
	get: return int(campaign_state.get("next_army_id", 1))
	set(value): campaign_state["next_army_id"] = maxi(1, value)
var world_diplomacy: Dictionary:
	get:
		var result: Dictionary = {}
		var player_id := str(campaign_state.get("player_id", ""))
		for relation in relations:
			var country_id := str(relation.get("id", ""))
			if country_id.is_empty():
				continue
			result[player_id + "|" + country_id] = {
				"a": player_id,
				"b": country_id,
				"relation": int(relation.get("trust", relation.get("relation", 50))),
				"trade": bool(relation.get("trade", false)),
				"alliance": str(relation.get("status", "peace")) == "alliance"
			}
		return result
	set(_value):
		pass
var world_conflicts: Array[Dictionary]:
	get:
		var result: Array[Dictionary] = []
		var player_id := str(campaign_state.get("player_id", ""))
		for relation in relations:
			if str(relation.get("status", "peace")) != "war":
				continue
			result.append({"a": player_id, "b": str(relation.get("id", "")), "status": "active", "score": float(relation.get("war_score", 0.0))})
		return result
	set(_value):
		pass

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
	get: return float(campaign_state.get("last_economy", {}).get("income", _legacy_get("monthly_income_override", 0.0)))
	set(value): _legacy_set("monthly_income_override", value)
var monthly_expenses: float:
	get: return float(campaign_state.get("last_economy", {}).get("upkeep", _legacy_get("monthly_expenses_override", 0.0)))
	set(value): _legacy_set("monthly_expenses_override", value)
var public_debt: float:
	get: return float(campaign_state.get("public_debt", 0.0))
	set(value): campaign_state["public_debt"] = maxf(0.0, value)
var budget_breakdown: Dictionary:
	get:
		var economy: Dictionary = campaign_state.get("last_economy", {})
		return {
			"income": {
				"household_taxes": float(economy.get("tax_income", 0.0)),
				"corporate_taxes": float(economy.get("industrial_income", 0.0)),
				"agriculture": 0.0,
				"resources": 0.0,
				"trade": float(economy.get("trade_income", 0.0)),
				"buildings": 0.0
			},
			"expenses": {
				"administration": float(economy.get("administration", 0.0)),
				"education": float(economy.get("education", 0.0)),
				"healthcare": float(economy.get("healthcare", 0.0)),
				"infrastructure": float(economy.get("infrastructure", 0.0)),
				"defense": float(economy.get("defense", 0.0)),
				"building_maintenance": float(economy.get("building_upkeep", 0.0)),
				"policy": 0.0,
				"debt_interest": 0.0
			}
		}
	set(_value):
		pass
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
	get: return _campaign_dict_array("construction_queue")
	set(value): campaign_state["construction_queue"] = value
var trade_bonus: float:
	get: return float(_legacy_get("trade_bonus", 0.0))
	set(value): _legacy_set("trade_bonus", value)
var policy_expense_modifier: float:
	get: return float(_legacy_get("policy_expense_modifier", 0.0))
	set(value): _legacy_set("policy_expense_modifier", value)
var buildings: Array[Dictionary]:
	get:
		var result: Array[Dictionary] = []
		var player_id := str(campaign_state.get("player_id", ""))
		for province_value in campaign_state.get("provinces", []):
			if typeof(province_value) != TYPE_DICTIONARY:
				continue
			var province: Dictionary = province_value
			if str(province.get("owner", "")) != player_id:
				continue
			for building_value in province.get("buildings", []):
				if typeof(building_value) != TYPE_DICTIONARY:
					continue
				var item: Dictionary = building_value.duplicate(true)
				item["province_id"] = str(province.get("id", ""))
				item["province"] = str(province.get("name", ""))
				item["city"] = str(province.get("name", ""))
				result.append(item)
		return result
	set(_value):
		pass
var city_buildings: Dictionary:
	get:
		var result: Dictionary = {}
		for province_value in campaign_state.get("provinces", []):
			if typeof(province_value) != TYPE_DICTIONARY:
				continue
			var province: Dictionary = province_value
			result[str(province.get("name", ""))] = province.get("buildings", []).duplicate(true)
		return result
	set(_value):
		pass
var relations: Array[Dictionary]:
	get: return _campaign_dict_array("relations")
	set(value): campaign_state["relations"] = value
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

func _campaign_dict_array(key: String) -> Array[Dictionary]:
	var value = campaign_state.get(key, null)
	if value is Array and value.is_typed():
		return value
	var result: Array[Dictionary] = []
	if value is Array:
		for item in value:
			if typeof(item) == TYPE_DICTIONARY:
				result.append(item)
	campaign_state[key] = result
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

func _ready() -> void:
	_load_user_settings()
	_load_current_leaders()
	_autosave_timer = Timer.new()
	_autosave_timer.one_shot = true
	_autosave_timer.wait_time = 2.5
	_autosave_timer.timeout.connect(_on_autosave_timeout)
	add_child(_autosave_timer)
	if not state_changed.is_connected(_schedule_autosave):
		state_changed.connect(_schedule_autosave)

func _schedule_autosave() -> void:
	if _autosave_timer != null and not campaign_state.is_empty():
		_autosave_timer.start(2.5)

func _on_autosave_timeout() -> void:
	if campaign_state.is_empty() or country_state == null:
		return
	if _autosave_thread != null and _autosave_thread.is_started():
		_autosave_timer.start(0.5)
		return
	var payload := {
		"version": SAVE_MIGRATOR.CURRENT_VERSION,
		"campaign_state": campaign_state,
		"campaign_initialized": Historical4X.initialized
	}
	var json_text := JSON.stringify(payload)
	_autosave_thread = Thread.new()
	var error := _autosave_thread.start(_write_save_text.bind(json_text))
	if error != OK:
		_autosave_thread = null
		save_game()

func _write_save_text(json_text: String) -> void:
	_autosave_mutex.lock()
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(json_text)
		file.close()
	_autosave_mutex.unlock()

func _finish_autosave_thread() -> void:
	if _autosave_thread != null and _autosave_thread.is_started():
		_autosave_thread.wait_to_finish()
	_autosave_thread = null

func _emit_state_changed() -> void:
	state_changed.emit()
	ui_dirty.emit()

func _load_user_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return
	user_settings["master_volume"] = clampf(float(config.get_value("audio", "master_volume", 0.8)), 0.0, 1.0)
	user_settings["auto_turn_speed"] = clampi(int(config.get_value("gameplay", "auto_turn_speed", 1)), 1, 5)
	user_settings["language"] = str(config.get_value("interface", "language", "ru"))
	_apply_user_settings()

func save_user_settings() -> bool:
	var config := ConfigFile.new()
	config.set_value("audio", "master_volume", clampf(float(user_settings.get("master_volume", 0.8)), 0.0, 1.0))
	config.set_value("gameplay", "auto_turn_speed", clampi(int(user_settings.get("auto_turn_speed", 1)), 1, 5))
	config.set_value("interface", "language", str(user_settings.get("language", "ru")))
	return config.save(SETTINGS_PATH) == OK

func set_user_setting(key: String, value: Variant) -> void:
	match key:
		"master_volume":
			user_settings[key] = clampf(float(value), 0.0, 1.0)
		"auto_turn_speed":
			user_settings[key] = clampi(int(value), 1, 5)
			if not campaign_state.is_empty():
				campaign_state["auto_turn_speed"] = int(user_settings[key])
		"language":
			user_settings[key] = "en" if str(value) == "en" else "ru"
		_:
			return
	_apply_user_settings()
	save_user_settings()

func _apply_user_settings() -> void:
	var master_bus := AudioServer.get_bus_index("Master")
	if master_bus >= 0:
		var volume := clampf(float(user_settings.get("master_volume", 0.8)), 0.0, 1.0)
		AudioServer.set_bus_mute(master_bus, volume <= 0.001)
		AudioServer.set_bus_volume_db(master_bus, linear_to_db(maxf(volume, 0.001)))
	var locale := str(user_settings.get("language", "ru"))
	TranslationServer.set_locale(locale)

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
		_finish_autosave_thread()
		save_game()

func start_new_game(profile: Dictionary, all_profiles: Array) -> void:
	campaign_state = {"legacy": {}}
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
	education_budget = 12
	healthcare_budget = 12
	infrastructure_budget = 10
	defense_budget = 14
	construction_queue.clear()
	trade_bonus = 0.0
	policy_expense_modifier = 0.0
	relations.clear()
	active_research = ""
	research_progress = 0
	completed_research.clear()
	event_log.clear()
	_calculate_budget()
	_build_relations()
	_build_world_states()
	Historical4X.start_campaign(country_state.country_id, country_profile)
	_sync_player_world_state()
	var scenario_events: Variant = campaign_state.get("scenario_start_events", [])
	if typeof(scenario_events) == TYPE_ARRAY:
		for scenario_event_value in scenario_events:
			if typeof(scenario_event_value) != TYPE_DICTIONARY:
				continue
			var scenario_event: Dictionary = scenario_event_value
			var event_entry := "%s — %s: %s" % [
				str(scenario_event.get("date", "")),
				str(scenario_event.get("title", "Историческое событие")),
				str(scenario_event.get("description", ""))
			]
			if not event_log.has(event_entry):
				_add_log(event_entry)
	current_turn = int(campaign_state.get("turn", 1))
	current_year = int(campaign_state.get("year", 1936))
	current_month = int(campaign_state.get("month", 1))
	current_day = 1
	days_elapsed = 0
	auto_turn_enabled = false
	auto_turn_speed = int(user_settings.get("auto_turn_speed", 1))
	_add_log("Начало нового государства: %s." % country_state.country_name)
	_emit_state_changed()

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
	var player_army_strength := 0.0
	for army in armies:
		if str(army.get("owner", country_state.country_id)) == country_state.country_id:
			player_army_strength += float(army.get("strength", 0.0))
	world_states[country_state.country_id] = {
		"id": country_state.country_id,
		"name": country_state.country_name,
		"map_name": country_state.country_name if str(campaign_state.get("scenario_id", "")) == "world_1936" else str(country_profile.get("map_name", country_state.country_name)),
		"population": country_state.population,
		"income": float(campaign_state.get("income", country_state.income)),
		"development": country_state.development,
		"industry": country_state.industry,
		"stability": country_state.stability,
		"happiness": happiness,
		"economy_index": clampf(float(country_state.development) * 0.45 + float(country_state.industry) * 0.55, 1.0, 100.0),
		"treasury": country_state.treasury,
		"army_size": roundi(player_army_strength * 1000.0),
		"army_readiness": 70
	}
	for relation in relations:
		var country_id := str(relation.get("id", ""))
		if country_id.is_empty():
			continue
		var foreign: Dictionary = world_states.get(country_id, {})
		if foreign.is_empty():
			foreign = {"id":country_id,"name":str(relation.get("name", country_id)),"map_name":str(relation.get("map_name", ""))}
		if str(campaign_state.get("scenario_id", "")) == "world_1936":
			foreign["name"] = str(relation.get("name", "unknown"))
			foreign["map_name"] = str(relation.get("map_name", "unknown"))
			foreign["leader_name"] = str(relation.get("leader_name", "unknown"))
			foreign["head_of_state"] = str(relation.get("head_of_state", "unknown"))
			foreign["head_of_government"] = str(relation.get("head_of_government", "unknown"))
		var province_totals: Dictionary = campaign_state.get("country_totals", {}).get(country_id, {})
		if not province_totals.is_empty():
			foreign["population"] = roundi(float(province_totals.get("population", 0.0)) * 1000000.0)
			foreign["income"] = float(province_totals.get("income", 0.0))
		var industry := float(relation.get("ai_industry", foreign.get("industry", 40.0)))
		var treasury := float(relation.get("ai_treasury", foreign.get("treasury", 20.0)))
		var unrest := float(relation.get("ai_unrest", 35.0))
		foreign["industry"] = industry
		foreign["stability"] = clampi(roundi(100.0 - unrest), 0, 100)
		foreign["happiness"] = clampi(roundi(float(relation.get("ai_happiness", 65.0))), 0, 100)
		foreign["treasury"] = treasury
		foreign["economy_index"] = clampf(industry * 0.65 + float(relation.get("ai_food", 35.0)) * 0.35, 1.0, 100.0)
		foreign["army_size"] = roundi(float(relation.get("power", 40.0)) * 1000.0)
		foreign["army_readiness"] = 65
		world_states[country_id] = foreign
func get_world_state_for_map_name(map_name: String) -> Dictionary:
	for state_value in world_states.values():
		if typeof(state_value) == TYPE_DICTIONARY and str(state_value.get("map_name", "")) == map_name:
			return state_value
	return {}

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
	# Economy4X is the sole budget calculator. This compatibility hook remains
	# for older UI commands; displayed figures come from campaign_state.last_economy.
	pass
func set_budget_allocation(category: String, value: int) -> void:
	if not Historical4X.set_budget(category, float(value)):
		return
	_add_log("Изменено финансирование: %s — %d пунктов." % [category, roundi(float(campaign_state.get(category + "_budget", 0.0)))])
	_emit_state_changed()

func appoint_president(name: String) -> void:
	var cleaned_name := name.strip_edges()
	if cleaned_name.is_empty():
		return
	president_name = cleaned_name
	_add_log("Назначен глава государства: %s." % president_name)
	_emit_state_changed()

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
	if added_count > 0:
		_redistribute_region_population(owner_id)
		region_country_id = owner_id
		_add_log("Загружены провинции государства %s: %d." % [owner_name, added_count])
		_calculate_budget()
		_emit_state_changed()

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
	_emit_state_changed()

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
		_emit_state_changed()


func get_campaign_province_for_region(region_id: String) -> Dictionary:
	var region: Dictionary = region_states.get(region_id, {})
	var province_id := _resolve_campaign_province_id(str(region.get("name", "")))
	for province_value in campaign_state.get("provinces", []):
		if typeof(province_value) == TYPE_DICTIONARY and str(province_value.get("id", "")) == province_id:
			return province_value
	return {}

func get_region_building_slots(region_id: String) -> int:
	var region: Dictionary = region_states.get(region_id, {})
	return 4 if not _resolve_campaign_province_id(str(region.get("name", ""))).is_empty() else 0

func get_region_pending_construction_count(region_id: String) -> int:
	var region: Dictionary = region_states.get(region_id, {})
	var province_id := _resolve_campaign_province_id(str(region.get("name", "")))
	var count := 0
	for project in construction_queue:
		if str(project.get("province_id", "")) == province_id and not province_id.is_empty():
			count += 1
	return count

func build_in_region(region_id: String, building: Dictionary) -> bool:
	var region: Dictionary = region_states.get(region_id, {})
	if region.is_empty() or str(region.get("owner_id", "")) != str(campaign_state.get("player_id", "")):
		return false
	var province_id := _resolve_campaign_province_id(str(region.get("name", "")))
	var building_id := _building_id_for_legacy_option(str(building.get("id", "")))
	if province_id.is_empty() or not Historical4X.queue_construction(province_id, building_id):
		_add_log("Строительство доступно только в стратегических провинциях, совпадающих с выбранным регионом.")
		_emit_state_changed()
		return false
	_add_log("Начато строительство в провинции %s: %s." % [str(region.get("name", "Регион")), str(building.get("name", "объект"))])
	_emit_state_changed()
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
		_emit_state_changed()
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
	_emit_state_changed()

func set_government_name(name: String) -> void:
	var cleaned_name := name.strip_edges()
	if cleaned_name.is_empty():
		return
	government_name = cleaned_name
	_add_log("Сформировано правительство: %s." % government_name)
	_emit_state_changed()

func appoint_foreign_leader(country_id: String, name: String) -> void:
	var cleaned_name := name.strip_edges()
	if cleaned_name.is_empty():
		return
	for relation in relations:
		if str(relation.get("id", "")) == country_id:
			relation["leader_name"] = cleaned_name
			relation["head_of_state"] = cleaned_name
			_add_log("В игровой кампании назначен руководитель государства: %s." % str(relation.get("name", "")))
			_emit_state_changed()
			return

func set_tax_rate(value: int) -> void:
	var previous := tax_rate
	Historical4X.set_tax_rate(float(value))
	if tax_rate >= 27 and previous < 27:
		happiness = maxi(0, happiness - 2)
		government_trust = maxi(0, government_trust - 1)
	elif tax_rate <= 10 and previous > 10:
		happiness = mini(100, happiness + 1)
	_add_log("Налоговая ставка установлена на уровне %d%%." % tax_rate)
	_emit_state_changed()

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
	_emit_state_changed()

func _resolve_campaign_province_id(location_name: String) -> String:
	var player_id := str(campaign_state.get("player_id", ""))
	for province_value in campaign_state.get("provinces", []):
		if typeof(province_value) != TYPE_DICTIONARY:
			continue
		var province: Dictionary = province_value
		if str(province.get("owner", "")) == player_id and str(province.get("name", "")) == location_name:
			return str(province.get("id", ""))
	if location_name == str(country_profile.get("capital", "")):
		return str(campaign_state.get("player_capital_id", ""))
	return ""

func _building_id_for_legacy_option(building_id: String) -> String:
	if building_id == "research":
		return "research_center"
	return building_id

func get_city_building_slots(city_name: String) -> int:
	return 4 if not _resolve_campaign_province_id(city_name).is_empty() else 0

func get_city_pending_construction_count(city_name: String) -> int:
	var province_id := _resolve_campaign_province_id(city_name)
	var count := 0
	for project in construction_queue:
		if str(project.get("province_id", "")) == province_id and not province_id.is_empty():
			count += 1
	return count

func build_in_city(city_name: String, building: Dictionary) -> bool:
	var province_id := _resolve_campaign_province_id(city_name)
	var building_id := _building_id_for_legacy_option(str(building.get("id", "")))
	if province_id.is_empty() or not Historical4X.queue_construction(province_id, building_id):
		_add_log("Выбранный город не связан с доступной стратегической провинцией или ресурсов недостаточно.")
		_emit_state_changed()
		return false
	_add_log("Начато строительство в провинции %s: %s." % [city_name, str(building.get("name", "объект"))])
	_emit_state_changed()
	return true

func get_conflict_for_country(country_id: String) -> Dictionary:
	for relation in relations:
		if str(relation.get("id", "")) == country_id and str(relation.get("status", "peace")) == "war":
			return relation
	return {}

func declare_conflict(country_id: String) -> void:
	if not Historical4X.diplomatic_action(country_id, "war"):
		_add_log("Невозможно объявить войну: проверьте статус отношений и действующие союзы.")
		_emit_state_changed()

func propose_peace(country_id: String) -> void:
	if not Historical4X.offer_peace(country_id):
		_add_log("Не удалось отправить предложение о мире.")
		_emit_state_changed()

func get_city_garrison(city_name: String) -> int:
	var province_id := _resolve_campaign_province_id(city_name)
	for province_value in campaign_state.get("provinces", []):
		if typeof(province_value) == TYPE_DICTIONARY and str(province_value.get("id", "")) == province_id:
			return roundi(float(province_value.get("garrison", 0.0)) * 1000.0)
	return 0

func get_city_defense(city_name: String) -> int:
	var province_id := _resolve_campaign_province_id(city_name)
	for province_value in campaign_state.get("provinces", []):
		if typeof(province_value) != TYPE_DICTIONARY or str(province_value.get("id", "")) != province_id:
			continue
		var province: Dictionary = province_value
		var garrison_score := float(province.get("garrison", 0.0)) * 0.25
		var fort_score := float(province.get("fort_level", 0)) * 15.0
		return clampi(roundi(garrison_score + fort_score), 0, 100)
	return 0

func recruit_army(_city_name: String, _soldiers: int) -> bool:
	# Compatibility wrapper: new recruitment always creates a province-based
	# unit through the canonical 4X military system.
	var result := Historical4X.recruit("infantry")
	if result:
		_emit_state_changed()
	return result

func move_army(army_id: int, destination: String) -> void:
	if Historical4X.move_army(army_id, destination):
		_emit_state_changed()

func disband_army(army_id: int) -> void:
	if Historical4X.disband_army(army_id):
		_emit_state_changed()

func establish_trade(country_id: String) -> void:
	if not Historical4X.diplomatic_action(country_id, "trade"):
		_add_log("Торговое соглашение не удалось заключить: отношения или статус войны не позволяют.")
	_emit_state_changed()

func sign_non_aggression(country_id: String) -> void:
	if not Historical4X.diplomatic_action(country_id, "non_aggression"):
		_add_log("Пакт о ненападении сейчас недоступен для подписания.")
	_emit_state_changed()

func form_alliance(country_id: String) -> void:
	if not Historical4X.diplomatic_action(country_id, "alliance"):
		_add_log("Для союза требуется достаточное доверие и действующий пакт о ненападении.")
	_emit_state_changed()

func set_trade_tariff(country_id: String, value: int) -> void:
	for index in range(relations.size()):
		var relation: Dictionary = relations[index]
		if str(relation.get("id", "")) != country_id or not bool(relation.get("trade", false)):
			continue
		relation["tariff_percent"] = clampi(value, 0, 30)
		relations[index] = relation
		_add_log("Торговая пошлина с %s установлена на уровне %d%%." % [str(relation.get("name", "партнёром")), int(relation["tariff_percent"])])
		_emit_state_changed()
		return

func send_reconstruction_aid(country_id: String, amount: float) -> void:
	var aid_amount := clampf(amount, 10.0, 200.0)
	if country_state == null or country_state.treasury < aid_amount:
		_add_log("Недостаточно средств для программы восстановления.")
		_emit_state_changed()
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
		_emit_state_changed()
		return

func send_humanitarian_aid(neighbor_id: String) -> void:
	if not Historical4X.diplomatic_action(neighbor_id, "aid"):
		_add_log("Гуманитарную помощь сейчас невозможно отправить.")
	_emit_state_changed()

func start_research(technology_id: String) -> void:
	if Historical4X.start_research(technology_id):
		_add_log("Начато исследование: %s." % technology_id)
	else:
		_add_log("Исследование недоступно или уже изучено: %s." % technology_id)
	_emit_state_changed()

	# Compatibility entry point: one strategic turn represents one calendar month.
func advance_day() -> void:
	advance_turn()

func advance_turn() -> void:
	if country_state == null or campaign_state.is_empty():
		return
	if not str(campaign_state.get("outcome", "")).is_empty():
		return
	var previous_owners: Dictionary = {}
	for province_value in campaign_state.get("provinces", []):
		if typeof(province_value) == TYPE_DICTIONARY:
			previous_owners[str(province_value.get("id", ""))] = str(province_value.get("owner", ""))
	# Exactly one owner advances time. Every 4X subsystem receives the same
	# Dictionary once; no daily or secondary monthly clock is advanced here.
	Historical4X.advance_month()
	_sync_legacy_snapshot_from_campaign()
	var changed_province_ids: Array = []
	for province_value in campaign_state.get("provinces", []):
		if typeof(province_value) != TYPE_DICTIONARY:
			continue
		var province_id := str(province_value.get("id", ""))
		if previous_owners.has(province_id) and str(province_value.get("owner", "")) != str(previous_owners[province_id]):
			changed_province_ids.append(province_id)
	if not changed_province_ids.is_empty():
		province_owner_changed.emit(changed_province_ids)
	_add_log("Завершён стратегический ход: %02d.%04d." % [current_month, current_year])
	turn_ended.emit()
	_emit_state_changed()
	save_game()

# Compatibility alias; all time progression goes through advance_turn().
func advance_month() -> void:
	advance_turn()

func _sync_legacy_snapshot_from_campaign() -> void:
	if campaign_state.is_empty():
		return
	# CountryState reads treasury/population directly from this campaign.
	# Keep only presentation aggregates derived from the canonical economy.
	happiness = clampi(int(campaign_state.get("happiness", happiness)), 0, 100)
	government_trust = clampi(int(campaign_state.get("government_trust", government_trust)), 0, 100)
	_sync_player_world_state()
	_calculate_budget()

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
	current_day = 1
	campaign_state["scenario_name"] = scenario_name
	campaign_state["scenario_date"] = "%04d-%02d-%02d" % [current_year, current_month, current_day]
	_add_log("Сценарий сохранён: %s." % scenario_name)
	if not save_game():
		return false
	var payload_file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if payload_file == null:
		return false
	var payload := payload_file.get_as_text()
	var root := DirAccess.open("user://")
	if root == null:
		return false
	root.make_dir_recursive("scenarios")
	var output := FileAccess.open("user://scenarios/%s.json" % safe_name, FileAccess.WRITE)
	if output == null:
		return false
	output.store_string(payload)
	_emit_state_changed()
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
	if typeof(payload) != TYPE_DICTIONARY or (not payload.has("campaign_state") and not payload.has("country_state")):
		return false
	var output := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if output == null:
		return false
	output.store_string(content)
	return load_game()

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func save_game() -> bool:
	if campaign_state.is_empty() or country_state == null or not is_instance_valid(Historical4X):
		return false
	if _autosave_timer != null:
		_autosave_timer.stop()
	_finish_autosave_thread()
	var payload := {
		"version": SAVE_MIGRATOR.CURRENT_VERSION,
		"campaign_state": campaign_state,
		"campaign_initialized": Historical4X.initialized
	}
	var json_text := JSON.stringify(payload)
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Не удалось создать файл сохранения.")
		return false
	file.store_string(json_text)
	file.close()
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
	var saved_campaign = parsed.get("campaign_state", {})
	if typeof(saved_campaign) != TYPE_DICTIONARY or saved_campaign.is_empty():
		return false
	campaign_state = saved_campaign.duplicate(true)
	pending_scenario_id = str(campaign_state.get("scenario_id", "world_1936"))
	pending_difficulty = str(campaign_state.get("difficulty", "normal"))
	pending_historicity = str(campaign_state.get("historicity", "historical"))
	Historical4X._load_data()
	_country_state = COUNTRY_STATE_MODEL.new()
	_country_state.bind_state(campaign_state)
	if bool(parsed.get("campaign_initialized", campaign_state.get("campaign_initialized", false))):
		Historical4X.from_dictionary({"initialized": true, "state": campaign_state})
	else:
		# Pre-4X saves are upgraded into the current scenario while preserving
		# their complete legacy campaign payload under campaign_state.legacy.
		var old_profile := country_profile.duplicate(true)
		var old_player_id := str(campaign_state.get("player_id", country_state.country_id))
		if old_profile.is_empty():
			old_profile = {"id": old_player_id, "name": country_state.country_name, "map_name": country_state.country_name}
		var migrated_turn := int(saved_campaign.get("turn", 1))
		var migrated_year := int(saved_campaign.get("year", 1936))
		var migrated_month := int(saved_campaign.get("month", 1))
		Historical4X.start_campaign(old_player_id, old_profile)
		campaign_state["turn"] = maxi(1, migrated_turn)
		campaign_state["year"] = maxi(1, migrated_year)
		campaign_state["month"] = clampi(migrated_month, 1, 12)
		campaign_state["campaign_initialized"] = true
		_country_state.bind_state(campaign_state)
	Historical4X.absorb_legacy_relations()
	_country_state.bind_state(campaign_state)
	auto_turn_enabled = false
	if country_profile.is_empty():
		_apply_profile_leaders(country_state.country_id)
	if world_states.is_empty():
		_build_world_states()
	else:
		_sync_player_world_state()
	_calculate_budget()
	_emit_state_changed()
	return true

func _add_log(message: String) -> void:
	event_log.push_front(message)
	while event_log.size() > 250:
		event_log.pop_back()
	log_added.emit(message)
