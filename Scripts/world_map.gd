extends Control

const MAIN_MENU_SCENE := "res://MainMenu.tscn"
const PROFILES_PATH := "res://Data/world_country_profiles.json"
const COUNTRY_STATE_MODEL = preload("res://Scripts/country_state.gd")
const REGIMES_PATH := "res://Data/political_regimes_2025.json"
const GAME_SCENE := "res://GameScreen.tscn"
const UI = preload("res://Scripts/strategy_theme.gd")

@onready var map_canvas: Node = $MapCanvas

var country_profiles: Array[Dictionary] = []
var profile_by_map_name: Dictionary = {}
var country_info_label: Label
var selected_country_label: Label
var selected_country_state: CountryState
var selected_country_profile: Dictionary = {}
var start_game_button: Button
var political_regimes: Dictionary = {}
var regime_labels: Dictionary = {}
var historical_nations_by_id: Dictionary = {}
var scenario_country_picker: OptionButton
var historical_picker_ids: Array[String] = []

func _ready() -> void:
	map_canvas.country_selected.connect(_on_country_selected)
	_load_country_profiles()
	_apply_historical_scenario_selectors()
	_load_political_regimes()
	_build_interface()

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
	for profile_value in parsed["profiles"]:
		if typeof(profile_value) != TYPE_DICTIONARY:
			continue
		var profile: Dictionary = profile_value
		country_profiles.append(profile)
		profile_by_map_name[str(profile.get("map_name", ""))] = profile


func _apply_historical_scenario_selectors() -> void:
	if GameState.pending_scenario_id != "world_1914":
		return
	var scenario_file := FileAccess.open("res://Data/4x/scenario_1914.json", FileAccess.READ)
	if scenario_file == null:
		return
	var scenario_value = JSON.parse_string(scenario_file.get_as_text())
	if typeof(scenario_value) != TYPE_DICTIONARY:
		return
	var scenario: Dictionary = scenario_value
	for nation_value in scenario.get("nations", []):
		if typeof(nation_value) == TYPE_DICTIONARY:
			var nation: Dictionary = nation_value
			historical_nations_by_id[str(nation.get("id", ""))] = nation
	var selectors: Dictionary = scenario.get("selectable_map_iso3", {})
	for profile_value in country_profiles:
		if typeof(profile_value) != TYPE_DICTIONARY:
			continue
		var current_profile: Dictionary = profile_value
		var actor_id := str(selectors.get(str(current_profile.get("iso3", "")), ""))
		if actor_id.is_empty() or not historical_nations_by_id.has(actor_id):
			continue
		var nation: Dictionary = historical_nations_by_id[actor_id]
		var historical_profile := current_profile.duplicate(true)
		historical_profile["id"] = actor_id
		historical_profile["iso3"] = actor_id
		historical_profile["name"] = str(nation.get("name", actor_id))
		historical_profile["map_name"] = str(current_profile.get("map_name", current_profile.get("name", "")))
		historical_profile["capital"] = str(nation.get("capital", "unknown"))
		historical_profile["population"] = 0
		historical_profile["area_km2"] = 0
		historical_profile["currency"] = {}
		historical_profile["neighbors"] = []
		historical_profile["government_system"] = null
		historical_profile["economy"] = {"gdp_usd": null, "gdp_year": null, "unemployment_percent": null}
		historical_profile["resources"] = []
		historical_profile["status"] = "Историческое государство • данные частичные"
		historical_profile["gameplay"] = {"stability": 50, "development": 50, "industry": 50, "agriculture": 50, "infrastructure": 50, "treasury": 0}
		profile_by_map_name[str(historical_profile["map_name"])] = historical_profile


