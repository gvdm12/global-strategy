extends Control

const MAIN_MENU_SCENE := "res://MainMenu.tscn"
const CITIES_PATH := "res://Data/world_cities.json"
const MAP_CANVAS_SCRIPT = preload("res://Scripts/map_canvas.gd")
const BUILDING_OPTIONS: Array[Dictionary] = [
	{"id":"road", "name":"Дороги и транспорт", "category":"Инфраструктура", "cost":120.0, "income":1.0, "upkeep":0.4, "description":"Повышает инфраструктуру и доступность городов."},
	{"id":"housing", "name":"Жилой квартал", "category":"Для населения", "cost":150.0, "income":1.8, "upkeep":0.5, "description":"Улучшает жилищные условия и настроение жителей."},
	{"id":"hospital", "name":"Больница", "category":"Для населения", "cost":190.0, "income":0.0, "upkeep":1.0, "description":"Повышает качество медицинской помощи."},
	{"id":"school", "name":"Школа", "category":"Образование", "cost":130.0, "income":0.0, "upkeep":0.6, "description":"Развивает базовое образование."},
	{"id":"university", "name":"Университет", "category":"Образование и наука", "cost":260.0, "income":0.7, "upkeep":1.2, "description":"Ускоряет развитие человеческого капитала."},
	{"id":"factory", "name":"Промышленное предприятие", "category":"Экономика", "cost":280.0, "income":5.0, "upkeep":1.5, "description":"Увеличивает промышленный потенциал."},
	{"id":"power", "name":"Энергетический объект", "category":"Инфраструктура", "cost":240.0, "income":2.8, "upkeep":0.8, "description":"Укрепляет энергетическую инфраструктуру."},
	{"id":"research", "name":"Научный центр", "category":"Наука", "cost":230.0, "income":0.3, "upkeep":0.9, "description":"Поддерживает научные исследования."},
	{"id":"civil_protection", "name":"Центр гражданской защиты", "category":"Безопасность населения", "cost":210.0, "income":0.0, "upkeep":0.5, "description":"Поддерживает готовность служб помощи и защиту жителей."},
	{"id":"farm", "name":"Агрокомплекс", "category":"Сельское хозяйство", "cost":200.0, "income":3.2, "upkeep":0.6, "description":"Повышает продовольственное производство и даёт доход."},
	{"id":"port", "name":"Морской порт", "category":"Торговля и логистика", "cost":350.0, "income":4.5, "upkeep":1.3, "description":"Развивает торговлю и логистику прибрежных регионов."},
	{"id":"fortification", "name":"Оборонительное сооружение", "category":"Защита региона", "cost":240.0, "income":0.0, "upkeep":1.0, "description":"Повышает условный оборонительный рейтинг региона."},
	{"id":"barracks", "name":"Военный городок", "category":"Военная инфраструктура", "cost":300.0, "income":0.0, "upkeep":1.1, "description":"Снижает стоимость формирования армий в городе."},
	{"id":"railway", "name":"Железнодорожный узел", "category":"Транспорт", "cost":360.0, "income":2.2, "upkeep":1.4, "description":"Улучшает гражданские перевозки и связь между городами."},
	{"id":"water_utility", "name":"Водоочистная станция", "category":"Коммунальная инфраструктура", "cost":210.0, "income":0.4, "upkeep":0.8, "description":"Повышает надёжность водоснабжения и санитарные условия."},
	{"id":"solar_farm", "name":"Солнечная электростанция", "category":"Энергетика", "cost":320.0, "income":3.6, "upkeep":0.9, "description":"Создаёт дополнительную выработку электроэнергии."},
	{"id":"data_center", "name":"Центр обработки данных", "category":"Цифровая экономика", "cost":430.0, "income":4.2, "upkeep":1.8, "description":"Поддерживает цифровые услуги и производительность бизнеса."},
	{"id":"commercial_hub", "name":"Торгово-деловой центр", "category":"Услуги и торговля", "cost":390.0, "income":4.0, "upkeep":1.5, "description":"Развивает внутренний рынок и сектор услуг."},
	{"id":"recycling", "name":"Комплекс переработки отходов", "category":"Экология", "cost":180.0, "income":0.7, "upkeep":0.6, "description":"Снижает экологическую нагрузку и создаёт вторичные ресурсы."}
]

var page_title: Label
var page_body: VBoxContainer
var top_stats: Label
var date_label: Label
var log_body: VBoxContainer
var page_panel: PanelContainer
var map_view: Control
var current_page := "Обзор"
var selected_city: String = ""
var selected_diplomacy_id: String = ""
var selected_region_id: String = ""
var selected_historical_province_id: String = ""
var available_cities: Array[String] = []
var city_populations: Dictionary = {}
var navigation_buttons: Array[Button] = []
var map_mode_buttons: Array[Button] = []
var turn_timer: Timer
var turn_speed := 1
var auto_turn_button: Button
var speed_button: Button

func _number_or(value: Variant, fallback: float) -> float:
	var value_type := typeof(value)
	if value_type == TYPE_INT or value_type == TYPE_FLOAT:
		return value
	if value_type == TYPE_STRING:
		var text_value: String = value
		if text_value.is_valid_float():
			return text_value.to_float()
	return fallback

func _ready() -> void:
	if GameState.country_state == null:
		get_tree().change_scene_to_file(MAIN_MENU_SCENE)
		return
	if not GameState.state_changed.is_connected(_refresh_current_page):
		GameState.state_changed.connect(_refresh_current_page)
	if not Historical4X.campaign_changed.is_connected(_refresh_current_page):
		Historical4X.campaign_changed.connect(_refresh_current_page)
	_load_cities()
	_build_interface()
	_refresh_header()

func _load_cities() -> void:
	var capital := str(GameState.country_profile.get("capital", "Столица"))
	available_cities.append(capital)
	if not FileAccess.file_exists(CITIES_PATH):
		selected_city = capital
		return
	var file := FileAccess.open(CITIES_PATH, FileAccess.READ)
	if file == null:
		selected_city = capital
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY and parsed.has("places"):
		var map_name := str(GameState.country_profile.get("map_name", GameState.country_state.country_name))
		for place in parsed["places"]:
			if typeof(place) != TYPE_DICTIONARY:
				continue
			var country_name := str(place.get("c", ""))
			if country_name == map_name or country_name == GameState.country_state.country_name:
				var city_name := str(place.get("n", ""))
				if city_name != "":
					city_populations[city_name] = maxi(
						roundi(_number_or(place.get("p", null), 0.0)),
						roundi(_number_or(city_populations.get(city_name, 0), 0.0))
					)
					if not available_cities.has(city_name):
						available_cities.append(city_name)
	selected_city = capital

func _build_interface() -> void:
	# The map is the permanent game board. All management pages sit in a readable
	# parchment-and-brass inspector beside the navigation rail.
	map_view = Control.new()
	map_view.set_script(MAP_CANVAS_SCRIPT)
	map_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_view.mouse_filter = Control.MOUSE_FILTER_STOP
	map_view.set("selected_country", str(GameState.country_profile.get("map_name", GameState.country_state.country_name)))
	map_view.connect("country_selected", _on_campaign_country_selected)
	map_view.connect("regions_loaded", _on_regions_loaded)
	map_view.connect("region_selected", _on_region_selected)
	map_view.connect("historical_province_selected", _on_historical_province_selected)
	map_view.connect("empty_space_clicked", _on_map_empty_space_clicked)
	add_child(map_view)

	var header := PanelContainer.new()
	header.set_anchors_preset(Control.PRESET_TOP_WIDE)
	header.offset_left = 14
	header.offset_top = 12
	header.offset_right = -14
	header.offset_bottom = 76
	header.mouse_filter = Control.MOUSE_FILTER_STOP
	_apply_panel_style(header, "#17252b", "#9b8455")
	add_child(header)
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 14)
	header.add_child(header_row)
	var identity := VBoxContainer.new()
	identity.custom_minimum_size.x = 190
	identity.add_child(_label(GameState.country_state.country_name.to_upper(), 17, "#f2ead8"))
	date_label = _label("", 10, "#d0bd8e")
	identity.add_child(date_label)
	header_row.add_child(identity)
	var stats_panel := PanelContainer.new()
	stats_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_panel_style(stats_panel, "#202f34", "#4d6060")
	header_row.add_child(stats_panel)
	top_stats = _label("", 11, "#e9e1cf")
	top_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_stats.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_stats.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	stats_panel.add_child(top_stats)

	var advance_button := _button("СЛЕДУЮЩИЙ ХОД  ▶")
	advance_button.custom_minimum_size = Vector2(150, 40)
	advance_button.tooltip_text = "Продвинуть кампанию на один месяц"
	advance_button.pressed.connect(func(): GameState.advance_turn())
	header_row.add_child(advance_button)
	auto_turn_button = _button("▶ АВТО")
	auto_turn_button.custom_minimum_size = Vector2(94, 40)
	auto_turn_button.tooltip_text = "Запустить автоход или поставить игру на паузу"
	auto_turn_button.pressed.connect(_toggle_auto_turns)
	header_row.add_child(auto_turn_button)
	speed_button = _button("x1")
	speed_button.custom_minimum_size = Vector2(48, 40)
	speed_button.tooltip_text = "Изменить скорость автоматического хода"
	speed_button.pressed.connect(_cycle_turn_speed)
	header_row.add_child(speed_button)

	turn_timer = Timer.new()
	turn_timer.wait_time = 3.0
	turn_timer.timeout.connect(func(): GameState.advance_turn())
	add_child(turn_timer)

	var navigation_panel := PanelContainer.new()
	navigation_panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	navigation_panel.offset_left = 14
	navigation_panel.offset_top = 92
	navigation_panel.offset_right = 158
	navigation_panel.offset_bottom = -76
	navigation_panel.custom_minimum_size.x = 144
	navigation_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_apply_panel_style(navigation_panel, "#17252b", "#9b8455")
	add_child(navigation_panel)
	var navigation_column := VBoxContainer.new()
	navigation_column.add_theme_constant_override("separation", 6)
	navigation_panel.add_child(navigation_column)
	navigation_column.add_child(_label("УПРАВЛЕНИЕ ДЕРЖАВОЙ", 10, "#d4bd86"))
	navigation_column.add_child(HSeparator.new())
	var navigation_scroll := ScrollContainer.new()
	navigation_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	navigation_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	navigation_column.add_child(navigation_scroll)
	var navigation := VBoxContainer.new()
	navigation.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	navigation.add_theme_constant_override("separation", 5)
	navigation_scroll.add_child(navigation)
	for page in ["Обзор", "Рейтинг", "Политика", "Экономика", "Города", "Регионы", "Строительство", "Армия", "Дипломатия", "Исследования", "Историческая 4X", "Сценарии", "Руководство"]:
		var nav_button := _button(page)
		nav_button.toggle_mode = true
		nav_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nav_button.custom_minimum_size.y = 36
		nav_button.add_theme_font_size_override("font_size", 11)
		nav_button.pressed.connect(_show_page.bind(page))
		navigation.add_child(nav_button)
		navigation_buttons.append(nav_button)
	var nav_spacer := Control.new()
	nav_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	navigation_column.add_child(nav_spacer)
	var back_button := _button("←  ВЫБОР СТРАНЫ")
	back_button.custom_minimum_size.y = 38
	back_button.pressed.connect(func(): get_tree().change_scene_to_file("res://WorldMap.tscn"))
	navigation_column.add_child(back_button)

	# IMPORTANT: LEFT_WIDE anchors are required here. TOP_LEFT made the bottom
	# offset negative and collapsed the inspector, leaving only its heading visible.
	page_panel = PanelContainer.new()
	page_panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	var panel_width := clampf(get_viewport_rect().size.x * 0.205, 285.0, 325.0)
	page_panel.offset_left = 168
	page_panel.offset_top = 92
	page_panel.offset_right = 168.0 + panel_width
	page_panel.offset_bottom = -76
	page_panel.custom_minimum_size = Vector2(panel_width, 0)
	page_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_apply_panel_style(page_panel, "#202f34", "#a58b59")
	add_child(page_panel)
	var panel_column := VBoxContainer.new()
	panel_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel_column.add_theme_constant_override("separation", 8)
	page_panel.add_child(panel_column)
	var panel_header := HBoxContainer.new()
	panel_column.add_child(panel_header)
	page_title = _label("ОБЗОР", 16, "#e8d5a5")
	page_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_header.add_child(page_title)
	var close_button := _button("✕")
	close_button.custom_minimum_size = Vector2(32, 30)
	close_button.tooltip_text = "Скрыть панель и показать карту"
	close_button.pressed.connect(func():
		page_panel.visible = false
		current_page = "Карта"
	)
	panel_header.add_child(close_button)
	panel_column.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	panel_column.add_child(scroll)
	page_body = VBoxContainer.new()
	page_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_body.add_theme_constant_override("separation", 9)
	page_body.custom_minimum_size.x = panel_width - 30.0
	scroll.add_child(page_body)
	page_panel.visible = true

	var event_bar := PanelContainer.new()
	event_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	event_bar.offset_left = 168
	event_bar.offset_top = -72
	event_bar.offset_right = -14
	event_bar.offset_bottom = -44
	event_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_panel_style(event_bar, "#17252b", "#746343")
	add_child(event_bar)
	log_body = VBoxContainer.new()
	log_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	event_bar.add_child(log_body)
	_refresh_log()

	var modes_panel := PanelContainer.new()
	modes_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	modes_panel.offset_left = 168
	modes_panel.offset_top = -40
	modes_panel.offset_right = -14
	modes_panel.offset_bottom = -8
	modes_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_apply_panel_style(modes_panel, "#17252b", "#9b8455")
	add_child(modes_panel)
	var modes_row := HBoxContainer.new()
	modes_row.add_theme_constant_override("separation", 5)
	modes_panel.add_child(modes_row)
	for mode_data in [
		{"label":"ПОЛИТИКА", "mode":"political"},
		{"label":"НАСЕЛЕНИЕ", "mode":"population"},
		{"label":"ЭКОНОМИКА", "mode":"economy"},
		{"label":"РАЗВИТИЕ", "mode":"development"},
		{"label":"ДИПЛОМАТИЯ", "mode":"diplomacy"},
		{"label":"ВЛАДЕНИЕ", "mode":"ownership"}
	]:
		var mode_button := _button(str(mode_data["label"]))
		mode_button.toggle_mode = true
		mode_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mode_button.custom_minimum_size.y = 27
		mode_button.add_theme_font_size_override("font_size", 9)
		mode_button.set_meta("map_mode", str(mode_data["mode"]))
		mode_button.pressed.connect(_select_map_mode.bind(str(mode_data["mode"])))
		modes_row.add_child(mode_button)
		map_mode_buttons.append(mode_button)
	_select_map_mode("political")

	var zoom_panel := PanelContainer.new()
	zoom_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	zoom_panel.offset_left = -60
	zoom_panel.offset_top = -150
	zoom_panel.offset_right = -12
	zoom_panel.offset_bottom = -48
	zoom_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_apply_panel_style(zoom_panel, "#17252b", "#9b8455")
	add_child(zoom_panel)
	var zoom_column := VBoxContainer.new()
	zoom_column.add_theme_constant_override("separation", 3)
	zoom_panel.add_child(zoom_column)
	for zoom_entry in [{"text":"+","tip":"Приблизить"},{"text":"−","tip":"Отдалить"},{"text":"◎","tip":"Показать весь мир"}]:
		var zoom_button := _button(str(zoom_entry["text"]))
		zoom_button.custom_minimum_size = Vector2(34, 29)
		zoom_button.tooltip_text = str(zoom_entry["tip"])
		if zoom_entry["text"] == "+":
			zoom_button.pressed.connect(func(): map_view.call("zoom_in"))
		elif zoom_entry["text"] == "−":
			zoom_button.pressed.connect(func(): map_view.call("zoom_out"))
		else:
			zoom_button.pressed.connect(func(): map_view.call("reset_view"))
		zoom_column.add_child(zoom_button)

	_show_page("Обзор")

