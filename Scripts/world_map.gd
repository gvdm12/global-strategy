extends Control

const MAIN_MENU_SCENE := "res://MainMenu.tscn"
const PROFILES_PATH := "res://Data/world_country_profiles.json"
const COUNTRY_STATE_MODEL = preload("res://Scripts/country_state.gd")
const REGIMES_PATH := "res://Data/political_regimes_2025.json"
const GAME_SCENE := "res://GameScreen.tscn"

@onready var map_canvas: Node = $MapCanvas
@onready var zoom_in_button: Button = $Interface/ZoomInButton
@onready var zoom_out_button: Button = $Interface/ZoomOutButton
@onready var back_button: Button = $Interface/BackButton

var country_profiles: Array[Dictionary] = []
var country_info_label: Label
var selected_country_state: CountryState
var selected_country_profile: Dictionary = {}
var start_game_button: Button
var political_regimes: Dictionary = {}
var regime_labels: Dictionary = {}

func _ready() -> void:
	zoom_in_button.pressed.connect(_zoom_in)
	zoom_out_button.pressed.connect(_zoom_out)
	back_button.pressed.connect(_return_to_menu)
	map_canvas.country_selected.connect(_on_country_selected)
	_load_country_profiles()
	_load_political_regimes()
	_create_country_info_panel()

