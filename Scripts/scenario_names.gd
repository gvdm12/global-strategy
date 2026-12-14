extends Node

const NAMES_1914_PATH := "res://Data/4x/names_1914.json"
const NAMES_1936_PATH := "res://Data/4x/names_1936.json"

var _loaded_scenario_id := ""
var _country_names: Dictionary = {}
var _province_names: Dictionary = {}
var _country_colors: Dictionary = {}

func _current_scenario_id() -> String:
	var historical = get_node_or_null("/root/Historical4X")
	if historical != null:
		var data: Dictionary = historical.get("data")
		var data_scenario_id := str(data.get("scenario", {}).get("id", ""))
		if not data_scenario_id.is_empty():
			return data_scenario_id
		if bool(historical.get("initialized")):
			var state: Dictionary = historical.get("state")
			return str(state.get("scenario_id", ""))
	var game_state = get_node_or_null("/root/GameState")
	return str(game_state.get("pending_scenario_id")) if game_state != null else ""

func _ensure_loaded(scenario_id: String = "") -> void:
	var target := scenario_id if not scenario_id.is_empty() else _current_scenario_id()
	if target == _loaded_scenario_id:
		return
	_loaded_scenario_id = target
	_country_names.clear()
	_province_names.clear()
	_country_colors.clear()
	var path := ""
	if target == "world_1914":
		path = NAMES_1914_PATH
	elif target == "world_1936":
		path = NAMES_1936_PATH
	if path.is_empty() or not FileAccess.file_exists(path):
		return
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("Could not read scenario names: " + path)
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("Invalid scenario names JSON: " + path)
		return
	_country_names = parsed.get("countries", {})
	_province_names = parsed.get("provinces", {})
	_country_colors = parsed.get("colors", {})

func country_name(country_id: String, fallback: String = "", scenario_id: String = "") -> String:
	_ensure_loaded(scenario_id)
	var entry = _country_names.get(country_id, {})
	if typeof(entry) == TYPE_DICTIONARY:
		if bool(entry.get("verified", false)):
			return str(entry.get("name", fallback))
		return fallback
	return fallback

func province_name(province_id: String, fallback: String = "", scenario_id: String = "") -> String:
	_ensure_loaded(scenario_id)
	var entry = _province_names.get(province_id, {})
	if typeof(entry) == TYPE_DICTIONARY:
		if bool(entry.get("verified", false)):
			return str(entry.get("name", fallback))
		return fallback
	return fallback

func country_color(country_id: String, fallback: Color = Color("#8d9b8a"), scenario_id: String = "") -> Color:
	_ensure_loaded(scenario_id)
	var color_value = _country_colors.get(country_id, "")
	if typeof(color_value) == TYPE_STRING and not str(color_value).is_empty():
		return Color(str(color_value))
	return fallback

func province_name_is_verified(province_id: String, scenario_id: String = "") -> bool:
	_ensure_loaded(scenario_id)
	var entry = _province_names.get(province_id, {})
	return typeof(entry) == TYPE_DICTIONARY and bool(entry.get("verified", false))

func country_name_for_map(map_name: String, fallback: String = "", scenario_id: String = "") -> String:
	var iso3 := str(WorldMapData.country_iso3_by_map_name.get(map_name, ""))
	var iso2 := str(WorldMapData.country_iso2_by_map_name.get(map_name, ""))
	var result := country_name(iso3, "", scenario_id) if not iso3.is_empty() else ""
	if result.is_empty() and not iso2.is_empty():
		result = country_name(iso2, "", scenario_id)
	return result if not result.is_empty() else fallback

func flag_code(country_id: String) -> String:
	var code := country_id.to_upper()
	if code.length() == 2:
		return code
	var scenario: Dictionary = Historical4X.data.get("scenario", {})
	for nation_value in scenario.get("nations", []):
		if typeof(nation_value) != TYPE_DICTIONARY:
			continue
		var nation: Dictionary = nation_value
		if str(nation.get("id", "")).to_upper() == code:
			var owner_code := str(nation.get("province_owner_id", "")).to_upper()
			if owner_code.length() == 2:
				return owner_code
	for profile_value in WorldMapData.country_profiles:
		if typeof(profile_value) != TYPE_DICTIONARY:
			continue
		var profile: Dictionary = profile_value
		if str(profile.get("iso3", "")).to_upper() == code:
			var profile_code := str(profile.get("id", "")).to_upper()
			if profile_code.length() == 2:
				return profile_code
	return ""

func flag_emoji(country_id: String) -> String:
	var code := flag_code(country_id)
	if code.length() != 2:
		return "⚑"
	var first := code.unicode_at(0)
	var second := code.unicode_at(1)
	if first < 65 or first > 90 or second < 65 or second > 90:
		return "⚑"
	return String.chr(0x1F1E6 + first - 65) + String.chr(0x1F1E6 + second - 65)

func leader_name(country_id: String, fallback: String = "", government: bool = false) -> String:
	if not Historical4X.initialized:
		return fallback
	var scenario: Dictionary = Historical4X.data.get("scenario", {})
	var leaders: Dictionary = scenario.get("leaders", {})
	var leader: Dictionary = leaders.get(country_id, {})
	if leader.is_empty():
		for nation_value in scenario.get("nations", []):
			if typeof(nation_value) != TYPE_DICTIONARY:
				continue
			var nation: Dictionary = nation_value
			var nation_id := str(nation.get("id", ""))
			if str(nation.get("province_owner_id", "")) == country_id or nation_id == country_id:
				leader = leaders.get(nation_id, {})
				if leader.is_empty() and not government and str(scenario.get("id", "")) == "world_1914":
					var historical_leader := str(nation.get("leader", ""))
					if not historical_leader.is_empty() and historical_leader.to_lower() != "unknown":
						return historical_leader
				if not leader.is_empty():
					break
	var key := "head_of_government" if government else "head_of_state"
	var value := str(leader.get(key, ""))
	return value if not value.is_empty() else fallback