func _show_page(page: String) -> void:
	if page_body == null:
		return
	current_page = page
	for nav_button in navigation_buttons:
		nav_button.button_pressed = nav_button.text == page
	page_panel.visible = true
	page_title.text = page.to_upper()
	for child in page_body.get_children():
		page_body.remove_child(child)
		child.queue_free()
	match page:
		"Карта":
			page_panel.visible = false
		"Обзор":
			_build_overview()
		"Рейтинг":
			_build_world_ranking()
		"Политика":
			_build_politics()
		"Экономика":
			_build_economy()
		"Города":
			_build_cities()
		"Регионы":
			_build_regions()
		"Строительство":
			_build_construction()
		"Армия":
			_build_army()
		"Дипломатия":
			_build_diplomacy()
		"Исследования":
			_build_research()
		"Историческая 4X":
			_build_historical_4x()
		"Сценарии":
			_build_scenarios()
		"Руководство":
			_build_guide()
	_style_page_controls(page_body)
	_refresh_header()

func _style_page_controls(root: Node) -> void:
	for child in root.get_children():
		if child is LineEdit:
			var input_style := StyleBoxFlat.new()
			input_style.bg_color = Color("#17262b")
			input_style.border_color = Color("#776849")
			input_style.set_border_width_all(1)
			input_style.set_corner_radius_all(2)
			input_style.content_margin_left = 9
			input_style.content_margin_right = 9
			input_style.content_margin_top = 6
			input_style.content_margin_bottom = 6
			var focus_style := input_style.duplicate()
			focus_style.border_color = Color("#d5bd85")
			child.add_theme_stylebox_override("normal", input_style)
			child.add_theme_stylebox_override("focus", focus_style)
			child.add_theme_stylebox_override("read_only", input_style)
			child.add_theme_color_override("font_color", Color("#eee7d6"))
			child.add_theme_color_override("font_placeholder_color", Color("#87938d"))
			child.add_theme_color_override("caret_color", Color("#e0c58d"))
			child.add_theme_color_override("selection_color", Color("#78623e"))
		elif child is OptionButton:
			var option_style := StyleBoxFlat.new()
			option_style.bg_color = Color("#26383c")
			option_style.border_color = Color("#8b7650")
			option_style.set_border_width_all(1)
			option_style.set_corner_radius_all(2)
			option_style.content_margin_left = 8
			option_style.content_margin_right = 8
			option_style.content_margin_top = 5
			option_style.content_margin_bottom = 5
			var option_hover := option_style.duplicate()
			option_hover.bg_color = Color("#3a4d4b")
			option_hover.border_color = Color("#d5bd85")
			child.add_theme_stylebox_override("normal", option_style)
			child.add_theme_stylebox_override("hover", option_hover)
			child.add_theme_stylebox_override("pressed", option_hover)
			child.add_theme_color_override("font_color", Color("#eee7d6"))
			child.add_theme_color_override("font_hover_color", Color("#fff8e8"))
			child.add_theme_color_override("font_pressed_color", Color("#f0d8a1"))
		elif child is ProgressBar:
			var progress_bg := StyleBoxFlat.new()
			progress_bg.bg_color = Color("#142329")
			progress_bg.border_color = Color("#756343")
			progress_bg.set_border_width_all(1)
			progress_bg.set_corner_radius_all(2)
			var progress_fill := StyleBoxFlat.new()
			progress_fill.bg_color = Color("#9a8151")
			progress_fill.set_corner_radius_all(2)
			child.add_theme_stylebox_override("background", progress_bg)
			child.add_theme_stylebox_override("fill", progress_fill)
		_style_page_controls(child)