func _scenario_subtitle() -> String:
	match GameState.pending_scenario_id:
		"world_1914":
			return "1914 • ИСТОРИЧЕСКИЕ ВЛАДЕЛЬЦЫ • ГЕОМЕТРИЯ ПРОВИНЦИЙ ПРИБЛИЖЁННАЯ"
		"world_2025":
			return "2025 • ПОДТВЕРЖДЁННАЯ ГЕОМЕТРИЯ" if FileAccess.file_exists("res://Data/world_countries_2025.txt") and FileAccess.file_exists("res://Data/world_provinces_2025.json") and FileAccess.file_exists("res://Data/4x/province_owners_2025.json") else "2025 • НЕТ ИМПОРТА ГРАНИЦ — ВРЕМЕННО ИСПОЛЬЗУЕТСЯ ТЕКУЩАЯ КАРТА"
		_:
			return "ВЫБОР ГОСУДАРСТВА • НОВАЯ КАМПАНИЯ"

func _populate_scenario_country_picker() -> void:
	historical_picker_ids.clear()
	for nation_value in historical_nations_by_id.values():
		if typeof(nation_value) != TYPE_DICTIONARY:
			continue
		var nation: Dictionary = nation_value
		if int(nation.get("province_count", 0)) <= 0:
			continue
		historical_picker_ids.append(str(nation.get("id", "")))
	historical_picker_ids.sort()
	for nation_id in historical_picker_ids:
		var nation: Dictionary = historical_nations_by_id[nation_id]
		var picker_index := scenario_country_picker.item_count
		scenario_country_picker.add_item(str(nation.get("name", nation_id)))
		scenario_country_picker.set_item_metadata(picker_index, nation_id)

func _on_scenario_country_picked(index: int) -> void:
	if index <= 0 or index >= scenario_country_picker.item_count:
		return
	var nation_id := str(scenario_country_picker.get_item_metadata(index))
	if nation_id.is_empty() or not historical_nations_by_id.has(nation_id):
		return
	var nation: Dictionary = historical_nations_by_id[nation_id]
	var profile := {
		"id": nation_id,
		"iso3": nation_id,
		"name": str(nation.get("name", nation_id)),
		"map_name": str(nation.get("name", nation_id)),
		"capital": str(nation.get("capital", "unknown")),
		"population": 0,
		"area_km2": 0,
		"currency": {},
		"neighbors": [],
		"government_system": null,
		"economy": {"gdp_usd": null, "gdp_year": null, "unemployment_percent": null},
		"resources": [],
		"status": "Историческое государство • данные частичные",
		"gameplay": {"stability": 50, "development": 50, "industry": 50, "agriculture": 50, "infrastructure": 50, "treasury": 0}
	}
	selected_country_profile = profile
	selected_country_state = COUNTRY_STATE_MODEL.from_profile(profile)
	selected_country_label.text = "⚑  " + str(nation.get("name", nation_id)).to_upper()
	start_game_button.disabled = false
	var owned_count := int(nation.get("province_count", 0))
	country_info_label.text = "ИСТОРИЧЕСКОЕ ГОСУДАРСТВО\n%s\n\nНачало сценария: 1 июля 1914 года\nПровинций по исторической реконструкции: %d\nСтолица: %s\nРуководитель: %s\nВоенная мощь и дипломатические отношения: нет проверенных данных.\n\nНеопределённые территории остаются без владельца." % [
		str(nation.get("name", nation_id)), owned_count,
		str(nation.get("capital", "unknown")),
		str(nation.get("leader", "unknown"))
	]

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

func _build_interface() -> void:
	var top := PanelContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 16
	top.offset_top = 14
	top.offset_right = -16
	top.offset_bottom = 76
	UI.apply_panel(top, "dark")
	add_child(top)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 14)
	top.add_child(top_row)
	var brand := VBoxContainer.new()
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brand.add_child(UI.label("WORLD DOMINION", 17, UI.TEXT, false))
	brand.add_child(UI.label(_scenario_subtitle(), 10, UI.GOLD_LIGHT, false))
	top_row.add_child(brand)
	var hint := UI.label("Выбери страну на карте", 12, UI.MUTED, false)
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_row.add_child(hint)
	var back := Button.new()
	back.text = "←  ГЛАВНОЕ МЕНЮ"
	back.custom_minimum_size = Vector2(160, 38)
	UI.apply_button(back, "quiet", 11)
	back.pressed.connect(func(): get_tree().change_scene_to_file(MAIN_MENU_SCENE))
	top_row.add_child(back)

	_create_country_info_panel()
	_create_map_controls()

	var footer := UI.label("ЛКМ — выбрать государство  •  Зажать ЛКМ — перемещать карту  •  Колесо мыши — масштаб", 10, UI.MUTED, false)
	footer.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_left = 390
	footer.offset_top = -36
	footer.offset_right = -170
	footer.offset_bottom = -12
	add_child(footer)