func _load_country_profiles() -> void:
	if not FileAccess.file_exists(PROFILES_PATH):
		push_warning("Не найден файл профилей стран.")
		return
	var file := FileAccess.open(PROFILES_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("profiles"):
		return
	for profile in parsed["profiles"]:
		country_profiles.append(profile)

func _load_political_regimes() -> void:
	if not FileAccess.file_exists(REGIMES_PATH):
		push_warning("Не найден файл политических режимов.")
		return
	var file := FileAccess.open(REGIMES_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	political_regimes = parsed.get("countries", {})
	regime_labels = parsed.get("classification", {})

func _create_country_info_panel() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(18, 98)
	panel.custom_minimum_size = Vector2(350, 285)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#172a2c", 0.94)
	style.border_color = Color("#81928a", 0.65)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", style)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	panel.add_child(content)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(322, 210)
	scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	country_info_label = Label.new()
	country_info_label.text = "Выберите страну на карте"
	country_info_label.add_theme_color_override("font_color", Color("#f0e8d2"))
	country_info_label.add_theme_font_size_override("font_size", 13)
	country_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	country_info_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(country_info_label)
	content.add_child(scroll)
	start_game_button = Button.new()
	start_game_button.text = "НАЧАТЬ ИГРУ  →"
	start_game_button.custom_minimum_size = Vector2(0, 42)
	start_game_button.disabled = true
	start_game_button.pressed.connect(_start_game)
	content.add_child(start_game_button)
	add_child(panel)

func _on_country_selected(country_name: String) -> void:
	var profile: Dictionary = {}
	for item in country_profiles:
		if str(item.get("map_name", "")) == country_name:
			profile = item
			break

	if profile.is_empty():
		selected_country_profile = {}
		start_game_button.disabled = true
		selected_country_state = null
		country_info_label.text = "%s\nПрофиль страны пока не добавлен." % country_name
		return

	selected_country_profile = profile.duplicate(true)
	start_game_button.disabled = false
	selected_country_state = COUNTRY_STATE_MODEL.from_profile(profile)
	var state := selected_country_state
	var capital := str(profile.get("capital", "Не указана"))
	var population_text := "нет данных"
	var area_text := "нет данных"
	if state.population > 0:
		population_text = _format_integer(state.population) + " чел. (оценка GeoNames)"
	if state.area_km2 > 0.0:
		area_text = _format_integer(roundi(state.area_km2)) + " км²"

	var currency: Dictionary = profile.get("currency", {})
	var currency_text := str(currency.get("name", "не указана"))
	if str(currency.get("code", "")) != "":
		currency_text += " (" + str(currency.get("code", "")) + ")"

	var neighbors: Array = profile.get("neighbors", [])
	var neighbor_text := str(neighbors.size()) + " сухопутных соседей"
	if neighbors.is_empty():
		neighbor_text = "нет данных"

	var other_centres: Array = profile.get("other_centres", [])
	var centres_text := ""
	for centre in other_centres:
		centres_text += "\n• %s — %s" % [str(centre.get("name", "")), _role_name(str(centre.get("role", "")))]

	var government_value = profile.get("government_system", null)
	var government := "нет проверенных данных" if government_value == null or str(government_value) == "" else str(government_value)
	var regime_data: Dictionary = political_regimes.get(state.country_id, {})
	var regime_code := str(regime_data.get("regime", ""))
	var political_regime := str(regime_labels.get(regime_code, "нет данных"))
	var transformation := str(regime_data.get("transformation_2025", ""))
	if transformation == "autocratizing":
		political_regime += " • тенденция к автократизации"
	elif transformation == "democratizing":
		political_regime += " • тенденция к демократизации"

	var economy_text := "ВВП: нет проверенных данных"
	if state.gdp_usd >= 0.0:
		economy_text = "ВВП: " + _format_integer(roundi(state.gdp_usd)) + " USD"
		if state.gdp_year > 0:
			economy_text += " (" + str(state.gdp_year) + ")"
	if state.unemployment_percent >= 0.0:
		economy_text += "\nБезработица: " + str(snappedf(state.unemployment_percent, 0.1)) + "%"

	var resources_text := "нет подтверждённых данных"
	if not state.resources.is_empty():
		resources_text = ""
		for resource in state.resources:
			if typeof(resource) == TYPE_DICTIONARY:
				resources_text += "\n• " + str(resource.get("name", resource.get("id", "Ресурс")))
			else:
				resources_text += "\n• " + str(resource)

	var status := str(profile.get("status", ""))
	var result := "%s\nСтолица: %s\nНаселение: %s\nПлощадь: %s\nВалюта: %s\nСоседи: %s" % [
		country_name, capital, population_text, area_text, currency_text, neighbor_text
	]
	if centres_text != "":
		result += "\nДругие центры:" + centres_text
	if status != "":
		result += "\nСтатус: " + status
	result += "\n\nФорма правления: " + government
	result += "\nПолитический режим (V-Dem, 2025): " + political_regime
	result += "\n\nЭкономика:\n" + economy_text
	result += "\nРесурсы: " + resources_text
	result += "\n\nИгровые параметры (стартовые):"
	result += "\nСтабильность: %d  •  Развитие: %d" % [state.stability, state.development]
	result += "\nПромышленность: %d  •  Сельское хозяйство: %d" % [state.industry, state.agriculture]
	result += "\nИнфраструктура: %d" % state.infrastructure
	result += "\nИгровая казна: " + _format_integer(roundi(state.treasury))
	country_info_label.text = result

func _start_game() -> void:
	if selected_country_profile.is_empty():
		return
	GameState.start_new_game(selected_country_profile, country_profiles)
	get_tree().change_scene_to_file(GAME_SCENE)

func _role_name(role: String) -> String:
	match role:
		"seat_of_government":
			return "место пребывания правительства"
		"administrative":
			return "административный центр"
		"legislative":
			return "законодательная столица"
		"judicial":
			return "судебная столица"
		"constitutional":
			return "конституционная столица"
		"legislative_and_royal":
			return "законодательный и королевский центр"
		"executive_and_commercial":
			return "исполнительный и деловой центр"
		"administrative_seat":
			return "административный центр"
		"claimed":
			return "заявленная столица"
		"de_facto":
			return "фактический административный центр"
		_:
			return "дополнительный государственный центр"

func _format_integer(value: int) -> String:
	var raw := str(value)
	var result := ""
	for i in range(raw.length()):
		if i > 0 and (raw.length() - i) % 3 == 0:
			result += " "
		result += raw.substr(i, 1)
	return result

func _zoom_in() -> void:
	map_canvas.call("zoom_in")

func _zoom_out() -> void:
	map_canvas.call("zoom_out")

func _return_to_menu() -> void:
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