func _build_historical_4x() -> void:
	if not Historical4X.initialized:
		page_body.add_child(_label("Сценарий 1936 не инициализирован. Начни новую кампанию через выбор государства.", 12, "#d0bd8e"))
		return
	var campaign: Dictionary = Historical4X.state
	var resources: Dictionary = campaign.get("resources", {})
	var era_name := str(campaign.get("era", "industrial")).to_upper()
	var overview := _card("МИРОВОЙ ПОРЯДОК • %04d / %02d" % [int(campaign.get("year", 1936)), int(campaign.get("month", 1))])
	overview.add_child(_label("%s  •  ЭПОХА: %s" % [str(campaign.get("player_name", "")), era_name], 12, "#e8d5a5"))
	overview.add_child(_label("Провинции: %d / %d   •   Стабильность: %+d   •   Престиж: %d" % [int(campaign.get("owned_provinces", 0)), campaign.get("provinces", []).size(), int(campaign.get("stability", 0)), int(campaign.get("prestige", 0))], 11, "#d5d9cd"))
	overview.add_child(_label("Золото: %.1f   •   Продовольствие: %.1f   •   Материалы: %.1f   •   Наука: %.1f" % [float(resources.get("gold", 0.0)), float(resources.get("food", 0.0)), float(resources.get("materials", 0.0)), float(campaign.get("science", 0.0))], 10, "#c7d0c8"))
	var economy: Dictionary = campaign.get("last_economy", {})
	overview.add_child(_label("Последний баланс: %+.1f  •  Доход: %.1f  •  Содержание: %.1f" % [float(economy.get("balance", 0.0)), float(economy.get("income", 0.0)), float(economy.get("upkeep", 0.0))], 10, "#c7d0c8"))
	var military_report := str(campaign.get("last_military_report", ""))
	if not military_report.is_empty():
		overview.add_child(_label("ВОЕННЫЙ ОТЧЁТ: " + military_report, 10, "#e5c98d"))
	var event_report := str(campaign.get("last_event_report", ""))
	if not event_report.is_empty():
		overview.add_child(_label("ПОСЛЕДНЕЕ РЕШЕНИЕ: " + event_report, 10, "#c7d0c8"))
	var event_data: Dictionary = campaign.get("pending_event", {})
	if not event_data.is_empty():
		var event_card := _card("СОБЫТИЕ • " + str(event_data.get("name", ""))
		)
		event_card.add_child(_label(str(event_data.get("description", "")), 11, "#d0d9d2"))
		var options: Array = event_data.get("options", [])
		for i in range(options.size()):
			var option: Dictionary = options[i]
			var option_button := _button(str(option.get("text", "Решение")))
			option_button.pressed.connect(_resolve_4x_event.bind(i))
			event_card.add_child(option_button)
	var spirit := _card("НАЦИОНАЛЬНЫЙ ДУХ")
	spirit.add_child(_label("Выбери одно направление национального развития. Выбор задаёт долгосрочный курс государства.", 10, "#aebfbd"))
	var spirit_choices: Array = campaign.get("national_spirit_choices", [])
	for choice in [{"id":"unity","name":"Национальное единство"},{"id":"industrial_drive","name":"Индустриальный рывок"},{"id":"diplomatic_balance","name":"Дипломатический баланс"}]:
		var choice_id := str(choice["id"])
		var spirit_button := _button(str(choice["name"]) + ("  ✓" if spirit_choices.has(choice_id) else ""))
		spirit_button.disabled = not spirit_choices.is_empty()
		spirit_button.pressed.connect(_choose_4x_spirit.bind(choice_id))
		spirit.add_child(spirit_button)
	var economy_controls := _card("ЭКОНОМИКА И ГОСУДАРСТВЕННЫЙ БЮДЖЕТ")
	var last_economy: Dictionary = campaign.get("last_economy", {})
	economy_controls.add_child(_label("Население: %.1f млн • регионов: %d" % [float(campaign.get("population", 0.0)), int(campaign.get("owned_provinces", 0))], 10, "#c7d0c8"))
	economy_controls.add_child(_label("Доход: %.1f • расходы: %.1f • баланс: %+.1f" % [float(last_economy.get("income", 0.0)), float(last_economy.get("upkeep", 0.0)), float(last_economy.get("balance", 0.0))], 10, "#e4e9e1"))
	economy_controls.add_child(_label("Налоги: %d%%" % roundi(float(campaign.get("tax_rate", 15.0))), 10, "#d9c58f"))
	var tax_slider := HSlider.new()
	tax_slider.min_value = 5
	tax_slider.max_value = 35
	tax_slider.step = 1
	tax_slider.value = float(campaign.get("tax_rate", 15.0))
	tax_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	economy_controls.add_child(tax_slider)
	var tax_apply := _button("ПРИМЕНИТЬ НАЛОГОВУЮ СТАВКУ")
	tax_apply.pressed.connect(func(): Historical4X.set_tax_rate(tax_slider.value))
	economy_controls.add_child(tax_apply)
	for budget in [
		{"id":"education","name":"Образование"},
		{"id":"healthcare","name":"Здравоохранение"},
		{"id":"infrastructure","name":"Инфраструктура"},
		{"id":"defense","name":"Оборона"},
		{"id":"social","name":"Социальная политика"}
	]:
		var budget_id := str(budget["id"])
		var budget_row := VBoxContainer.new()
		budget_row.add_child(_label("%s • %.1f ед./мес." % [str(budget["name"]), float(campaign.get(budget_id + "_budget", 0.0))], 10, "#c7d0c8"))
		var budget_slider := HSlider.new()
		budget_slider.min_value = 0
		budget_slider.max_value = 30
		budget_slider.step = 1
		budget_slider.value = float(campaign.get(budget_id + "_budget", 0.0))
		budget_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		budget_row.add_child(budget_slider)
		var budget_apply := _button("ИЗМЕНИТЬ ФИНАНСИРОВАНИЕ")
		budget_apply.pressed.connect(func(): Historical4X.set_budget(budget_id, budget_slider.value))
		budget_row.add_child(budget_apply)
		economy_controls.add_child(budget_row)
	economy_controls.add_child(_label("Производство за месяц: продовольствие %.1f • материалы %.1f • нефть %.1f • уголь %.1f" % [float(last_economy.get("food_produced", 0.0)), float(last_economy.get("materials_produced", 0.0)), float(last_economy.get("oil_produced", 0.0)), float(last_economy.get("coal_produced", 0.0))], 10, "#aebfbd"))
	economy_controls.add_child(_label("Потребление продовольствия: %.1f • содержание армии: %.1f" % [float(last_economy.get("food_consumed", 0.0)), float(last_economy.get("army_upkeep", 0.0))], 10, "#aebfbd"))
	var research := _card("ТЕХНОЛОГИИ")
	var active_tech := str(campaign.get("active_technology", ""))
	research.add_child(_label("Текущее исследование: %s  •  %.1f очков" % [active_tech if not active_tech.is_empty() else "не выбрано", float(campaign.get("research_progress", 0.0))], 10, "#c7d0c8"))
	var completed: Array = campaign.get("completed_technologies", [])
	var tech_count := 0
	for tech in Historical4X.data.get("technologies", []):
		if str(tech.get("era", "")) != str(campaign.get("era", "industrial")) or completed.has(str(tech.get("id", ""))):
			continue
		var technology_id := str(tech.get("id", ""))
		var branch_name := str(tech.get("branch", ""))
		var tech_available := Historical4X.is_technology_available(technology_id)
		var tech_button := _button("%s  •  %d науки  •  %s" % [str(tech.get("name", "")), int(tech.get("cost", 0)), branch_name.to_upper()])
		tech_button.disabled = not active_tech.is_empty() or not tech_available
		tech_button.tooltip_text = str(tech.get("description", "")) + ("\nСначала изучи предыдущую технологию этой ветви." if not tech_available else "")
		tech_button.pressed.connect(_start_4x_research.bind(technology_id))
		research.add_child(tech_button)
		tech_count += 1
	var politics := _card("ЗАКОНЫ И ФРАКЦИИ")
	var factions: Dictionary = campaign.get("factions", {})
	politics.add_child(_label("Знать: %.0f%%  •  Купцы: %.0f%%  •  Народ: %.0f%%" % [float(factions.get("nobility", 0.0)), float(factions.get("merchants", 0.0)), float(factions.get("people", 0.0))], 10, "#c7d0c8"))
	politics.add_child(_label("Государственный контроль: %.0f/100 • доверие: %d/100 • счастье: %d/100" % [float(campaign.get("state_control", 45.0)), int(campaign.get("government_trust", 50)), int(campaign.get("happiness", 55))], 10, "#d9c58f"))
	politics.add_child(_label("Законы имеют постоянные экономические и общественные последствия. Отмена закона не возвращает первоначальные расходы.", 9, "#aebfbd"))
	var active_laws: Array = campaign.get("active_laws", [])
	var law_count := 0
	for law in Historical4X.data.get("laws", []):
		var law_id := str(law.get("id", ""))
		var law_cost := float(law.get("cost", 0.0))
		var law_active := active_laws.has(law_id)
		var law_button := _button(("%s  •  %s  •  %g золота" % [str(law.get("name", "")), "ВКЛ" if law_active else "ВЫКЛ", law_cost]))
		law_button.tooltip_text = str(law.get("effect", ""))
		law_button.disabled = not law_active and float(resources.get("gold", 0.0)) < law_cost
		law_button.pressed.connect(_toggle_4x_law.bind(law_id))
		politics.add_child(law_button)
		law_count += 1
	var diplomacy := _card("ДИПЛОМАТИЯ")
	for relation in campaign.get("relations", []):
		if typeof(relation) != TYPE_DICTIONARY:
			continue
		var relation_name := str(relation.get("name", ""))
		diplomacy.add_child(_label("%s  •  %s  •  доверие %d/100" % [relation_name, str(relation.get("status", "peace")), int(relation.get("trust", 50))], 10, "#c7d0c8"))
		diplomacy.add_child(_label("Стратегия ИИ: %s • казна %.1f • промышленность %.0f • армий %d" % [str(relation.get("ai_strategy", "balanced")), float(relation.get("ai_treasury", 0.0)), float(relation.get("ai_industry", relation.get("power", 40.0))), int(relation.get("ai_armies", 0))], 9, "#aebfbd"))
		diplomacy.add_child(_label("Последнее решение ИИ: " + str(relation.get("ai_last_action", "нет данных")), 9, "#d9c58f"))
		var ai_law_names: Array = []
		for ai_law_id in relation.get("ai_active_laws", []):
			for known_law in Historical4X.data.get("laws", []):
				if str(known_law.get("id", "")) == str(ai_law_id):
					ai_law_names.append(str(known_law.get("name", ai_law_id)))
					break
		var ai_government_names := {"parliamentary":"парламентское","authoritarian":"авторитарное","technocratic":"технократическое"}
		diplomacy.add_child(_label("Правительство ИИ: %s • налоги %.0f%% • счастье %.0f/100 • недовольство %.0f/100" % [str(ai_government_names.get(str(relation.get("ai_government_form", "parliamentary")), "неизвестное")), float(relation.get("ai_tax_rate", 15.0)), float(relation.get("ai_happiness", 65.0)), float(relation.get("ai_unrest", 35.0))], 9, "#b8c8c6"))
		diplomacy.add_child(_label("Влияние армии: %.1f/100 • идеология правительства: %s" % [float(relation.get("ai_military_influence", 28.0)), Politics4X.ideology_name(str(relation.get("ai_government_ideology", "social_democracy")))], 9, "#aebfbd"))
		var ai_law_summary := ""
		for ai_law_name in ai_law_names:
			if not ai_law_summary.is_empty():
				ai_law_summary += ", "
			ai_law_summary += str(ai_law_name)
		if ai_law_summary.is_empty():
			ai_law_summary = "пока не приняты"
		diplomacy.add_child(_label("Законы ИИ: " + ai_law_summary, 9, "#aebfbd"))
		var ai_factions: Dictionary = relation.get("ai_factions", {})
		diplomacy.add_child(_label("Фракции ИИ: народ %.0f%% • купцы %.0f%% • знать %.0f%% • правящая: %s • выборы через %d мес." % [float(ai_factions.get("people", 0.0)), float(ai_factions.get("merchants", 0.0)), float(ai_factions.get("nobility", 0.0)), str(relation.get("ai_political_leader", "Народная коалиция")), int(relation.get("ai_months_to_election", 48))], 9, "#aebfbd"))
		var ai_parliament: Dictionary = relation.get("ai_parliament", {})
		var ai_party_support: Dictionary = relation.get("ai_party_support", {})
		var ai_ruling_party := str(relation.get("ai_ruling_party", "social_democrats"))
		diplomacy.add_child(_label("Парламент ИИ: %s • мест в коалиции %d/100 • оппозиция %d" % [Politics4X._party_name(ai_ruling_party), int(ai_parliament.get("majority_seats", 0)), int(ai_parliament.get("opposition_seats", 0))], 9, "#d9c58f"))
		diplomacy.add_child(_label("Партии ИИ: социал-дем. %.0f%% • либералы %.0f%% • консерваторы %.0f%% • национальный блок %.0f%% • аграрии %.0f%%" % [float(ai_party_support.get("social_democrats", 0.0)), float(ai_party_support.get("liberals", 0.0)), float(ai_party_support.get("conservatives", 0.0)), float(ai_party_support.get("nationalists", 0.0)), float(ai_party_support.get("agrarians", 0.0))], 9, "#aebfbd"))
		var ai_cabinet: Dictionary = relation.get("ai_cabinet", {})
		diplomacy.add_child(_label("Кабинет ИИ: экономика %d/3 • внутренние дела %d/3 • дипломатия %d/3 • оборона %d/3" % [int(ai_cabinet.get("economy", {}).get("skill", 0)), int(ai_cabinet.get("interior", {}).get("skill", 0)), int(ai_cabinet.get("foreign", {}).get("skill", 0)), int(ai_cabinet.get("defense", {}).get("skill", 0))], 9, "#aebfbd"))

		if bool(relation.get("ai_political_crisis", false)):
			diplomacy.add_child(_label("У ИИ политический кризис — кабинет пытается его урегулировать.", 9, "#e5a078"))
		elif str(relation.get("ai_government_form", "parliamentary")) == "authoritarian" and float(relation.get("ai_military_influence", 28.0)) >= 70.0:
			diplomacy.add_child(_label("В стране усилилась роль военного руководства после политического кризиса.", 9, "#e5a078"))
		var target_id := str(relation.get("id", ""))
		diplomacy.add_child(_label("Напряжённость: %d/100  •  Давление у границ: %d  •  Риск войны: %s" % [int(relation.get("tension", 0)), int(relation.get("border_pressure", 0)), "ВЫСОКИЙ" if bool(relation.get("war_risk", false)) else "низкий"], 9, "#e4c98c"))
		diplomacy.add_child(_label("Соперничество: %s  •  Территориальные претензии: %d" % ["да" if bool(relation.get("rivalry", false)) else "нет", relation.get("claims", []).size()], 9, "#aebfbd"))
		var improve_button := _button("Улучшить отношения (5 золота): " + relation_name)
		improve_button.disabled = str(relation.get("status", "peace")) == "war" or float(resources.get("gold", 0.0)) < 5.0
		improve_button.pressed.connect(_improve_4x_relations.bind(target_id))
		diplomacy.add_child(improve_button)
		var insult_button := _button("Оскорбить государство: " + relation_name)
		insult_button.disabled = str(relation.get("status", "peace")) == "war"
		insult_button.pressed.connect(_insult_4x_country.bind(target_id))
		diplomacy.add_child(insult_button)
		var rivalry_button := _button("Объявить стратегическое соперничество: " + relation_name)
		rivalry_button.disabled = bool(relation.get("rivalry", false)) or str(relation.get("status", "peace")) == "war"
		rivalry_button.pressed.connect(_rival_4x_country.bind(target_id))
		diplomacy.add_child(rivalry_button)
		var claim_select := OptionButton.new()
		claim_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var claim_count := 0
		for province_value in campaign.get("provinces", []):
			if typeof(province_value) == TYPE_DICTIONARY and str(province_value.get("owner", "")) == target_id:
				claim_select.add_item(str(province_value.get("name", province_value.get("id", "Провинция"))))
				claim_select.set_item_metadata(claim_count, str(province_value.get("id", "")))
				claim_count += 1
		claim_select.disabled = claim_count == 0
		if claim_count > 0:
			claim_select.select(0)
		diplomacy.add_child(claim_select)
		var claim_button := _button("Заявить территориальную претензию: " + relation_name)
		claim_button.disabled = claim_count == 0 or str(relation.get("status", "peace")) == "war"
		claim_button.pressed.connect(func():
			if claim_select.item_count > 0 and claim_select.selected >= 0:
				_claim_4x_territory(target_id, str(claim_select.get_item_metadata(claim_select.selected)))
		)
		diplomacy.add_child(claim_button)
		var trade_button := _button("Торговое соглашение: " + relation_name)
		trade_button.pressed.connect(_diplomacy_4x_action.bind(target_id, "trade"))
		diplomacy.add_child(trade_button)
		var pact_button := _button("Пакт о ненападении: " + relation_name)
		pact_button.disabled = bool(relation.get("non_aggression", false)) or str(relation.get("status", "peace")) == "war"
		pact_button.pressed.connect(_diplomacy_4x_action.bind(target_id, "non_aggression"))
		diplomacy.add_child(pact_button)
		var alliance_button := _button("Предложить союз: " + relation_name)
		alliance_button.disabled = int(relation.get("trust", 50)) < 65 or str(relation.get("status", "peace")) != "peace" or not bool(relation.get("non_aggression", false))
		alliance_button.pressed.connect(_diplomacy_4x_action.bind(target_id, "alliance"))
		diplomacy.add_child(alliance_button)
		var guarantee_button := _button("Гарантировать независимость: " + relation_name)
		guarantee_button.disabled = bool(relation.get("guaranteed", false)) or int(relation.get("trust", 50)) < 50 or str(relation.get("status", "peace")) == "war"
		guarantee_button.pressed.connect(_diplomacy_4x_action.bind(target_id, "guarantee"))
		diplomacy.add_child(guarantee_button)
		var access_button := _button("Договор о военном доступе: " + relation_name)
		access_button.disabled = bool(relation.get("military_access", false)) or int(relation.get("trust", 50)) < 55 or str(relation.get("status", "peace")) == "war"
		access_button.pressed.connect(_diplomacy_4x_action.bind(target_id, "access"))
		diplomacy.add_child(access_button)
		var aid_button := _button("Отправить помощь (8 золота): " + relation_name)
		aid_button.disabled = float(resources.get("gold", 0.0)) < 8.0 or str(relation.get("status", "peace")) == "war"
		aid_button.pressed.connect(_diplomacy_4x_action.bind(target_id, "aid"))
		diplomacy.add_child(aid_button)
		var war_button := _button("Объявить войну: " + relation_name)
		war_button.pressed.connect(_diplomacy_4x_action.bind(target_id, "war"))
		diplomacy.add_child(war_button)
		if str(relation.get("status", "peace")) == "war":
			var peace_button := _button("Переговоры о мире и территориях: " + relation_name)
			peace_button.pressed.connect(_offer_4x_peace.bind(target_id))
			diplomacy.add_child(peace_button)
	var society := _card("НАСЕЛЕНИЕ И ВНУТРЕННЯЯ СТАБИЛЬНОСТЬ")
	var average_happiness := float(campaign.get("happiness", 55.0))
	var national_unrest := float(campaign.get("national_unrest", 45.0))
	society.add_child(_label("Население: %.2f млн • счастье: %.1f/100 • недовольство: %.1f/100" % [float(campaign.get("population", 0.0)), average_happiness, national_unrest], 10, "#e4e9e1"))
	society.add_child(_label("Протесты: %d • беспорядки: %d • повстанческие провинции: %d" % [int(campaign.get("active_protests", 0)), int(campaign.get("active_riots", 0)), int(campaign.get("rebel_provinces", 0))], 10, "#e5c98d"))
	society.add_child(_label(str(campaign.get("last_social_report", "Социальная статистика появится после первого месячного хода.")), 9, "#aebfbd"))
	var emergent_states: Array = campaign.get("emergent_states", [])
	if not emergent_states.is_empty():
		society.add_child(_label("НОВЫЕ НЕЗАВИСИМЫЕ ГОСУДАРСТВА", 10, "#e8d5a5"))
		for emergent_value in emergent_states:
			if typeof(emergent_value) == TYPE_DICTIONARY:
				var emergent: Dictionary = emergent_value
				society.add_child(_label("• %s — %s" % [str(emergent.get("name", emergent.get("id", "Новое государство"))), str(emergent.get("government", "Республика"))], 9, "#c7d0c8"))
	var province_society_count := 0
	for province_value in campaign.get("provinces", []):
		if typeof(province_value) != TYPE_DICTIONARY:
			continue
		var social_province: Dictionary = province_value
		if str(social_province.get("owner", "")) != str(campaign.get("player_id", "")):
			continue
		var civil_state := str(social_province.get("civil_unrest_state", "calm"))
		var civil_label := "Спокойно"
		if civil_state == "protest":
			civil_label = "Протесты"
		elif civil_state == "riot":
			civil_label = "Беспорядки"
		elif civil_state == "rebellion":
			civil_label = "Восстание"
		society.add_child(_label("%s • счастье %.0f • недовольство %.0f • %s" % [str(social_province.get("name", social_province.get("id", "Провинция"))), float(social_province.get("happiness", average_happiness)), float(social_province.get("unrest", 0.0)), civil_label], 9, "#c7d0c8"))
		province_society_count += 1
		if province_society_count >= 8:
			break
	var news_card := _card("МИРОВЫЕ НОВОСТИ")
	var world_news: Array = campaign.get("world_news", [])
	if world_news.is_empty():
		news_card.add_child(_label("Пока нет опубликованных дипломатических новостей. События будут появляться по мере развития отношений и конфликтов.", 10, "#aebfbd"))
	else:
		for news_value in world_news.slice(0, 8):
			if typeof(news_value) != TYPE_DICTIONARY:
				continue
			news_card.add_child(_label("%02d.%02d.%d  •  %s" % [int(news_value.get("turn", 1)), int(news_value.get("month", 1)), int(news_value.get("year", 1936)), str(news_value.get("headline", "Новость"))], 10, "#e8d5a5"))
			news_card.add_child(_label(str(news_value.get("body", "")), 9, "#c7d0c8"))
	var army := _card("ВОЕННЫЕ СИЛЫ")
	var unit_count := 0
	for unit in Historical4X.data.get("units", []):
		if str(unit.get("era", "")) != str(campaign.get("era", "industrial")):
			continue
		var unit_button := _button("Нанять: %s  •  золото %d" % [str(unit.get("name", "")), int(unit.get("cost", 0))])
		unit_button.pressed.connect(_recruit_4x_unit.bind(str(unit.get("id", ""))))
		army.add_child(unit_button)
		unit_count += 1
	var movement := _card("ПЕРЕДВИЖЕНИЕ АРМИЙ ПО ПРОВИНЦИЯМ")
	movement.add_child(_label("Армии перемещаются только в соседние провинции. Для входа на чужую территорию требуется состояние войны. Бой и смена владельца разрешаются при завершении месячного хода.", 10, "#aebfbd"))
	var campaign_armies: Array = campaign.get("armies", [])
	if campaign_armies.is_empty():
		movement.add_child(_label("Армий пока нет. Сформируй подразделение выше.", 10, "#c7d0c8"))
	for army_value in campaign_armies:
		if typeof(army_value) != TYPE_DICTIONARY:
			continue
		var army_data: Dictionary = army_value
		var army_id := int(army_data.get("id", -1))
		var location_id := str(army_data.get("location", ""))
		var location_name := location_id
		for province_value in campaign.get("provinces", []):
			if str(province_value.get("id", "")) == location_id:
				location_name = str(province_value.get("name", location_id))
				break
		var army_row := VBoxContainer.new()
		var supply_label := "снабжается" if bool(army_data.get("supplied", true)) else "без снабжения"
		army_row.add_child(_label("%s • %s • сила %.0f%% • %s • мораль %d" % [str(army_data.get("name", "Армия")), location_name, float(army_data.get("strength", 100.0)), supply_label, int(army_data.get("morale", 60))], 10, "#e4e9e1"))
		var target_select := OptionButton.new()
		target_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var targets: Array = Historical4X.movement_targets(army_id)
		for target_value in targets:
			var target: Dictionary = target_value
			target_select.add_item("%s • %s" % [str(target.get("name", "Провинция")), str(target.get("owner", ""))])
			target_select.set_item_metadata(target_select.get_item_count() - 1, str(target.get("id", "")))
		army_row.add_child(target_select)
		var move_button := _button("ПРИКАЗАТЬ ПЕРЕМЕЩЕНИЕ")
		move_button.disabled = targets.is_empty() or not str(army_data.get("destination", "")).is_empty()
		move_button.pressed.connect(func():
			if target_select.selected >= 0:
				_move_4x_army(army_id, str(target_select.get_item_metadata(target_select.selected)))
		)
		army_row.add_child(move_button)
		var movement_status := str(army_data.get("destination", ""))
		if not movement_status.is_empty():
			army_row.add_child(_label("Приказано следовать в провинцию: " + movement_status, 10, "#d9c58f"))
		movement.add_child(army_row)
	var active_sieges: Array = campaign.get("sieges", [])
	if not active_sieges.is_empty():
		var siege_card := _card("АКТИВНЫЕ ОСАДЫ")
		for siege_value in active_sieges:
			if typeof(siege_value) != TYPE_DICTIONARY:
				continue
			var siege: Dictionary = siege_value
			var siege_name := str(siege.get("province_id", "Провинция"))
			for province_value in campaign.get("provinces", []):
				if str(province_value.get("id", "")) == siege_name:
					siege_name = str(province_value.get("name", siege_name))
					break
			siege_card.add_child(_label("%s • месяц осады %d/%d" % [siege_name, int(siege.get("months", 0)), int(siege.get("duration", 0))], 10, "#d9c58f"))
	var province_card := _card("ПРОВИНЦИИ СЦЕНАРИЯ")
	for province_value in campaign.get("provinces", []):
		if typeof(province_value) != TYPE_DICTIONARY:
			continue
		var province: Dictionary = province_value
		var marker := "★ " if bool(province.get("capital", false)) else ""
		var owner_mark := "НАША" if str(province.get("owner", "")) == str(campaign.get("player_id", "")) else str(province.get("owner", ""))
		var occupation := str(province.get("occupied_by", ""))
		var occupation_text := " • ОККУПИРОВАНО НАМИ" if occupation == str(campaign.get("player_id", "")) else (" • ОККУПИРОВАНО: " + occupation if not occupation.is_empty() else "")
		province_card.add_child(_label("%s%s — %s%s • население %.1f млн • укрепления %d" % [marker, str(province.get("name", "")), owner_mark, occupation_text, float(province.get("population", 0.0)), int(province.get("fort_level", 0))], 9, "#c7d0c8"))
	if not selected_historical_province_id.is_empty():
		for province_value in campaign.get("provinces", []):
			if typeof(province_value) != TYPE_DICTIONARY:
				continue
			var selected_province: Dictionary = province_value
			if str(selected_province.get("id", "")) != selected_historical_province_id:
				continue
			var selected_owner := str(selected_province.get("owner", ""))
			var province_inspector := _card("ВЫБРАННАЯ ПРОВИНЦИЯ • " + str(selected_province.get("name", "")))
			province_inspector.add_child(_label("ID: %s  •  Владелец: %s  •  Население: %.1f млн" % [selected_historical_province_id, selected_owner, float(selected_province.get("population", 0.0))], 11, "#e4e9e1"))
			province_inspector.add_child(_label("Ресурсы: золото %.1f  •  продовольствие %.1f  •  материалы %.1f  •  укрепления %d" % [float(selected_province.get("gold", 0.0)), float(selected_province.get("food", 0.0)), float(selected_province.get("materials", 0.0)), int(selected_province.get("fort_level", 0))], 10, "#c7d0c8"))
			if selected_owner == str(campaign.get("player_id", "")):
				province_inspector.add_child(_label("Эта провинция находится под вашим контролем. Армии можно направлять сюда из соседних областей.", 10, "#d9c58f"))
			else:
				province_inspector.add_child(_label("Чужая территория. Перемещение возможно только при объявленной войне и из соседней провинции.", 10, "#d9c58f"))
			break
	if not selected_historical_province_id.is_empty():
		var selected_build_province: Dictionary = {}
		for province_value in campaign.get("provinces", []):
			if typeof(province_value) == TYPE_DICTIONARY and str(province_value.get("id", "")) == selected_historical_province_id:
				selected_build_province = province_value
				break
		if not selected_build_province.is_empty() and str(selected_build_province.get("owner", "")) == str(campaign.get("player_id", "")):
			var construction_card := _card("СТРОИТЕЛЬСТВО • " + str(selected_build_province.get("name", "")))
			construction_card.add_child(_label("Стоимость оплачивается сразу. Завершение занимает несколько месяцев; каждый объект имеет содержание и меняет показатели провинции.", 10, "#aebfbd"))
			for building in [
				{"id":"farm","name":"Агрокомплекс","cost":"22 золота / 8 материалов"},
				{"id":"factory","name":"Промышленный завод","cost":"35 золота / 18 материалов"},
				{"id":"road","name":"Дорожная сеть","cost":"18 золота / 10 материалов"},
				{"id":"railway","name":"Железнодорожный узел","cost":"32 золота / 20 материалов"},
				{"id":"port","name":"Морской порт","cost":"38 золота / 24 материала"},
				{"id":"university","name":"Университет","cost":"30 золота / 15 материалов"},
				{"id":"fortification","name":"Укрепления","cost":"26 золота / 18 материалов"},
				{"id":"barracks","name":"Казармы","cost":"24 золота / 16 материалов"},
				{"id":"military_base","name":"Военная база","cost":"48 золота / 32 материала"}
			]:
				var build_button := _button("ПОСТРОИТЬ • %s • %s" % [str(building["name"]), str(building["cost"])])
				build_button.pressed.connect(_queue_4x_construction.bind(selected_historical_province_id, str(building["id"])))
				construction_card.add_child(build_button)
			var queue: Array = campaign.get("construction_queue", [])
			for project_value in queue:
				if typeof(project_value) == TYPE_DICTIONARY and str(project_value.get("province_id", "")) == selected_historical_province_id:
					construction_card.add_child(_label("В очереди: %s • осталось %d мес." % [str(project_value.get("name", "Объект")), int(project_value.get("months_remaining", 0))], 10, "#d9c58f"))
	var government := _card("ГОСУДАРСТВЕННОЕ УСТРОЙСТВО")
	var current_government := str(campaign.get("government_form", "parliamentary"))
	var government_names := {"parliamentary":"Парламентская","authoritarian":"Авторитарная","technocratic":"Технократическая"}
	government.add_child(_label("Текущая форма: " + str(government_names.get(current_government, current_government)), 10, "#c7d0c8"))
	government.add_child(_label("Смена формы правления влияет на фракции и показатели. После реформы действует шестимесячный период стабилизации.", 9, "#aebfbd"))
	var government_locked := int(campaign.get("government_change_cooldown", 0)) > 0
	if government_locked:
		government.add_child(_label("До следующей смены: %d мес." % int(campaign.get("government_change_cooldown", 0)), 10, "#d9c58f"))
	for form in [{"id":"parliamentary","name":"Парламентская"},{"id":"authoritarian","name":"Авторитарная"},{"id":"technocratic","name":"Технократическая"}]:
		var form_button := _button(str(form["name"]))
		form_button.disabled = government_locked or current_government == str(form["id"])
		form_button.pressed.connect(_set_4x_government.bind(str(form["id"])))
		government.add_child(form_button)
	var factions_card := _card("ПАРТИИ, ФРАКЦИИ И ВЫБОРЫ")
	var factions: Dictionary = campaign.get("factions", {})
	var ruling_faction := str(campaign.get("ruling_faction", "people"))
	var faction_names := {"people":"Народ","merchants":"Купцы","nobility":"Знать"}
	factions_card.add_child(_label("Правящая коалиция: %s • Руководство: %s" % [str(faction_names.get(ruling_faction, ruling_faction)), str(campaign.get("political_leader", "Народная коалиция"))], 11, "#e4e9e1"))
	factions_card.add_child(_label("Поддержка: народ %.0f%% • купцы %.0f%% • знать %.0f%%" % [float(factions.get("people", 0.0)), float(factions.get("merchants", 0.0)), float(factions.get("nobility", 0.0))], 10, "#c7d0c8"))
	var parliament: Dictionary = campaign.get("parliament", {})
	var party_support: Dictionary = parliament.get("party_support", {})
	var party_seats: Dictionary = parliament.get("seats", {})
	var parliament_status := "ПАРЛАМЕНТ" if str(campaign.get("government_form", "parliamentary")) == "parliamentary" else "ПАРТИЙНАЯ ПОДДЕРЖКА • ПАРЛАМЕНТ ПРИОСТАНОВЛЕН"
	factions_card.add_child(_label("%s • 100 МЕСТ • ПРАВЯЩАЯ КОАЛИЦИЯ: %d • ОПОЗИЦИЯ: %d" % [parliament_status, int(parliament.get("majority_seats", 0)), int(parliament.get("opposition_seats", 0))], 10, "#d9c58f"))
	var cabinet_status := "устойчивое большинство" if int(parliament.get("majority_seats", 0)) >= 51 else "правительство меньшинства"
	var opposition_leader := Politics4X._party_name(str(parliament.get("opposition_leader", "")))
	factions_card.add_child(_label("Статус кабинета: %s • лидер оппозиции: %s • доверие парламента: %d/100" % [cabinet_status, opposition_leader, int(parliament.get("confidence", parliament.get("majority_seats", 0)))], 9, "#b8c8c6"))
	for party in Politics4X._party_definitions():
		var party_id := str(party["id"])
		factions_card.add_child(_label("%s (%s): %.0f%% • %d мест" % [str(party["name"]), str(party["ideology"]), float(party_support.get(party_id, 0.0)), int(party_seats.get(party_id, 0))], 9, "#b8c8c6"))
	var ideology_card := _card("ИДЕОЛОГИИ И ПОЛИТИЧЕСКИЕ ДВИЖЕНИЯ")
	var ideology_support: Dictionary = campaign.get("ideology_support", {})
	var dominant_ideology := str(campaign.get("dominant_ideology", "social_democracy"))
	var government_ideology := str(campaign.get("government_ideology", "social_democracy"))
	var movement := str(campaign.get("active_political_movement", ""))
	ideology_card.add_child(_label("Курс правительства: %s • наиболее влиятельное течение: %s" % [Politics4X.ideology_name(government_ideology), Politics4X.ideology_name(dominant_ideology)], 10, "#e4e9e1"))
	ideology_card.add_child(_label("Давление политических движений: %.0f/100%s" % [float(campaign.get("movement_pressure", 0.0)), " • " + Politics4X.ideology_name(movement) if not movement.is_empty() else ""], 10, "#d9c58f"))
	for ideology in Politics4X.ideology_definitions():
		var ideology_id := str(ideology["id"])
		ideology_card.add_child(_label("%s • %.1f%% — %s" % [str(ideology["name"]), float(ideology_support.get(ideology_id, 0.0)), str(ideology["description"])], 9, "#b8c8c6"))
	var ideology_controls := HBoxContainer.new()
	ideology_controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ideology_select := OptionButton.new()
	ideology_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ideology_ids: Array = []
	for ideology in Politics4X.ideology_definitions():
		ideology_select.add_item(str(ideology["name"]))
		ideology_ids.append(str(ideology["id"]))
	ideology_controls.add_child(ideology_select)
	var ideology_button := _button("УТВЕРДИТЬ КУРС • 10 ЗОЛОТА")
	ideology_button.disabled = float(resources.get("gold", 0.0)) < 10.0 or int(campaign.get("ideology_change_cooldown", 0)) > 0
	ideology_button.pressed.connect(func():
		if ideology_select.selected >= 0 and ideology_select.selected < ideology_ids.size():
			Historical4X.endorse_ideology(ideology_ids[ideology_select.selected])
	)
	ideology_controls.add_child(ideology_button)
	ideology_card.add_child(ideology_controls)
	ideology_card.add_child(_label("Утверждение курса меняет поддержку движений на 12 месяцев. Идеологические течения влияют на внутренние показатели и могут усиливаться из-за войны или недовольства.", 9, "#aebfbd"))
	var cabinet: Dictionary = campaign.get("cabinet", {})
	factions_card.add_child(_label("КАБИНЕТ МИНИСТРОВ • назначение стоит 8 золота", 10, "#d9c58f"))
	var portfolio_specs := [{"id":"economy","name":"Экономика"},{"id":"interior","name":"Внутренние дела"},{"id":"foreign","name":"Иностранные дела"},{"id":"defense","name":"Оборона"}]
	for portfolio_spec in portfolio_specs:
		var portfolio_id := str(portfolio_spec["id"])
		var minister: Dictionary = cabinet.get(portfolio_id, {})
		var minister_name := str(minister.get("name", "Должность вакантна"))
		var minister_skill := int(minister.get("skill", 0))
		factions_card.add_child(_label("%s: %s • квалификация %d/3" % [str(portfolio_spec["name"]), minister_name, minister_skill], 9, "#c7d0c8"))
		var candidate_select := OptionButton.new()
		candidate_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var candidate_ids: Array = []
		var candidate_list := Politics4X.get_minister_candidates(portfolio_id)
		for candidate in candidate_list:
			candidate_select.add_item("%s • %s • %d/3" % [str(candidate["name"]), Politics4X._party_name(str(candidate["party"])), int(candidate["skill"])])
			candidate_ids.append(str(candidate["id"]))
		factions_card.add_child(candidate_select)
		if candidate_select.item_count > 0:
			candidate_select.select(0)
		var appoint_button := _button("НАЗНАЧИТЬ • %s" % str(portfolio_spec["name"]).to_upper())
		appoint_button.disabled = float(resources.get("gold", 0.0)) < 8.0
		appoint_button.pressed.connect(_appoint_selected_4x_minister.bind(portfolio_id, candidate_select, candidate_ids))
		factions_card.add_child(appoint_button)
	var political_event: Dictionary = campaign.get("pending_political_event", {})
	if not political_event.is_empty():
		factions_card.add_child(_label("ПАРЛАМЕНТСКОЕ СОБЫТИЕ: " + str(political_event.get("title", "")), 11, "#e5a078"))
		factions_card.add_child(_label(str(political_event.get("description", "")), 9, "#b8c8c6"))
		for option in political_event.get("options", []):
			var event_button := _button(str(option.get("name", "Принять решение")))
			var event_choice := str(option.get("id", ""))
			var event_costs := {"workers":10.0,"employers":5.0,"audit":8.0,"dismiss":4.0,"schools":12.0,"delay":0.0}
			event_button.disabled = float(resources.get("gold", 0.0)) < float(event_costs.get(event_choice, 0.0))
			event_button.pressed.connect(_resolve_4x_political_event.bind(event_choice))
			factions_card.add_child(event_button)

	factions_card.add_child(_label("До очередных выборов: %d мес. • политическое доверие: %d/100" % [int(campaign.get("months_to_election", 48)), int(campaign.get("government_trust", 50))], 10, "#d9c58f"))
	factions_card.add_child(_label("Легитимность правительства: %.1f/100 • влияние армии: %.1f/100 • смен режима за кампанию: %d" % [float(campaign.get("political_legitimacy", 52.3)), float(campaign.get("military_influence", 30.0)), int(campaign.get("regime_change_count", 0))], 10, "#c7d0c8"))
	if str(campaign.get("government_form", "parliamentary")) == "parliamentary":
		var active_crisis_for_vote: Dictionary = campaign.get("political_crisis", {})
		var confidence_button := _button("ВОТУМ НЕДОВЕРИЯ ПРАВИТЕЛЬСТВУ")
		confidence_button.disabled = int(parliament.get("opposition_seats", 0)) < 51 or not active_crisis_for_vote.is_empty()
		confidence_button.tooltip_text = "Оппозиция может инициировать смену кабинета, если располагает не менее чем 51 местом из 100."
		confidence_button.pressed.connect(_call_4x_no_confidence_vote)
		factions_card.add_child(confidence_button)
	var political_crisis: Dictionary = campaign.get("political_crisis", {})
	if not political_crisis.is_empty():
		factions_card.add_child(_label("ПОЛИТИЧЕСКИЙ КРИЗИС: %s • осталось %d мес." % [str(political_crisis.get("reason", "кризис правительства")), int(political_crisis.get("months_left", 0))], 11, "#e5a078"))
		factions_card.add_child(_label("Выбери способ урегулирования кризиса. Если не принять решение вовремя, правительство потеряет власть.", 9, "#aebfbd"))
		for crisis_action in [{"id":"coalition","name":"Сформировать коалицию • 12 золота"},{"id":"reforms","name":"Конституционные реформы • 18 золота"},{"id":"early_election","name":"Досрочные выборы • 5 золота"},{"id":"emergency_transition","name":"Внеочередная смена режима • 20 золота"}]:
			var crisis_button := _button(str(crisis_action["name"]))
			var crisis_id := str(crisis_action["id"])
			var crisis_cost := 12.0 if crisis_id == "coalition" else (18.0 if crisis_id == "reforms" else (5.0 if crisis_id == "early_election" else 20.0))
			var transition_locked := crisis_id == "emergency_transition" and (float(campaign.get("political_legitimacy", 52.3)) > 40.0 or float(campaign.get("military_influence", 30.0)) < 45.0)
			crisis_button.disabled = float(resources.get("gold", 0.0)) < crisis_cost or transition_locked
			if crisis_id == "emergency_transition":
				crisis_button.tooltip_text = "Доступно только при легитимности не выше 40 и влиянии армии не ниже 45. Это абстрактное игровое событие, меняющее режим и внутренние показатели."
			crisis_button.pressed.connect(_resolve_4x_political_crisis.bind(crisis_id))
			factions_card.add_child(crisis_button)
	else:
		factions_card.add_child(_label("Правительство сохраняет поддержку. При резком падении доверия или поддержки фракций может начаться кризис.", 9, "#aebfbd"))
	var response := _card("УРЕГУЛИРОВАНИЕ ОБЩЕСТВЕННОЙ НАПРЯЖЁННОСТИ")
	response.add_child(_label("Меры стоят золота и уменьшают недовольство в принадлежащих стране провинциях. Эффект отражается на счастье, доверии и новостях.", 9, "#aebfbd"))
	for action in [{"id":"dialogue","name":"Общественный диалог • 8 золота","tip":"Снизить недовольство, немного повысить доверие и счастье."},{"id":"social_package","name":"Социальный пакет • 18 золота","tip":"Сильнее снизить недовольство и повысить счастье; укрепить стабильность."},{"id":"administrative_reform","name":"Административная реформа • 12 золота","tip":"Умеренно снизить недовольство и повысить доверие к учреждениям."}]:
		var response_button := _button(str(action["name"]))
		response_button.tooltip_text = str(action["tip"])
		response_button.disabled = float(resources.get("gold", 0.0)) < (8.0 if str(action["id"]) == "dialogue" else (18.0 if str(action["id"]) == "social_package" else 12.0))
		response_button.pressed.connect(_resolve_4x_social_tension.bind(str(action["id"])))
		response.add_child(response_button)
	var difficulty := _card("СЛОЖНОСТЬ ИИ")
	for level in [{"id":"easy","name":"Лёгкая"},{"id":"normal","name":"Обычная"},{"id":"hard","name":"Сложная"}]:
		var difficulty_button := _button(str(level["name"]))
		difficulty_button.disabled = str(campaign.get("difficulty", "normal")) == str(level["id"])
		difficulty_button.pressed.connect(_set_4x_difficulty.bind(str(level["id"])))
		difficulty.add_child(difficulty_button)
	var outcome := str(campaign.get("outcome", ""))
	if not outcome.is_empty():
		var outcome_card := _card("РЕЗУЛЬТАТ КАМПАНИИ")
		outcome_card.add_child(_label("Победа!" if outcome == "victory" else "Поражение. Кампания завершена.", 13, "#e8d5a5"))