func _create_country_info_panel() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	panel.offset_left = -370
	panel.offset_top = 84
	panel.offset_right = -16
	panel.offset_bottom = -58
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	UI.apply_panel(panel, "dark")
	add_child(panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 9)
	panel.add_child(content)
	content.add_child(UI.label("ПАСПОРТ ГОСУДАРСТВА", 10, UI.GOLD_LIGHT, false))
	selected_country_label = UI.label("СТРАНА НЕ ВЫБРАНА", 20, UI.TEXT)
	content.add_child(selected_country_label)
	content.add_child(UI.divider())
	scenario_country_picker = OptionButton.new()
	scenario_country_picker.custom_minimum_size.y = 36
	scenario_country_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scenario_country_picker.visible = GameState.pending_scenario_id == "world_1914"
	if scenario_country_picker.visible:
		scenario_country_picker.add_item("Выбрать историческое государство…")
		scenario_country_picker.set_item_metadata(0, "")
		_populate_scenario_country_picker()
		scenario_country_picker.item_selected.connect(_on_scenario_country_picked)
	content.add_child(scenario_country_picker)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	content.add_child(scroll)
	country_info_label = UI.label("Нажми на территорию на карте. Здесь появятся сведения о стране, её населении, столице, экономике и политическом устройстве.\n\nПосле выбора станет доступна кнопка начала кампании.", 12, UI.TEXT)
	country_info_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	country_info_label.custom_minimum_size.x = 320
	country_info_label.add_theme_constant_override("line_spacing", 4)
	scroll.add_child(country_info_label)

	start_game_button = Button.new()
	start_game_button.text = "НАЧАТЬ КАМПАНИЮ  →"
	start_game_button.custom_minimum_size.y = 48
	start_game_button.disabled = true
	UI.apply_button(start_game_button, "gold", 13)
	start_game_button.pressed.connect(_start_game)
	content.add_child(start_game_button)

func _create_map_controls() -> void:
	var controls := PanelContainer.new()
	controls.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	controls.offset_left = 14
	controls.offset_top = -154
	controls.offset_right = 64
	controls.offset_bottom = -14
	UI.apply_panel(controls, "dark")
	add_child(controls)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	controls.add_child(column)
	for button_text in ["+", "−", "◎"]:
		var button := Button.new()
		button.text = str(button_text)
		button.custom_minimum_size = Vector2(34, 34)
		UI.apply_button(button, "quiet", 15)
		if button_text == "+":
			button.pressed.connect(_zoom_in)
		elif button_text == "−":
			button.pressed.connect(_zoom_out)
		else:
			button.pressed.connect(_reset_map)
		column.add_child(button)