func _refresh_4x_page() -> void:
	if current_page == "Историческая 4X":
		_show_page(current_page)

func _set_4x_budget(category: String, value: float) -> void:
	Historical4X.set_budget(category, value)

func _queue_4x_construction(province_id: String, building_id: String) -> void:
	Historical4X.queue_construction(province_id, building_id)

func _start_4x_research(technology_id: String) -> void:
	Historical4X.start_research(technology_id)
	_refresh_4x_page()

func _toggle_4x_law(law_id: String) -> void:
	Historical4X.toggle_law(law_id)
	_refresh_4x_page()

func _improve_4x_relations(target_id: String) -> void:
	Historical4X.improve_relations(target_id)
	_refresh_4x_page()

func _insult_4x_country(target_id: String) -> void:
	Historical4X.insult_country(target_id)
	_refresh_4x_page()

func _rival_4x_country(target_id: String) -> void:
	Historical4X.declare_rivalry(target_id)
	_refresh_4x_page()

func _claim_4x_territory(target_id: String, province_id: String) -> void:
	Historical4X.file_territorial_claim(target_id, province_id)
	_refresh_4x_page()

func _offer_4x_peace(target_id: String) -> void:
	var occupied_ids: Array = []
	for province_value in Historical4X.state.get("provinces", []):
		if typeof(province_value) == TYPE_DICTIONARY and str(province_value.get("owner", "")) == target_id and str(province_value.get("occupied_by", "")) == str(Historical4X.state.get("player_id", "")):
			occupied_ids.append(str(province_value.get("id", "")))
	if Historical4X.offer_peace(target_id, occupied_ids, 0.0):
		_refresh_4x_page()

func _diplomacy_4x_action(target_id: String, action: String) -> void:
	Historical4X.diplomatic_action(target_id, action)
	_refresh_4x_page()

func _recruit_4x_unit(unit_id: String) -> void:
	Historical4X.recruit(unit_id)
	_refresh_4x_page()

func _move_4x_army(army_id: int, target_id: String) -> void:
	Historical4X.move_army(army_id, target_id)
	_refresh_4x_page()

func _resolve_4x_event(option_index: int) -> void:
	Historical4X.resolve_event(option_index)
	_refresh_4x_page()

func _set_4x_government(form_id: String) -> void:
	Historical4X.set_government_form(form_id)
	_refresh_4x_page()

func _appoint_selected_4x_minister(portfolio: String, candidate_select: OptionButton, candidate_ids: Array) -> void:
	if candidate_select.selected >= 0 and candidate_select.selected < candidate_ids.size():
		_appoint_4x_minister(portfolio, str(candidate_ids[candidate_select.selected]))

func _appoint_4x_minister(portfolio: String, candidate_id: String) -> void:
	Historical4X.appoint_minister(portfolio, candidate_id)
	_refresh_4x_page()

func _resolve_4x_political_event(choice: String) -> void:
	Historical4X.resolve_political_event(choice)
	_refresh_4x_page()

func _call_4x_no_confidence_vote() -> void:
	Historical4X.call_vote_of_no_confidence()
	_refresh_4x_page()

func _resolve_4x_political_crisis(action: String) -> void:
	Historical4X.resolve_political_crisis(action)
	_refresh_4x_page()

func _resolve_4x_social_tension(action: String) -> void:
	Historical4X.resolve_social_tension(action)
	_refresh_4x_page()

func _set_4x_difficulty(level: String) -> void:
	Historical4X.set_difficulty(level)
	_refresh_4x_page()

func _choose_4x_spirit(choice_id: String) -> void:
	Historical4X.choose_national_spirit(choice_id)
	_refresh_4x_page()

func _build_guide() -> void:
	var intro := _card("КАК УПРАВЛЯТЬ ГОСУДАРСТВОМ")
	intro.add_child(_label("Твоя задача — развивать страну, поддерживать устойчивый бюджет, сохранять стабильность и выстраивать отношения с другими государствами. Все действия выполняются через разделы слева.", 12, "#eee7d6"))
	var turns := _card("1. ВРЕМЯ И ХОДЫ")
	turns.add_child(_label("«Следующий день» продвигает календарь на один день. Авто-режим делает это автоматически. Скорость x1/x2/x5 меняет частоту автоматических ходов. События и изменения показателей появляются в ленте под картой.", 11, "#d4d0c3"))
	var economy := _card("2. БЮДЖЕТ И ЭКОНОМИКА")
	economy.add_child(_label("Казна — запас денег государства. Доходы поступают от налогов, промышленности, торговли и построек. Расходы идут на управление, инфраструктуру, население и армию. Если расходы постоянно выше доходов, казна будет сокращаться.", 11, "#d4d0c3"))
	var stability := _card("3. ПОЛИТИКА И НАСЕЛЕНИЕ")
	stability.add_child(_label("Стабильность отражает устойчивость страны, доверие — поддержку правительства, счастье — настроение населения. Политический курс и решения влияют на эти показатели и на бюджет.", 11, "#d4d0c3"))
	var diplomacy := _card("4. ДИПЛОМАТИЯ")
	diplomacy.add_child(_label("Выбери другую страну на карте или в разделе дипломатии. Торговля приносит экономические преимущества. Пакт о ненападении снижает риск конфликта. Союз требует уже установленных соглашений. Гуманитарная помощь стоит денег.", 11, "#d4d0c3"))
	var growth := _card("5. ГОРОДА, ПРОВИНЦИИ И РАЗВИТИЕ")
	growth.add_child(_label("В городах размещаются объекты. Провинции позволяют управлять налогами, населением и региональными улучшениями. Исследования открывают постоянные бонусы. Режимы карты внизу показывают политику, население, экономику, развитие, дипломатию и владение.", 11, "#d4d0c3"))
	var map_help := _card("6. УПРАВЛЕНИЕ КАРТОЙ")
	map_help.add_child(_label("ЛКМ по стране — выбрать её и открыть информацию или дипломатию. Зажми ЛКМ и двигай мышь — перемещение карты. Колесо мыши или кнопки +/− — масштаб. Кнопка ◎ возвращает обзор всего мира.", 11, "#d4d0c3"))

func _build_overview() -> void:
	var state = GameState.country_state
	var stats := _card("СОСТОЯНИЕ ГОСУДАРСТВА")
	stats.add_child(_label("%s: %s" % [GameState.head_of_state_title, GameState.president_name], 15, "#e4e9e1"))
	if not GameState.head_of_government_name.is_empty():
		stats.add_child(_label("%s: %s" % [GameState.head_of_government_title, GameState.head_of_government_name], 13, "#b8c8c6"))
	stats.add_child(_label("Правительство: " + GameState.government_name, 13, "#b8c8c6"))
	stats.add_child(_label("Политический курс: " + GameState.political_course, 13, "#b8c8c6"))
	stats.add_child(_label("Население: " + _format_number(state.population) + " человек", 14, "#e4e9e1"))
	stats.add_child(_label("Стабильность: %d/100     Доверие: %d/100     Счастье: %d/100" % [state.stability, GameState.government_trust, GameState.happiness], 14, "#e4e9e1"))
	stats.add_child(_label("Развитие: %d     Промышленность: %d     Сельское хозяйство: %d     Инфраструктура: %d" % [state.development, state.industry, state.agriculture, state.infrastructure], 13, "#b8c8c6"))

	var economy := _card("ЭКОНОМИКА • ИГРОВЫЕ ПОКАЗАТЕЛИ")
	economy.add_child(_label("Казна: %s млн игровых единиц" % _format_number(roundi(state.treasury)), 16, "#d9e7d8"))
	economy.add_child(_label("Доходы за месяц: %.1f млн     Расходы: %.1f млн" % [GameState.monthly_income, GameState.monthly_expenses], 13, "#b8c8c6"))
	economy.add_child(_label("Налоговая ставка: %d%%" % GameState.tax_rate, 13, "#b8c8c6"))

	var next := _card("БЫСТРЫЕ ДЕЙСТВИЯ")
	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", 5)
	actions.add_child(_button_action("НАЛОГИ И БЮДЖЕТ", "Экономика"))
	actions.add_child(_button_action("СТРОИТЕЛЬСТВО", "Строительство"))
	actions.add_child(_button_action("ДИПЛОМАТИЯ", "Дипломатия"))
	next.add_child(actions)