func _on_country_selected(country_name: String) -> void:
	var profile: Dictionary = profile_by_map_name.get(country_name, {})
	selected_country_label.text = _country_flag(str(profile.get("id", ""))) + "  " + country_name.to_upper()
	if profile.is_empty():
		selected_country_profile = {}
		start_game_button.disabled = true
		selected_country_state = null
		country_info_label.text = "Профиль страны пока не добавлен.\n\nВыбери другое государство."
		return

	selected_country_profile = profile.duplicate(true)
	if scenario_country_picker != null and scenario_country_picker.visible:
		for picker_index in range(scenario_country_picker.item_count):
			if str(scenario_country_picker.get_item_metadata(picker_index)) == str(selected_country_profile.get("id", "")):
				scenario_country_picker.select(picker_index)
				break
	start_game_button.disabled = false
	selected_country_state = COUNTRY_STATE_MODEL.from_profile(profile)
	var state := selected_country_state
	var capital := str(profile.get("capital", "Не указана"))
	var population_text := "нет данных"
	var area_text := "нет данных"
	if state.population > 0:
		population_text = _format_integer(state.population) + " чел."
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

	var result := "ОСНОВНЫЕ СВЕДЕНИЯ\nСтолица: %s\nНаселение: %s\nПлощадь: %s\nВалюта: %s\nСоседи: %s" % [capital, population_text, area_text, currency_text, neighbor_text]
	if centres_text != "":
		result += "\nДругие центры:" + centres_text
	var status := str(profile.get("status", ""))
	if status != "":
		result += "\nСтатус: " + status
	result += "\n\nПОЛИТИЧЕСКОЕ УСТРОЙСТВО\nФорма правления: " + government
	result += "\nПолитический режим (V-Dem, 2025): " + political_regime
	result += "\n\nЭКОНОМИКА\n" + economy_text
	result += "\nРесурсы: " + resources_text
	result += "\n\nСТАРТОВЫЕ ИГРОВЫЕ ПОКАЗАТЕЛИ"
	result += "\nСтабильность: %d/100\nРазвитие: %d/100\nПромышленность: %d/100\nСельское хозяйство: %d/100\nИнфраструктура: %d/100" % [state.stability, state.development, state.industry, state.agriculture, state.infrastructure]
	result += "\n\nСтартовая казна: " + _format_integer(roundi(state.treasury)) + " млн игровых единиц"
	var leader_name := str(profile.get("leader", profile.get("head_of_state", "нет проверенных данных")))
	var army_value = profile.get("army", profile.get("military_strength", null))
	var army_text := "нет проверенных данных" if army_value == null else str(army_value)
	var leadership_text := "\n\nРУКОВОДСТВО И АРМИЯ\nЛидер: %s\nАрмия: %s\nСложность: выберешь перед стартом" % [leader_name, army_text]
	country_info_label.text = result + leadership_text

func _start_game() -> void:
	if selected_country_profile.is_empty():
		return
	var dialog := ConfirmationDialog.new()
	dialog.title = "НАСТРОЙКИ КАМПАНИИ"
	dialog.dialog_text = "Выбери сложность ИИ и степень историчности."
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	var difficulty_label := Label.new()
	difficulty_label.text = "Сложность ИИ"
	content.add_child(difficulty_label)
	var difficulty := OptionButton.new()
	difficulty.add_item("Лёгкая", 0)
	difficulty.add_item("Нормальная", 1)
	difficulty.add_item("Сложная", 2)
	difficulty.select(1)
	content.add_child(difficulty)
	var history_label := Label.new()
	history_label.text = "Историчность"
	content.add_child(history_label)
	var historicity := OptionButton.new()
	historicity.add_item("Историческая", 0)
	historicity.add_item("Свободная", 1)
	historicity.select(0)
	content.add_child(historicity)
	dialog.add_child(content)
	dialog.confirmed.connect(func():
		GameState.pending_difficulty = ["easy", "normal", "hard"][difficulty.selected]
		GameState.pending_historicity = ["historical", "sandbox"][historicity.selected]
		GameState.start_new_game(selected_country_profile, country_profiles)
		get_tree().change_scene_to_file(GAME_SCENE)
	)
	add_child(dialog)
	dialog.popup_centered(Vector2i(520, 260))

func _country_flag(country_code: String) -> String:
	var code := country_code.to_upper()
	if code.length() != 2:
		return "⚑"
	var first := code.unicode_at(0)
	var second := code.unicode_at(1)
	if first < 65 or first > 90 or second < 65 or second > 90:
		return "⚑"
	return String.chr(0x1F1E6 + first - 65) + String.chr(0x1F1E6 + second - 65)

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
	for index in range(raw.length()):
		if index > 0 and (raw.length() - index) % 3 == 0:
			result += " "
		result += raw.substr(index, 1)
	return result

func _zoom_in() -> void:
	map_canvas.call("zoom_in")

func _zoom_out() -> void:
	map_canvas.call("zoom_out")

func _reset_map() -> void:
	map_canvas.call("reset_view")