func _build_world_ranking() -> void:
	var population_states: Array = []
	var economy_states: Array = []
	for state_value in GameState.world_states.values():
		if typeof(state_value) != TYPE_DICTIONARY:
			continue
		population_states.append(state_value)
		economy_states.append(state_value)
	population_states.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("population", 0)) > int(b.get("population", 0))
	)
	economy_states.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("economy_index", 0.0)) > float(b.get("economy_index", 0.0))
	)
	var population_card := _card("НАСЕЛЕНИЕ • ТОП-10")
	for index in range(mini(10, population_states.size())):
		var state: Dictionary = population_states[index]
		var row := HBoxContainer.new()
		var label := _label("%02d. %s  •  %s" % [index + 1, str(state.get("name", "")), _format_number(roundi(_number_or(state.get("population", 0), 0.0)))], 12, "#e4e9e1")
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var open_button := _button("ОТКРЫТЬ")
		open_button.custom_minimum_size.x = 82
		open_button.pressed.connect(_open_ranked_country.bind(str(state.get("map_name", ""))))
		row.add_child(open_button)
		population_card.add_child(row)
	var economy_card := _card("ЭКОНОМИЧЕСКИЙ ИНДЕКС • ТОП-10")
	for index in range(mini(10, economy_states.size())):
		var state: Dictionary = economy_states[index]
		var row := HBoxContainer.new()
		var label := _label("%02d. %s  •  %.1f/100" % [index + 1, str(state.get("name", "")), float(state.get("economy_index", 0.0))], 12, "#e4e9e1")
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var open_button := _button("ОТКРЫТЬ")
		open_button.custom_minimum_size.x = 82
		open_button.pressed.connect(_open_ranked_country.bind(str(state.get("map_name", ""))))
		row.add_child(open_button)
		economy_card.add_child(row)
	var world_events := _card("МИРОВЫЕ СОБЫТИЯ • СОЮЗЫ И КОНФЛИКТЫ")
	var active_world_conflicts := 0
	for conflict in GameState.world_conflicts:
		if str(conflict.get("status", "")) != "active":
			continue
		active_world_conflicts += 1
		var first_state: Dictionary = GameState.world_states.get(str(conflict.get("a", "")), {})
		var second_state: Dictionary = GameState.world_states.get(str(conflict.get("b", "")), {})
		world_events.add_child(_label("%s — %s  •  счёт %+.0f" % [
			str(first_state.get("name", "Государство")),
			str(second_state.get("name", "Государство")),
			_number_or(conflict.get("score", 0.0), 0.0)
		], 11, "#e4c98c"))
	var alliance_count := 0
	var trade_count := 0
	for pair_value in GameState.world_diplomacy.values():
		if typeof(pair_value) != TYPE_DICTIONARY:
			continue
		var pair: Dictionary = pair_value
		if bool(pair.get("alliance", false)):
			alliance_count += 1
		if bool(pair.get("trade", false)):
			trade_count += 1
	world_events.add_child(_label("Активных конфликтов: %d  •  Союзов между ИИ: %d  •  Торговых связей: %d" % [active_world_conflicts, alliance_count, trade_count], 11, "#b8c8c6"))
	if active_world_conflicts == 0:
		world_events.add_child(_label("Сейчас в мире нет активных конфликтов между другими государствами.", 10, "#9fb3b3"))
	var note := _card("О ДАННЫХ")
	note.add_child(_label("Экономический индекс — внутриигровая модель для сравнения государств, а не реальный ВВП. Население основано на справочных оценках и постепенно меняется в кампании.", 12, "#aebfbd"))

func _open_ranked_country(map_name: String) -> void:
	if map_name.is_empty():
		return
	map_view.set("selected_country", map_name)
	map_view.queue_redraw()
	_on_campaign_country_selected(map_name)

func _build_politics() -> void:
	var card := _card("ПОЛИТИЧЕСКОЕ УПРАВЛЕНИЕ")
	card.add_child(_label("%s: %s" % [GameState.head_of_state_title, GameState.president_name], 15, "#e4e9e1"))
	if not GameState.head_of_government_name.is_empty():
		card.add_child(_label("%s: %s" % [GameState.head_of_government_title, GameState.head_of_government_name], 13, "#b8c8c6"))
	card.add_child(_label("Справочный снимок руководителей датирован 8 декабря 2026 года. Если страна не входит в набор данных, имя не подменяется вымышленным.", 12, "#aebfbd"))
	var president_input := LineEdit.new()
	president_input.placeholder_text = "Имя главы государства"
	president_input.text = GameState.president_name if GameState.president_name != "Глава государства не назначен" else ""
	card.add_child(president_input)
	var appoint_button := _button("НАЗНАЧИТЬ ГЛАВУ ГОСУДАРСТВА")
	appoint_button.pressed.connect(func(): GameState.appoint_president(president_input.text))
	card.add_child(appoint_button)
	var government_input := LineEdit.new()
	government_input.placeholder_text = "Название правительства"
	government_input.text = GameState.government_name
	card.add_child(government_input)
	var government_button := _button("СОХРАНИТЬ НАЗВАНИЕ ПРАВИТЕЛЬСТВА")
	government_button.pressed.connect(func(): GameState.set_government_name(government_input.text))
	card.add_child(government_button)
	var policy_select := OptionButton.new()
	policy_select.add_item("Сбалансированное развитие")
	policy_select.add_item("Социальные инвестиции")
	policy_select.add_item("Экономический рост")
	policy_select.add_item("Инфраструктурное развитие")
	policy_select.add_item("Финансовая экономия")
	var policies := ["Сбалансированное развитие", "Социальные инвестиции", "Экономический рост", "Инфраструктурное развитие", "Финансовая экономия"]
	var current_index := policies.find(GameState.political_course)
	policy_select.select(maxi(0, current_index))
	card.add_child(_label("Курс правительства", 13, "#83aeb5"))
	card.add_child(policy_select)
	var apply_button := _button("ПРИМЕНИТЬ ПОЛИТИЧЕСКИЙ КУРС")
	apply_button.pressed.connect(func(): GameState.apply_policy(policies[policy_select.selected]))
	card.add_child(apply_button)

	var indicators := _card("ОБЩЕСТВЕННЫЕ ПОКАЗАТЕЛИ")
	indicators.add_child(_label("Стабильность: %d/100" % GameState.country_state.stability, 14, "#e4e9e1"))
	indicators.add_child(_label("Доверие к правительству: %d/100" % GameState.government_trust, 14, "#e4e9e1"))
	indicators.add_child(_label("Счастье населения: %d/100" % GameState.happiness, 14, "#e4e9e1"))

func _build_economy() -> void:
	var card := _card("ГОСУДАРСТВЕННЫЙ БЮДЖЕТ")
	var balance := GameState.monthly_income - GameState.monthly_expenses
	card.add_child(_label("КАЗНА  •  %.1f млн игровых единиц" % GameState.country_state.treasury, 16, "#d9e7d8"))
	card.add_child(_label("Доходы: +%.1f млн/мес.   Расходы: −%.1f млн/мес." % [GameState.monthly_income, GameState.monthly_expenses], 13, "#b8c8c6"))
	card.add_child(_label("Чистый баланс: %+.1f млн/мес." % balance, 15, "#e4e9e1"))
	card.add_child(_label("Государственный долг: %.1f млн" % GameState.public_debt, 12, "#d0bd8e"))
	card.add_child(_label("Налоговая ставка: %d%%" % GameState.tax_rate, 12, "#d0bd8e"))
	var tax_slider := HSlider.new()
	tax_slider.min_value = 5
	tax_slider.max_value = 35
	tax_slider.step = 1
	tax_slider.value = GameState.tax_rate
	tax_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_child(tax_slider)
	var tax_value := _label("%d%%" % GameState.tax_rate, 12, "#e4e9e1")
	card.add_child(tax_value)
	tax_slider.value_changed.connect(func(value: float): tax_value.text = "%d%%" % roundi(value))
	var apply_tax := _button("ПРИМЕНИТЬ НАЛОГОВУЮ СТАВКУ")
	apply_tax.pressed.connect(func(): GameState.set_tax_rate(roundi(tax_slider.value)))
	card.add_child(apply_tax)

	var allocation := _card("РАСПРЕДЕЛЕНИЕ ГОСУДАРСТВЕННЫХ РАСХОДОВ")
	allocation.add_child(_label("Изменяй приоритеты бюджета. Более высокое финансирование улучшает соответствующую сферу, но увеличивает ежемесячные расходы.", 11, "#aebfbd"))
	_add_budget_control(allocation, "Образование", "education", GameState.education_budget)
	_add_budget_control(allocation, "Здравоохранение", "healthcare", GameState.healthcare_budget)
	_add_budget_control(allocation, "Инфраструктура", "infrastructure", GameState.infrastructure_budget)
	_add_budget_control(allocation, "Государственная безопасность", "defense", GameState.defense_budget)

	var income_card := _card("СТРУКТУРА ДОХОДОВ")
	var income_map: Dictionary = GameState.budget_breakdown.get("income", {})
	var income_labels := {
		"household_taxes":"Налоги населения",
		"corporate_taxes":"Налоги предприятий",
		"agriculture":"Сельское хозяйство",
		"resources":"Ресурсы",
		"trade":"Внешняя торговля",
		"buildings":"Государственные предприятия и объекты"
	}
	for key in income_labels.keys():
		income_card.add_child(_label("%s: +%.2f млн" % [income_labels[key], _number_or(income_map.get(key, 0.0), 0.0)], 11, "#c8d4c9"))
	var expense_card := _card("СТРУКТУРА РАСХОДОВ")
	var expense_map: Dictionary = GameState.budget_breakdown.get("expenses", {})
	var expense_labels := {
		"administration":"Государственное управление",
		"education":"Образование",
		"healthcare":"Здравоохранение",
		"infrastructure":"Инфраструктура",
		"defense":"Государственная безопасность",
		"building_maintenance":"Содержание объектов",
		"policy":"Программы правительства",
		"debt_interest":"Обслуживание государственного долга"
	}
	for key in expense_labels.keys():
		expense_card.add_child(_label("%s: −%.2f млн" % [expense_labels[key], _number_or(expense_map.get(key, 0.0), 0.0)], 11, "#c8d4c9"))
	var note := _card("КАК РАБОТАЕТ БЮДЖЕТ")
	note.add_child(_label("Это игровая макроэкономическая модель, а не реальные бюджетные данные. Налоговая база зависит от населения и региональных ставок; доходы также формируют предприятия, сельское хозяйство, ресурсы и торговля. Расходы учитывают управление, социальные сферы, инфраструктуру и содержание объектов. Итоговый баланс ежемесячно меняет казну.", 11, "#aebfbd"))

func _add_budget_control(parent: VBoxContainer, title_text: String, category: String, current_value: int) -> void:
	var row := VBoxContainer.new()
	var heading := HBoxContainer.new()
	var heading_label := _label(title_text, 11, "#e4e9e1")
	heading_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(heading_label)
	var value_label := _label("%d ед." % current_value, 11, "#d0bd8e")
	heading.add_child(value_label)
	row.add_child(heading)
	var slider := HSlider.new()
	slider.min_value = 1
	slider.max_value = 40
	slider.step = 1
	slider.value = current_value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(value: float): value_label.text = "%d ед." % roundi(value))
	row.add_child(slider)
	var apply := _button("ПРИМЕНИТЬ")
	apply.pressed.connect(func(): GameState.set_budget_allocation(category, roundi(slider.value)))
	row.add_child(apply)
	parent.add_child(row)


func _build_cities() -> void:
	var player_id := str(GameState.campaign_state.get("player_id", ""))
	var provinces: Array = []
	var total_population := 0.0
	for province_value in GameState.campaign_state.get("provinces", []):
		if typeof(province_value) != TYPE_DICTIONARY:
			continue
		var province: Dictionary = province_value
		if str(province.get("owner", "")) != player_id:
			continue
		provinces.append(province)
		total_population += float(province.get("population", 0.0))
	var overview := _card("ГОРОДА И СТРАТЕГИЧЕСКИЕ ПРОВИНЦИИ")
	overview.add_child(_label("Столичные центры и регионы представлены непосредственно провинциями кампании. Население и здания сохраняются в общей модели мира.", 12, "#aebfbd"))
	overview.add_child(_label("Провинций под контролем: %d  •  Население: %.1f млн" % [provinces.size(), total_population], 12, "#d9e7d8"))
	for province in provinces:
		var province_name := str(province.get("name", "Провинция"))
		var buildings_list: Array = province.get("buildings", [])
		var city_card := _card(province_name.to_upper() + ("  •  СТОЛИЦА" if bool(province.get("capital", false)) else ""))
		city_card.add_child(_label("Население: %.2f млн  •  Гарнизон: %.0f  •  Укрепления: %d" % [float(province.get("population", 0.0)), float(province.get("garrison", 0.0)), int(province.get("fort_level", 0))], 12, "#e4e9e1"))
		city_card.add_child(_label("Построек: %d  •  Защита: %d/100" % [buildings_list.size(), GameState.get_city_defense(province_name)], 11, "#b8c8c6"))
		if not buildings_list.is_empty():
			var names: Array[String] = []
			for item in buildings_list:
				if typeof(item) == TYPE_DICTIONARY:
					names.append(str(item.get("name", item.get("id", "Объект"))))
			city_card.add_child(_label("Объекты: " + ", ".join(names), 11, "#9fb3b3"))
		var choose := _button("УПРАВЛЯТЬ ПРОВИНЦИЕЙ")
		choose.pressed.connect(_select_city.bind(province_name))
		city_card.add_child(choose)

func _build_construction() -> void:
	var player_id := str(GameState.campaign_state.get("player_id", ""))
	var provinces: Array = []
	for province_value in GameState.campaign_state.get("provinces", []):
		if typeof(province_value) == TYPE_DICTIONARY and str(province_value.get("owner", "")) == player_id:
			provinces.append(province_value)
	var card := _card("СТРОИТЕЛЬСТВО И УЛУЧШЕНИЯ")
	if provinces.is_empty():
		card.add_child(_label("Нет доступных стратегических провинций для строительства.", 12, "#e4c98c"))
		return
	var province_select := OptionButton.new()
	var selected_province_id := ""
	for province_value in provinces:
		var province: Dictionary = province_value
		province_select.add_item(str(province.get("name", province.get("id", "Провинция"))))
		province_select.set_item_metadata(province_select.item_count - 1, str(province.get("id", "")))
		if str(province.get("name", "")) == selected_city or (selected_city == str(GameState.country_profile.get("capital", "")) and bool(province.get("capital", false))):
			selected_province_id = str(province.get("id", ""))
			province_select.select(province_select.item_count - 1)
	if province_select.selected < 0:
		province_select.select(0)
		selected_province_id = str(province_select.get_item_metadata(0))
	var selected_province: Dictionary = {}
	for province_value in provinces:
		if typeof(province_value) == TYPE_DICTIONARY and str(province_value.get("id", "")) == selected_province_id:
			selected_province = province_value
			break
	selected_city = str(selected_province.get("name", selected_city))
	province_select.item_selected.connect(func(index: int):
		selected_city = province_select.get_item_text(index)
		_show_page("Строительство")
	)
	card.add_child(_label("Стратегическая провинция", 11, "#aebfbd"))
	card.add_child(province_select)
	var existing: Array = selected_province.get("buildings", [])
	var slots := 4
	var pending := 0
	for project in GameState.construction_queue:
		if str(project.get("province_id", "")) == selected_province_id:
			pending += 1
	card.add_child(_label("Построено: %d  •  В очереди: %d  •  Слотов: %d" % [existing.size(), pending, slots], 12, "#d9e7d8"))
	var catalog := Historical4X.building_catalog()
	var building_ids: Array = catalog.keys()
	building_ids.sort()
	for building_id_value in building_ids:
		var building_id := str(building_id_value)
		var spec: Dictionary = catalog[building_id]
		var row := HBoxContainer.new()
		var details := VBoxContainer.new()
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		details.add_child(_label("%s  •  %.0f золота  •  %.0f материалов" % [str(spec.get("name", building_id)), float(spec.get("gold", 0.0)), float(spec.get("materials", 0.0))], 11, "#e4e9e1"))
		details.add_child(_label("Срок: %d мес.  •  Содержание: %.1f/мес." % [int(spec.get("months", 1)), float(spec.get("upkeep", 0.0))], 10, "#9fb3b3"))
		row.add_child(details)
		var build_button := _button("ПОСТРОИТЬ")
		build_button.disabled = existing.size() + pending >= slots
		build_button.pressed.connect(func():
			if Historical4X.queue_construction(selected_province_id, building_id):
				_refresh_current_page()
		)
		row.add_child(build_button)
		card.add_child(row)
	var projects := _card("ТЕКУЩЕЕ СТРОИТЕЛЬСТВО")
	var active_projects := 0
	for project in GameState.construction_queue:
		if str(project.get("province_id", "")) == selected_province_id:
			active_projects += 1
			projects.add_child(_label("%s  •  осталось %d мес." % [str(project.get("name", "Объект")), int(project.get("months_remaining", 0))], 11, "#d9c58f"))
	if active_projects == 0:
		projects.add_child(_label("В этой провинции нет незавершённых проектов.", 11, "#aebfbd"))
	var built := _card("УЖЕ ПОСТРОЕНО")
	if existing.is_empty():
		built.add_child(_label("Пока нет построенных объектов.", 13, "#aebfbd"))
	else:
		for item in existing:
			if typeof(item) == TYPE_DICTIONARY:
				built.add_child(_label("%s" % str(item.get("name", item.get("id", "Объект"))), 12, "#e4e9e1"))

func _build_diplomacy() -> void:
	var card := _card("МЕЖДУНАРОДНЫЕ ОТНОШЕНИЯ")
	card.add_child(_label("Дипломатические решения влияют на доверие, торговлю, соглашения и устойчивость международных связей.", 11, "#aebfbd"))
	if GameState.relations.is_empty():
		card.add_child(_label("Нет доступных государств для дипломатии.", 12, "#e4e9e1"))
		return
	var country_select := OptionButton.new()
	country_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for relation in GameState.relations:
		var prefix := "СОСЕД • " if bool(relation.get("is_neighbor", false)) else ""
		country_select.add_item(prefix + str(relation.get("name", "Государство")))
	card.add_child(country_select)
	var selected_country_heading := _label("", 17, "#f0e5c8")
	selected_country_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(selected_country_heading)
	var relation_info := _label("", 11, "#d5dfdc")
	relation_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	relation_info.add_theme_constant_override("line_spacing", 4)
	card.add_child(relation_info)
	var relation_meter := ProgressBar.new()
	relation_meter.min_value = 0
	relation_meter.max_value = 100
	relation_meter.show_percentage = false
	relation_meter.custom_minimum_size.y = 9
	card.add_child(relation_meter)
	card.add_child(_label("СОГЛАШЕНИЯ И ДИПЛОМАТИЧЕСКИЕ ДЕЙСТВИЯ", 10, "#c8ad76"))
	var trade_button := _button("ТОРГОВЛЯ")
	var nap_button := _button("ПАКТ О НЕНАПАДЕНИИ")
	var partnership_button := _button("ЭКОНОМИЧЕСКОЕ ПАРТНЁРСТВО")
	var aid_button := _button("ГУМАНИТАРНАЯ ПОМОЩЬ")
	var reconstruction_button := _button("ВОССТАНОВЛЕНИЕ • 50 МЛН")
	var peace_button := _button("ПРЕДЛОЖИТЬ МИР")
	trade_button.tooltip_text = "Предложить торговое соглашение или принять входящее."
	nap_button.tooltip_text = "Заключить дипломатический пакт о ненападении."
	partnership_button.tooltip_text = "Расширить экономическое сотрудничество после торгового соглашения и пакта."
	aid_button.tooltip_text = "Отправить гуманитарную помощь населению."
	reconstruction_button.tooltip_text = "Финансировать гражданское восстановление и общественные службы."
	peace_button.tooltip_text = "Предложить завершение уже существующего конфликта."
	var actions := GridContainer.new()
	actions.columns = 2
	actions.add_theme_constant_override("h_separation", 6)
	actions.add_theme_constant_override("v_separation", 6)
	for action_button in [trade_button, nap_button, partnership_button, aid_button, reconstruction_button, peace_button]:
		action_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action_button.custom_minimum_size = Vector2(0, 40)
		action_button.add_theme_font_size_override("font_size", 9)
		actions.add_child(action_button)
	card.add_child(actions)
	var tariff_card := _card("ТОРГОВЫЕ УСЛОВИЯ")
	tariff_card.add_child(_label("Пошлина применяется к расчётному объёму торговли с выбранным партнёром. Высокая ставка увеличивает сборы, но уменьшает привлекательность торговли.", 10, "#aebfbd"))
	var tariff_slider := HSlider.new()
	tariff_slider.min_value = 0
	tariff_slider.max_value = 30
	tariff_slider.step = 1
	tariff_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tariff_card.add_child(tariff_slider)
	var tariff_label := _label("Пошлина: 5%", 11, "#d9e7d8")
	tariff_card.add_child(tariff_label)
	tariff_slider.value_changed.connect(func(value: float): tariff_label.text = "Пошлина: %d%%" % roundi(value))
	var tariff_apply := _button("ПРИМЕНИТЬ ПОШЛИНУ")
	tariff_apply.pressed.connect(func(): GameState.set_trade_tariff(selected_diplomacy_id, roundi(tariff_slider.value)))
	tariff_card.add_child(tariff_apply)

	var selected_index := 0
	for index in range(GameState.relations.size()):
		if str(GameState.relations[index].get("id", "")) == selected_diplomacy_id:
			selected_index = index
			break
	if selected_diplomacy_id.is_empty() and not GameState.relations.is_empty():
		selected_diplomacy_id = str(GameState.relations[0].get("id", ""))

	var update_selection := func(index: int) -> void:
		if index < 0 or index >= GameState.relations.size():
			return
		var relation: Dictionary = GameState.relations[index]
		selected_diplomacy_id = str(relation.get("id", ""))
		var trade_active := bool(relation.get("trade", false))
		var trade_status := "действует" if trade_active else ("входящее предложение" if bool(relation.get("trade_offer", false)) else "нет")
		var tariff := roundi(_number_or(relation.get("tariff_percent", 5), 5.0))
		tariff_slider.value = tariff
		tariff_slider.editable = trade_active
		tariff_apply.disabled = not trade_active
		tariff_label.text = "Пошлина: %d%%" % tariff
		var world_state := GameState.get_world_state_for_map_name(str(relation.get("map_name", "")))
		var population_text := _format_number(roundi(_number_or(world_state.get("population", 0), 0.0))) if not world_state.is_empty() else "нет данных"
		var economy_text := "%.1f/100" % _number_or(world_state.get("economy_index", 0.0), 0.0) if not world_state.is_empty() else "нет данных"
		var leaders_text := str(relation.get("head_of_state_title", "Глава государства")) + ": " + str(relation.get("head_of_state", "нет данных"))
		var government_leader := str(relation.get("head_of_government", ""))
		if not government_leader.is_empty() and government_leader != str(relation.get("head_of_state", "")):
			leaders_text += "\n" + str(relation.get("head_of_government_title", "Глава правительства")) + ": " + government_leader
		var partnership_status := "есть" if bool(relation.get("alliance", false)) else "нет"
		var pact_status := "есть" if bool(relation.get("non_aggression", false)) else "нет"
		var conflict_state := GameState.get_conflict_for_country(selected_diplomacy_id)
		var conflict_status := "активен" if not conflict_state.is_empty() else "нет"
		selected_country_heading.text = str(relation.get("name", "Государство"))
		relation_meter.value = clampf(_number_or(relation.get("relation", 50), 50.0), 0.0, 100.0)
		relation_info.text = "%s\n\nНаселение: %s\nЭкономический индекс: %s\n\nТорговля: %s\nОбъём: %.1f млн/мес.\nПошлина: %d%%\nПакт о ненападении: %s\nЭкономическое партнёрство: %s\nТекущий конфликт: %s" % [
			leaders_text, population_text, economy_text, trade_status,
			_number_or(relation.get("trade_volume", 0.0), 0.0), tariff,
			pact_status, partnership_status, conflict_status
		]
		trade_button.text = "ПРИНЯТЬ ТОРГОВЛЮ" if bool(relation.get("trade_offer", false)) else "ТОРГОВЛЯ"
		trade_button.disabled = trade_active
		nap_button.disabled = bool(relation.get("non_aggression", false))
		partnership_button.disabled = bool(relation.get("alliance", false)) or not trade_active or not bool(relation.get("non_aggression", false))
		aid_button.disabled = GameState.country_state.treasury < 50.0
		reconstruction_button.disabled = GameState.country_state.treasury < 50.0
		peace_button.disabled = conflict_state.is_empty()
	country_select.item_selected.connect(update_selection)
	trade_button.pressed.connect(func(): GameState.establish_trade(selected_diplomacy_id))
	nap_button.pressed.connect(func(): GameState.sign_non_aggression(selected_diplomacy_id))
	partnership_button.pressed.connect(func(): GameState.form_alliance(selected_diplomacy_id))
	aid_button.pressed.connect(func(): GameState.send_humanitarian_aid(selected_diplomacy_id))
	reconstruction_button.pressed.connect(func(): GameState.send_reconstruction_aid(selected_diplomacy_id, 50.0))
	peace_button.pressed.connect(func(): GameState.propose_peace(selected_diplomacy_id))
	country_select.select(selected_index)
	update_selection.call(selected_index)


func _on_map_empty_space_clicked() -> void:
	if page_panel != null:
		page_panel.visible = false
		current_page = "Карта"
	selected_diplomacy_id = ""

func _on_campaign_country_selected(country_name: String) -> void:
	var own_country := str(GameState.country_profile.get("map_name", GameState.country_state.country_name))
	if country_name == own_country:
		_show_page("Обзор")
		return
	for relation in GameState.relations:
		if str(relation.get("map_name", "")) == country_name:
			selected_diplomacy_id = str(relation.get("id", ""))
			_show_page("Дипломатия")
			return
	selected_diplomacy_id = ""
	_show_page("Дипломатия")

func _on_regions_loaded(country_name: String, regions: Array) -> void:
	GameState.initialize_regions(country_name, regions, map_view.get("city_points"))

func _on_historical_province_selected(province_id: String, _province_name: String) -> void:
	selected_historical_province_id = province_id
	_show_page("Историческая 4X")

func _on_region_selected(region_id: String, _region_name: String) -> void:
	if not GameState.region_states.has(region_id):
		return
	selected_region_id = region_id
	_show_page("Регионы")

func _build_regions() -> void:
	var owned_count := 0
	var owned_population := 0
	for region_value in GameState.region_states.values():
		if typeof(region_value) != TYPE_DICTIONARY:
			continue
		var province: Dictionary = region_value
		if str(province.get("owner_id", "")) == GameState.country_state.country_id:
			owned_count += 1
			owned_population += roundi(_number_or(province.get("population", 0), 0.0))
	var summary := _card("ПРОВИНЦИИ МИРА")
	summary.add_child(_label("Загружено провинций: %d  •  Под вашим контролем: %d  •  Население: %s" % [GameState.region_states.size(), owned_count, _format_number(owned_population)], 11, "#d9e7d8"))
	summary.add_child(_label("Границы загружаются по мере открытия стран. Используются реальные административные регионы ADM1; в странах без доступного деления остаётся единая территория.", 10, "#aebfbd"))
	var region: Dictionary = GameState.region_states.get(selected_region_id, {})
	if region.is_empty():
		summary.add_child(_label("Выбери провинцию на карте, чтобы открыть её управление.", 12, "#e4c98c"))
		return
	var owner_id := str(region.get("owner_id", ""))
	var is_owned := owner_id == GameState.country_state.country_id
	var province_card := _card(str(region.get("name", "Провинция")).to_upper())
	province_card.add_child(_label("Страна происхождения: %s" % str(region.get("map_country", "неизвестно")), 10, "#aebfbd"))
	province_card.add_child(_label("Текущий владелец: %s" % str(region.get("owner_name", "неизвестно")), 12, "#d9c58f"))
	province_card.add_child(_label("Площадь: %.0f км²  •  Население: %s  •  Городов: %d" % [_number_or(region.get("area_km2", 0), 0.0), _format_number(roundi(_number_or(region.get("population", 0), 0.0))), roundi(_number_or(region.get("city_count", 0), 0.0))], 10, "#e4e9e1"))
	province_card.add_child(_label("Развитие %d  •  Промышленность %d  •  Инфраструктура %d" % [
		roundi(_number_or(region.get("development", 0), 0.0)),
		roundi(_number_or(region.get("industry", 0), 0.0)),
		roundi(_number_or(region.get("infrastructure", 0), 0.0))
	], 10, "#b8c8c6"))
	var strategic_province := GameState.get_campaign_province_for_region(selected_region_id)
	var province_buildings: Array = strategic_province.get("buildings", region.get("buildings", []))
	var pending_region_projects := GameState.get_region_pending_construction_count(selected_region_id)
	province_card.add_child(_label("Застройка: %d готово + %d строится / %d слота" % [province_buildings.size(), pending_region_projects, GameState.get_region_building_slots(selected_region_id)], 10, "#d9e7d8"))
	for project in GameState.construction_queue:
		if not strategic_province.is_empty() and str(project.get("province_id", "")) == str(strategic_province.get("id", "")):
			province_card.add_child(_label("СТРОИТСЯ: %s • осталось %d мес." % [str(project.get("name", "Объект")), int(project.get("months_remaining", 0))], 10, "#d0bd8e"))
	for built_object in province_buildings:
		province_card.add_child(_label("• %s  •  доход +%.1f / мес." % [str(built_object.get("name", "Объект")), _number_or(built_object.get("income", 0.0), 0.0)], 10, "#9fb3b3"))
	if not is_owned:
		province_card.add_child(_label("Для управления этой провинцией необходимо получить контроль над ней в ходе кампании и закрепить его мирным договором.", 10, "#e4c98c"))
		return
	var tax_row := HBoxContainer.new()
	var tax_rate_value := roundi(_number_or(region.get("tax_rate", GameState.tax_rate), float(GameState.tax_rate)))
	var tax_label := _label("Налог: %d%%" % tax_rate_value, 10, "#d9e7d8")
	tax_label.custom_minimum_size.x = 76
	tax_row.add_child(tax_label)
	var tax_slider := HSlider.new()
	tax_slider.min_value = 5
	tax_slider.max_value = 35
	tax_slider.step = 1
	tax_slider.value = tax_rate_value
	tax_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tax_slider.value_changed.connect(func(value: float): tax_label.text = "Налог: %d%%" % roundi(value))
	tax_row.add_child(tax_slider)
	var tax_apply := _button("OK")
	tax_apply.custom_minimum_size = Vector2(36, 27)
	tax_apply.pressed.connect(func(): GameState.set_region_tax_rate(selected_region_id, roundi(tax_slider.value)))
	tax_row.add_child(tax_apply)
	province_card.add_child(tax_row)
	var investment_row := HBoxContainer.new()
	for action in [
		{"label":"ДОРОГИ", "type":"infrastructure"},
		{"label":"ОБУЧЕНИЕ", "type":"education"},
		{"label":"ПРОМЫШЛ.", "type":"industry"}
	]:
		var investment_button := _button(str(action["label"]))
		investment_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		investment_button.custom_minimum_size.y = 28
		investment_button.add_theme_font_size_override("font_size", 9)
		investment_button.pressed.connect(GameState.invest_in_region.bind(selected_region_id, str(action["type"])))
		investment_row.add_child(investment_button)
	province_card.add_child(investment_row)
	var build_select := OptionButton.new()
	build_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for building_option in BUILDING_OPTIONS:
		build_select.add_item("%s • %.0f млн" % [str(building_option.get("name", "Объект")), _number_or(building_option.get("cost", 0), 0.0)])
	province_card.add_child(build_select)
	var build_button := _button("ПОСТРОИТЬ В ПРОВИНЦИИ")
	build_button.disabled = strategic_province.is_empty() or province_buildings.size() + pending_region_projects >= GameState.get_region_building_slots(selected_region_id)
	build_button.pressed.connect(func():
		if build_select.selected >= 0:
			GameState.build_in_region(selected_region_id, BUILDING_OPTIONS[build_select.selected])
	)
	province_card.add_child(build_button)


func _build_army() -> void:
	var player_id := str(GameState.campaign_state.get("player_id", ""))
	var provinces: Array = GameState.campaign_state.get("provinces", [])
	var armies: Array = GameState.campaign_state.get("armies", [])
	var player_armies := 0
	for army_value in armies:
		if typeof(army_value) == TYPE_DICTIONARY and str(army_value.get("owner", player_id)) == player_id:
			player_armies += 1
	var summary := _card("ВОЕННОЕ УПРАВЛЕНИЕ")
	summary.add_child(_label("Армейских соединений: %d  •  Провинций под контролем: %d" % [player_armies, GameState.campaign_state.get("owned_provinces", 0)], 12, "#e4e9e1"))
	summary.add_child(_label("Один стратегический ход равен месяцу. Передвижение и бои обрабатываются военным модулем в конце каждого хода.", 11, "#aebfbd"))

	var recruit := _card("ФОРМИРОВАНИЕ СОЕДИНЕНИЯ")
	var unit_select := OptionButton.new()
	var available_units: Array = []
	for unit_value in Historical4X.data.get("units", []):
		if typeof(unit_value) != TYPE_DICTIONARY:
			continue
		var unit: Dictionary = unit_value
		if str(unit.get("era", "industrial")) != str(GameState.campaign_state.get("era", "industrial")):
			continue
		available_units.append(unit)
		unit_select.add_item("%s • %.0f золота • %.0f материалов" % [str(unit.get("name", "Отряд")), float(unit.get("cost", 0.0)), float(unit.get("materials", 0.0))])
		unit_select.set_item_metadata(unit_select.item_count - 1, str(unit.get("id", "")))
	recruit.add_child(unit_select)
	var recruit_button := _button("СФОРМИРОВАТЬ В СТОЛИЦЕ")
	recruit_button.disabled = available_units.is_empty() or player_id.is_empty()
	recruit_button.pressed.connect(func():
		if unit_select.selected >= 0:
			Historical4X.recruit(str(unit_select.get_item_metadata(unit_select.selected)))
	)
	recruit.add_child(recruit_button)

	var forces := _card("СОЕДИНЕНИЯ И ПЕРЕДИСЛОКАЦИЯ")
	if armies.is_empty():
		forces.add_child(_label("На карте пока нет армий.", 12, "#aebfbd"))
	else:
		for army_value in armies:
			if typeof(army_value) != TYPE_DICTIONARY:
				continue
			var army: Dictionary = army_value
			var owner_id := str(army.get("owner", player_id))
			var is_player_army := owner_id == player_id
			var row := VBoxContainer.new()
			var unit_name := str(army.get("name", army.get("unit_id", "Армия")))
			var location_id := str(army.get("location", ""))
			var location_name := location_id
			for province_value in provinces:
				if typeof(province_value) == TYPE_DICTIONARY and str(province_value.get("id", "")) == location_id:
					location_name = str(province_value.get("name", location_id))
					break
			row.add_child(_label("%s  •  %s  •  Сила %.0f  •  Мораль %d/100" % [unit_name, location_name, float(army.get("strength", 0.0)), int(army.get("morale", 0))], 12, "#e4e9e1"))
			if is_player_army:
				var controls := HBoxContainer.new()
				var destination := OptionButton.new()
				destination.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var targets := Historical4X.movement_targets(int(army.get("id", -1)))
				for target_value in targets:
					if typeof(target_value) != TYPE_DICTIONARY:
						continue
					var target: Dictionary = target_value
					destination.add_item(str(target.get("name", target.get("id", "Провинция"))))
					destination.set_item_metadata(destination.item_count - 1, str(target.get("id", "")))
				controls.add_child(destination)
				var move := _button("ПРИКАЗАТЬ ДВИЖЕНИЕ")
				move.disabled = targets.is_empty()
				move.pressed.connect(func():
					if destination.selected >= 0:
						Historical4X.move_army(int(army.get("id", -1)), str(destination.get_item_metadata(destination.selected)))
				)
				controls.add_child(move)
				var disband := _button("РАСФОРМИРОВАТЬ")
				disband.pressed.connect(func(): Historical4X.disband_army(int(army.get("id", -1))))
				controls.add_child(disband)
				row.add_child(controls)
			var destination_id := str(army.get("destination", ""))
			if not destination_id.is_empty():
				var destination_name := destination_id
				for province_value in provinces:
					if typeof(province_value) == TYPE_DICTIONARY and str(province_value.get("id", "")) == destination_id:
						destination_name = str(province_value.get("name", destination_id))
						break
				row.add_child(_label("Приказ: движение к %s" % destination_name, 10, "#d0bd8e"))
			forces.add_child(row)

func _toggle_auto_turns() -> void:
	if turn_timer == null:
		return
	GameState.auto_turn_enabled = not GameState.auto_turn_enabled
	if GameState.auto_turn_enabled:
		turn_timer.start()
		auto_turn_button.text = "Ⅱ ПАУЗА"
	else:
		turn_timer.stop()
		auto_turn_button.text = "▶ АВТО"

func _cycle_turn_speed() -> void:
	turn_speed = 1 if turn_speed == 5 else (2 if turn_speed == 1 else 5)
	GameState.auto_turn_speed = turn_speed
	speed_button.text = "x%d" % turn_speed
	if turn_timer != null:
		turn_timer.wait_time = 3.0 / float(turn_speed)


func _build_scenarios() -> void:
	var editor := _card("РЕДАКТОР СЦЕНАРИЕВ")
	editor.add_child(_label("Сохраняй текущую кампанию как отдельный сценарий: государство, провинции, экономика, дипломатия, армии и дата будут записаны в файл.", 11, "#aebfbd"))
	var name_input := LineEdit.new()
	name_input.placeholder_text = "Название сценария"
	name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	editor.add_child(name_input)
	var date_row := HBoxContainer.new()
	var year_input := SpinBox.new()
	year_input.min_value = 1
	year_input.max_value = 9999
	year_input.value = GameState.current_year
	year_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var month_input := SpinBox.new()
	month_input.min_value = 1
	month_input.max_value = 12
	month_input.value = GameState.current_month
	month_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var day_input := SpinBox.new()
	day_input.min_value = 1
	day_input.max_value = 30
	day_input.value = GameState.current_day
	day_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	date_row.add_child(year_input)
	date_row.add_child(month_input)
	date_row.add_child(day_input)
	editor.add_child(date_row)
	var save_button := _button("СОХРАНИТЬ СЦЕНАРИЙ")
	save_button.pressed.connect(func():
		if GameState.save_scenario(name_input.text, roundi(year_input.value), roundi(month_input.value), roundi(day_input.value)):
			_show_page("Сценарии")
	)
	editor.add_child(save_button)
	var saved := _card("СОХРАНЁННЫЕ СЦЕНАРИИ")
	var scenario_files := GameState.list_scenarios()
	if scenario_files.is_empty():
		saved.add_child(_label("Пока нет пользовательских сценариев.", 11, "#aebfbd"))
	else:
		for file_name in scenario_files:
			var row := HBoxContainer.new()
			var scenario_title := _label(file_name.trim_suffix(".json").replace("_", " "), 11, "#e4e9e1")
			scenario_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(scenario_title)
			var load_button := _button("ЗАГРУЗИТЬ")
			load_button.custom_minimum_size.x = 86
			load_button.pressed.connect(func():
				if GameState.load_scenario(file_name):
					_show_page("Обзор")
			)
			row.add_child(load_button)
			saved.add_child(row)
	saved.add_child(_label("Примечание: редактор сохраняет игровые снимки и дату начала. Исторические значения населения, экономики и границ для прошлых эпох ещё требуют отдельной базы данных.", 10, "#e4c98c"))

func _build_research() -> void:
	var card := _card("ТЕХНОЛОГИИ И ИССЛЕДОВАНИЯ")
	card.add_child(_label("Начни исследование. Прогресс увеличивается каждый игровой месяц.", 13, "#aebfbd"))
	if GameState.active_research != "":
		var active_cost := 100.0
		for technology in GameState.technologies:
			if str(technology.get("id", "")) == GameState.active_research:
				active_cost = float(technology.get("cost", 100.0))
				break
		card.add_child(_label("Текущее исследование: %s — %.1f / %.0f научных очков" % [_technology_name(GameState.active_research), float(GameState.research_progress), active_cost], 15, "#d9e7d8"))
		var progress := ProgressBar.new()
		progress.max_value = active_cost
		progress.value = GameState.research_progress
		card.add_child(progress)
	for technology in GameState.technologies:
		var id := str(technology.get("id", ""))
		var row := HBoxContainer.new()
		var details := VBoxContainer.new()
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		details.add_child(_label(str(technology.get("name", "")) + "  •  %.0f млн" % _number_or(technology.get("cost", 0), 0.0), 14, "#e4e9e1"))
		details.add_child(_label(str(technology.get("effect", "")), 12, "#9fb3b3"))
		row.add_child(details)
		var research_button := _button("ИЗУЧАТЬ")
		research_button.disabled = GameState.completed_research.has(id) or GameState.active_research != ""
		research_button.pressed.connect(GameState.start_research.bind(id))
		row.add_child(research_button)
		card.add_child(row)
	var completed := _card("ИЗУЧЕННЫЕ ТЕХНОЛОГИИ")
	var completed_text := "Пока нет завершённых исследований."
	if not GameState.completed_research.is_empty():
		completed_text = ""
		for technology_name in GameState.completed_research:
			if completed_text != "":
				completed_text += ", "
			completed_text += technology_name
	completed.add_child(_label(completed_text, 13, "#b8c8c6"))

func _refresh_current_page() -> void:
	_refresh_header()
	_refresh_log()
	if page_panel != null and page_panel.visible:
		_show_page(current_page)

func _select_map_mode(mode: String) -> void:
	if map_view != null:
		map_view.call("set_map_mode", mode)
	for mode_button in map_mode_buttons:
		mode_button.button_pressed = str(mode_button.get_meta("map_mode", "")) == mode

func _refresh_header() -> void:
	if top_stats == null:
		return
	date_label.text = "%02d.%d  •  ХОД %d" % [GameState.current_month, GameState.current_year, GameState.current_turn]
	var campaign: Dictionary = GameState.campaign_state
	var resources: Dictionary = campaign.get("resources", {})
	var economy: Dictionary = campaign.get("last_economy", {})
	var population := float(campaign.get("population", 0.0))
	top_stats.text = "КАЗНА %.1f   •   БАЛАНС %+.1f   •   НАСЕЛЕНИЕ %.1f млн" % [float(resources.get("gold", 0.0)), float(economy.get("balance", 0.0)), population]

func _refresh_log() -> void:
	if log_body == null:
		return
	for child in log_body.get_children():
		log_body.remove_child(child)
		child.queue_free()
	if GameState.event_log.is_empty():
		log_body.add_child(_label("Мирная обстановка • ожидаются события", 10, "#b8c8c6"))
	else:
		log_body.add_child(_label("ПОСЛЕДНЕЕ СОБЫТИЕ  •  " + GameState.event_log[0], 10, "#d0d9d2"))

func _select_city(city: String) -> void:
	selected_city = city
	_show_page("Строительство")

func _on_build_requested(building: Dictionary) -> void:
	GameState.build_in_city(selected_city, building)

func _technology_name(id: String) -> String:
	for technology in GameState.technologies:
		if str(technology.get("id", "")) == id:
			return str(technology.get("name", id))
	return id

func _button_action(text_value: String, target_page: String) -> Button:
	var result := _button(text_value)
	result.pressed.connect(func(): _show_page(target_page))
	return result

func _card(title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_panel_style(panel, "#2c3b3e", "#8c7953")
	page_body.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(column)
	column.add_child(_label(title, 11, "#d4bd86"))
	return column

func _label(text_value: String, font_size: int, color_value: String) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color(color_value))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _button(text_value: String) -> Button:
	var button := Button.new()
	button.text = text_value
	button.custom_minimum_size.y = 31
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 11)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#34464a")
	normal.border_color = Color("#8e7a50")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(2)
	normal.content_margin_left = 8
	normal.content_margin_right = 8
	normal.content_margin_top = 5
	normal.content_margin_bottom = 5
	var hover := normal.duplicate()
	hover.bg_color = Color("#465b58")
	hover.border_color = Color("#d7c18d")
	var pressed := normal.duplicate()
	pressed.bg_color = Color("#75613d")
	pressed.border_color = Color("#e1cc99")
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)
	button.add_theme_color_override("font_color", Color("#eee7d6"))
	button.add_theme_color_override("font_hover_color", Color("#fffaf0"))
	button.add_theme_color_override("font_pressed_color", Color("#fff0c8"))
	return button

func _apply_panel_style(panel: PanelContainer, background: String, border_color: String) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(background)
	style.border_color = Color(border_color)
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 9
	style.content_margin_bottom = 9
	panel.add_theme_stylebox_override("panel", style)

func _format_number(value: int) -> String:
	var raw := str(value)
	var result := ""
	for index in range(raw.length()):
		if index > 0 and (raw.length() - index) % 3 == 0:
			result += " "
		result += raw.substr(index, 1)
	return result
