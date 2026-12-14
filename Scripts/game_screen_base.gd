extends Control

const MAIN_MENU_SCENE := "res://MainMenu.tscn"
const CITIES_PATH := "res://Data/world_cities.json"
const MAP_CANVAS_SCRIPT = preload("res://Scripts/map_canvas.gd")
const UI = preload("res://Scripts/strategy_theme.gd")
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
var income_stats: Label
var diplomacy_stats: Label
var stability_stats: Label
var prestige_stats: Label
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
var outcome_dialog_shown := false
var event_notification_timer: Timer
var event_notification_panel: PanelContainer
var event_bar: PanelContainer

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
	if not GameState.ui_dirty.is_connected(_refresh_current_page):
		GameState.ui_dirty.connect(_refresh_current_page)
	if not Historical4X.campaign_changed.is_connected(_refresh_current_page):
		Historical4X.campaign_changed.connect(_refresh_current_page)
	if not GameState.log_added.is_connected(_on_log_added):
		GameState.log_added.connect(_on_log_added)
	_load_cities()
	_build_interface()
	turn_speed = clampi(int(GameState.auto_turn_speed), 1, 5)
	if speed_button != null:
		speed_button.text = "x%d" % turn_speed
	if turn_timer != null:
		turn_timer.wait_time = 3.0 / float(turn_speed)
	_refresh_header()
	if not GameState.ui_dirty.is_connected(_show_campaign_outcome):
		GameState.ui_dirty.connect(_show_campaign_outcome)
	_show_campaign_outcome()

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
	# Full-screen atlas; management UI is deliberately hidden until requested.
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
	header.name = "TopStatusBar"
	header.z_index = 8
	header.set_anchors_preset(Control.PRESET_TOP_WIDE)
	header.offset_left = 10
	header.offset_top = 8
	header.offset_right = -10
	header.offset_bottom = 58
	header.mouse_filter = Control.MOUSE_FILTER_STOP
	_apply_panel_style(header, "#17252b", "#9b8455")
	add_child(header)
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 9)
	header.add_child(header_row)

	var menu_button := _button("☰")
	menu_button.custom_minimum_size = Vector2(38, 34)
	menu_button.tooltip_text = "Открыть разделы управления государством"
	header_row.add_child(menu_button)

	var identity := VBoxContainer.new()
	identity.custom_minimum_size.x = 150
	identity.add_child(_label(_country_flag(str(GameState.country_profile.get("id", ""))) + " " + GameState.country_state.country_name.to_upper(), 12, "#f2ead8"))
	date_label = _label("", 10, "#d0bd8e")
	date_label.tooltip_text = "Текущая дата кампании и номер хода"
	identity.add_child(date_label)
	header_row.add_child(identity)

	var stats_panel := PanelContainer.new()
	stats_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_panel_style(stats_panel, "#202f34", "#4d6060")
	header_row.add_child(stats_panel)
	var resource_row := HBoxContainer.new()
	resource_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resource_row.alignment = BoxContainer.ALIGNMENT_CENTER
	resource_row.add_theme_constant_override("separation", 14)
	stats_panel.add_child(resource_row)
	top_stats = _label("¤ 0", 10, "#e9e1cf")
	income_stats = _label("+0/мес.", 10, "#d9e7d8")
	diplomacy_stats = _label("✧ 0", 10, "#d9c58f")
	stability_stats = _label("◆ 0", 10, "#d9e7d8")
	prestige_stats = _label("★ 0", 10, "#e8d5a5")
	for resource_label in [top_stats, income_stats, diplomacy_stats, stability_stats, prestige_stats]:
		resource_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		resource_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		resource_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		resource_row.add_child(resource_label)

	speed_button = _button("x1")
	speed_button.custom_minimum_size = Vector2(42, 34)
	speed_button.tooltip_text = "Скорость автоматического хода"
	speed_button.pressed.connect(_cycle_turn_speed)
	header_row.add_child(speed_button)
	auto_turn_button = _button("Ⅱ")
	auto_turn_button.custom_minimum_size = Vector2(38, 34)
	auto_turn_button.tooltip_text = "Пауза / автоматический ход"
	auto_turn_button.pressed.connect(_toggle_auto_turns)
	header_row.add_child(auto_turn_button)

	turn_timer = Timer.new()
	turn_timer.wait_time = 3.0
	turn_timer.timeout.connect(func(): GameState.advance_turn())
	add_child(turn_timer)

	var navigation_panel := PanelContainer.new()
	navigation_panel.name = "NavigationPanel"
	navigation_panel.z_index = 12
	navigation_panel.clip_contents = true
	navigation_panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	navigation_panel.offset_left = 10
	navigation_panel.offset_top = 68
	navigation_panel.offset_right = 220
	navigation_panel.offset_bottom = -66
	navigation_panel.custom_minimum_size.x = 210
	navigation_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_apply_panel_style(navigation_panel, "#17252b", "#9b8455")
	add_child(navigation_panel)
	var navigation_column := VBoxContainer.new()
	navigation_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	navigation_column.add_theme_constant_override("separation", 5)
	navigation_panel.add_child(navigation_column)
	var navigation_heading := HBoxContainer.new()
	navigation_heading.add_child(_label("УПРАВЛЕНИЕ", 10, "#d4bd86"))
	var nav_close := _button("✕")
	nav_close.custom_minimum_size = Vector2(26, 25)
	nav_close.pressed.connect(func(): navigation_panel.hide())
	navigation_heading.add_child(nav_close)
	navigation_column.add_child(navigation_heading)
	var navigation_scroll := ScrollContainer.new()
	navigation_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	navigation_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	navigation_scroll.clip_contents = true
	navigation_column.add_child(navigation_scroll)
	var navigation := VBoxContainer.new()
	navigation.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	navigation.add_theme_constant_override("separation", 4)
	navigation_scroll.add_child(navigation)
	for page in ["Обзор", "Рейтинг", "Политика", "Экономика", "Города", "Регионы", "Строительство", "Армия", "Дипломатия", "Исследования", "Историческая 4X", "Сценарии", "Настройки", "Журнал событий", "Руководство"]:
		var nav_button := _button(page)
		nav_button.toggle_mode = true
		nav_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nav_button.custom_minimum_size = Vector2(0, 34)
		nav_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nav_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		nav_button.add_theme_font_size_override("font_size", 9)
		nav_button.pressed.connect(_show_page.bind(page))
		navigation.add_child(nav_button)
		navigation_buttons.append(nav_button)
	var back_button := _button("←  ВЫБОР СТРАНЫ")
	back_button.custom_minimum_size = Vector2(0, 34)
	back_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	back_button.pressed.connect(func(): get_tree().change_scene_to_file("res://WorldMap.tscn"))
	navigation_column.add_child(back_button)
	navigation_panel.hide()
	menu_button.pressed.connect(func():
		navigation_panel.visible = not navigation_panel.visible
		if map_context_panel != null and map_context_panel.visible:
			_position_map_context_panel()
	)

	page_panel = PanelContainer.new()
	page_panel.name = "PagePanel"
	page_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	var panel_width := clampf(size.x * 0.25, 320.0, 420.0)
	page_panel.z_index = 10
	page_panel.clip_contents = true
	page_panel.offset_left = -panel_width - 10.0
	page_panel.offset_top = 68
	page_panel.offset_right = -10
	page_panel.offset_bottom = -66
	page_panel.custom_minimum_size = Vector2(panel_width, 0)
	page_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_apply_panel_style(page_panel, "#202f34", "#a58b59")
	add_child(page_panel)
	var panel_column := VBoxContainer.new()
	panel_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel_column.add_theme_constant_override("separation", 6)
	page_panel.add_child(panel_column)
	var panel_header := HBoxContainer.new()
	panel_column.add_child(panel_header)
	page_title = _label("ОБЗОР", 14, "#e8d5a5")
	page_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_header.add_child(page_title)
	var close_button := _button("✕")
	close_button.custom_minimum_size = Vector2(28, 27)
	close_button.tooltip_text = "Закрыть окно и вернуться к карте"
	close_button.pressed.connect(func(): page_panel.hide())
	panel_header.add_child(close_button)
	panel_column.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.clip_contents = true
	panel_column.add_child(scroll)
	page_body = VBoxContainer.new()
	page_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_body.clip_contents = true
	page_body.add_theme_constant_override("separation", 7)
	page_body.custom_minimum_size.x = 0
	scroll.add_child(page_body)
	page_panel.hide()

	event_bar = PanelContainer.new()
	event_bar.name = "EventNotificationPanel"
	event_bar.z_index = 20
	event_bar.set_anchors_preset(Control.PRESET_TOP_LEFT)
	event_bar.offset_left = 10
	event_bar.offset_top = 114
	event_bar.offset_right = 360
	event_bar.offset_bottom = 158
	event_bar.custom_minimum_size = Vector2(350, 44)
	event_bar.clip_contents = true
	event_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_panel_style(event_bar, "#17252b", "#746343")
	add_child(event_bar)
	log_body = VBoxContainer.new()
	log_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	event_bar.add_child(log_body)
	_refresh_log()
	event_bar.hide()
	event_notification_panel = event_bar
	event_notification_timer = Timer.new()
	event_notification_timer.one_shot = true
	event_notification_timer.wait_time = 5.0
	event_notification_timer.timeout.connect(func(): event_bar.hide())
	add_child(event_notification_timer)

	var modes_panel := PanelContainer.new()
	modes_panel.name = "MapModesPanel"
	modes_panel.z_index = 8
	modes_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	modes_panel.offset_left = 10
	modes_panel.offset_top = 68
	modes_panel.offset_right = 390
	modes_panel.offset_bottom = 108
	modes_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_apply_panel_style(modes_panel, "#17252b", "#9b8455")
	add_child(modes_panel)
	var modes_row := HBoxContainer.new()
	modes_row.add_theme_constant_override("separation", 3)
	modes_panel.add_child(modes_row)
	for mode_data in [
		{"label":"ПОЛИТИКА", "mode":"political"},
		{"label":"НАСЕЛЕНИЕ", "mode":"population"},
		{"label":"ДОХОД", "mode":"income"},
		{"label":"ДИПЛОМАТИЯ", "mode":"diplomacy"},
		{"label":"ВОЙНА", "mode":"war"}
	]:
		var mode_button := _button(str(mode_data["label"]))
		mode_button.toggle_mode = true
		mode_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mode_button.custom_minimum_size.y = 27
		mode_button.add_theme_font_size_override("font_size", 8)
		mode_button.set_meta("map_mode", str(mode_data["mode"]))
		mode_button.pressed.connect(_select_map_mode.bind(str(mode_data["mode"])))
		modes_row.add_child(mode_button)
		map_mode_buttons.append(mode_button)
	_select_map_mode("political")

	var bottom_navigation_panel := PanelContainer.new()
	bottom_navigation_panel.name = "BottomNavigationPanel"
	bottom_navigation_panel.z_index = 8
	bottom_navigation_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_navigation_panel.offset_left = 10
	bottom_navigation_panel.offset_top = -58
	bottom_navigation_panel.offset_right = -220
	bottom_navigation_panel.offset_bottom = -8
	_apply_panel_style(bottom_navigation_panel, "#17252b", "#9b8455")
	add_child(bottom_navigation_panel)
	var bottom_navigation := HBoxContainer.new()
	bottom_navigation.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_navigation.add_theme_constant_override("separation", 5)
	bottom_navigation_panel.add_child(bottom_navigation)
	for entry in [
		{"label":"♜  Политика", "page":"Политика"},
		{"label":"¤  Экономика", "page":"Экономика"},
		{"label":"⚑  Армия", "page":"Армия"},
		{"label":"✧  Дипломатия", "page":"Дипломатия"},
		{"label":"⌘  Исследования", "page":"Исследования"},
		{"label":"▤  События", "page":"Журнал событий"}
	]:
		var page_name := str(entry["page"])
		var bottom_button := _button(str(entry["label"]))
		bottom_button.set_meta("page", page_name)
		bottom_button.toggle_mode = true
		bottom_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bottom_button.custom_minimum_size = Vector2(0, 36)
		bottom_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		bottom_button.add_theme_font_size_override("font_size", 10)
		bottom_button.pressed.connect(_show_page.bind(page_name))
		bottom_navigation.add_child(bottom_button)
		navigation_buttons.append(bottom_button)

	var zoom_panel := PanelContainer.new()
	zoom_panel.name = "ZoomPanel"
	zoom_panel.z_index = 8
	zoom_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	zoom_panel.offset_left = -52
	zoom_panel.offset_top = -154
	zoom_panel.offset_right = -10
	zoom_panel.offset_bottom = -66
	zoom_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_apply_panel_style(zoom_panel, "#17252b", "#9b8455")
	add_child(zoom_panel)
	var zoom_column := VBoxContainer.new()
	zoom_column.add_theme_constant_override("separation", 2)
	zoom_panel.add_child(zoom_column)
	for zoom_entry in [{"text":"+","tip":"Приблизить"},{"text":"−","tip":"Отдалить"},{"text":"◎","tip":"Показать весь мир"}]:
		var zoom_button := _button(str(zoom_entry["text"]))
		zoom_button.custom_minimum_size = Vector2(30, 26)
		zoom_button.tooltip_text = str(zoom_entry["tip"])
		if zoom_entry["text"] == "+":
			zoom_button.pressed.connect(func(): map_view.call("zoom_in"))
		elif zoom_entry["text"] == "−":
			zoom_button.pressed.connect(func(): map_view.call("zoom_out"))
		else:
			zoom_button.pressed.connect(func(): map_view.call("reset_view"))
		zoom_column.add_child(zoom_button)

	var advance_button := _button("СЛЕДУЮЩИЙ ХОД  ▶")
	advance_button.name = "AdvanceTurnButton"
	advance_button.z_index = 16
	advance_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	advance_button.offset_left = -205
	advance_button.offset_top = -60
	advance_button.offset_right = -62
	advance_button.offset_bottom = -10
	advance_button.custom_minimum_size = Vector2(143, 48)
	advance_button.tooltip_text = "Продвинуть кампанию на один месяц"
	advance_button.add_theme_font_size_override("font_size", 12)
	advance_button.pressed.connect(func(): GameState.advance_turn())
	add_child(advance_button)

	_show_page("Обзор")
	page_panel.hide()

func _animate_panel_in(panel: Control) -> void:
	if panel == null:
		return
	var target_position := panel.position
	panel.modulate.a = 0.0
	panel.position = target_position + Vector2(0.0, 8.0)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(panel, "modulate:a", 1.0, 0.18)
	tween.tween_property(panel, "position", target_position, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _show_page(page: String) -> void:
	if page_body == null:
		return
	var was_visible := page_panel.visible
	current_page = page
	for nav_button in navigation_buttons:
		var nav_page := str(nav_button.get_meta("page", nav_button.text))
		nav_button.button_pressed = nav_page == page
	page_panel.visible = true
	if map_context_panel != null and map_context_panel.visible:
		map_context_panel.hide()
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
		"Настройки":
			_build_settings()
		"Журнал событий":
			_build_event_journal()
		"Руководство":
			_build_guide()
	_style_page_controls(page_body)
	_refresh_header()
	if page_panel.visible and not was_visible:
		_animate_panel_in(page_panel)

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


func _build_event_journal() -> void:
	page_body.add_child(_label("ХРОНИКА КАМПАНИИ", 13, "#d4bd86"))
	var entries: Array = GameState.event_log
	if entries.is_empty():
		page_body.add_child(_label("Событий пока нет. Продвигай ход, чтобы пополнять хронику.", 11, "#a9b3ad"))
		return
	for index in range(entries.size()):
		var entry := PanelContainer.new()
		_apply_panel_style(entry, "#17262b", "#435653")
		var text_label := _label("%03d  %s" % [entries.size() - index, str(entries[index])], 11, "#e9e1cf")
		text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		entry.add_child(text_label)
		page_body.add_child(entry)

func _on_log_added(_message: String) -> void:
	if event_bar == null or log_body == null:
		return
	_refresh_log()
	event_bar.show()
	if event_notification_timer != null:
		event_notification_timer.start()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_SPACE:
			if turn_timer != null:
				if turn_timer.is_stopped():
					_toggle_auto_turns()
				else:
					turn_timer.stop()
					GameState.auto_turn_enabled = false
					if auto_turn_button != null:
						auto_turn_button.text = "▶ АВТО"
			get_viewport().set_input_as_handled()
		KEY_KP_ADD, KEY_EQUAL:
			_cycle_turn_speed()
			get_viewport().set_input_as_handled()
		KEY_KP_SUBTRACT, KEY_MINUS:
			_cycle_turn_speed()
			_cycle_turn_speed()
			_cycle_turn_speed()
			_cycle_turn_speed()
			get_viewport().set_input_as_handled()
		KEY_1:
			_select_map_mode("political")
			get_viewport().set_input_as_handled()
		KEY_2:
			_select_map_mode("population")
			get_viewport().set_input_as_handled()
		KEY_3:
			_select_map_mode("income")
			get_viewport().set_input_as_handled()
		KEY_4:
			_select_map_mode("diplomacy")
			get_viewport().set_input_as_handled()
		KEY_5:
			_select_map_mode("war")
			get_viewport().set_input_as_handled()


func _select_map_mode(mode: String) -> void:
	if map_view != null:
		map_view.call("set_map_mode", mode)
	for mode_button in map_mode_buttons:
		mode_button.button_pressed = str(mode_button.get_meta("map_mode", "")) == mode

func _show_campaign_outcome() -> void:
	if outcome_dialog_shown or GameState.campaign_state.is_empty():
		return
	var outcome := str(GameState.campaign_state.get("outcome", ""))
	if outcome.is_empty():
		return
	outcome_dialog_shown = true
	if turn_timer != null:
		turn_timer.stop()
		GameState.auto_turn_enabled = false
	var owned := int(GameState.campaign_state.get("owned_provinces", 0))
	var armies_value: Variant = GameState.campaign_state.get("armies", [])
	var armies: int = armies_value.size() if armies_value is Array else 0
	var wars := 0
	for relation_value in GameState.campaign_state.get("relations", []):
		if typeof(relation_value) == TYPE_DICTIONARY and str(relation_value.get("status", "")) == "war":
			wars += 1
	var title_text := "ПОБЕДА" if outcome == "victory" else "ПОРАЖЕНИЕ"
	var details := Historical4X.outcome_description()
	details += "\n\nСТАТИСТИКА КАМПАНИИ"
	details += "\nДата: %02d.%04d" % [int(GameState.campaign_state.get("month", 1)), int(GameState.campaign_state.get("year", 1936))]
	var occupied := int(GameState.campaign_state.get("statistics", {}).get("occupied_provinces", 0))
	var population := float(GameState.campaign_state.get("statistics", {}).get("population", GameState.campaign_state.get("population", 0.0)))
	var prestige := int(GameState.campaign_state.get("prestige", 0))
	var treasury := float(GameState.campaign_state.get("resources", {}).get("gold", 0.0))
	details += "\nХодов: %d\nПровинций под контролем: %d\nОккупировано: %d\nНаселение: %.1f млн\nАрмий: %d\nАктивных войн: %d\nПрестиж: %d\nКазна: %.1f" % [int(GameState.campaign_state.get("turn", 1)), owned, occupied, population, armies, wars, prestige, treasury]
	var dialog := AcceptDialog.new()
	dialog.title = title_text
	dialog.dialog_text = details
	dialog.ok_button_text = "В ГЛАВНОЕ МЕНЮ"
	dialog.confirmed.connect(func(): get_tree().change_scene_to_file(MAIN_MENU_SCENE))
	add_child(dialog)
	dialog.popup_centered(Vector2i(560, 420))

# Virtual extension points implemented by the UI layers.
# Keeping their declarations in the base script lets Godot parse this class
# before it loads the derived UI scripts.
func _refresh_current_page() -> void:
	pass

func _refresh_header() -> void:
	pass

func _refresh_log() -> void:
	pass

func _on_campaign_country_selected(_country_name: String) -> void:
	pass

func _on_regions_loaded(_country_name: String, _regions: Array) -> void:
	pass

func _on_region_selected(_region_id: String, _region_name: String) -> void:
	pass

func _on_historical_province_selected(_province_id: String, _province_name: String) -> void:
	pass

func _on_map_empty_space_clicked() -> void:
	pass

func _toggle_auto_turns() -> void:
	pass

func _cycle_turn_speed() -> void:
	pass

func _select_city(_city: String) -> void:
	pass

func _on_build_requested(_building: Dictionary) -> void:
	pass

func _build_overview() -> void:
	pass

func _build_world_ranking() -> void:
	pass

func _build_politics() -> void:
	pass

func _build_economy() -> void:
	pass

func _build_cities() -> void:
	pass

func _build_regions() -> void:
	pass

func _build_construction() -> void:
	pass

func _build_army() -> void:
	pass

func _build_diplomacy() -> void:
	pass

func _build_research() -> void:
	pass

func _build_historical_4x() -> void:
	pass

func _build_scenarios() -> void:
	pass

func _build_settings() -> void:
	pass

func _build_guide() -> void:
	pass

func _card(_title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_panel_style(panel, "#2c3b3e", "#8c7953")
	page_body.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(column)
	column.add_child(_label(_title, 11, "#d4bd86"))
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
	button.pressed.connect(func(): AudioFeedback.play("click"))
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

# 4X action hooks are overridden by game_screen_ui_2.gd.
func _refresh_4x_page() -> void:
	pass

func _set_4x_budget(_category: String, _value: float) -> void:
	pass

func _queue_4x_construction(_province_id: String, _building_id: String) -> void:
	pass

func _start_4x_research(_technology_id: String) -> void:
	pass

func _toggle_4x_law(_law_id: String) -> void:
	pass

func _improve_4x_relations(_target_id: String) -> void:
	pass

func _insult_4x_country(_target_id: String) -> void:
	pass

func _rival_4x_country(_target_id: String) -> void:
	pass

func _claim_4x_territory(_target_id: String, _province_id: String) -> void:
	pass

func _offer_4x_peace(_target_id: String) -> void:
	pass

func _diplomacy_4x_action(_target_id: String, _action: String) -> void:
	pass

func _recruit_4x_unit(_unit_id: String) -> void:
	pass

func _recruit_4x_unit_at(_unit_id: String, _province_id: String) -> void:
	pass

func _move_4x_army(_army_id: int, _target_id: String) -> void:
	pass

func _resolve_4x_event(_option_index: int) -> void:
	pass

func _set_4x_government(_form_id: String) -> void:
	pass

func _appoint_selected_4x_minister(_portfolio: String, _candidate_select: OptionButton, _candidate_ids: Array) -> void:
	pass

func _appoint_4x_minister(_portfolio: String, _candidate_id: String) -> void:
	pass

func _resolve_4x_political_event(_choice: String) -> void:
	pass

func _call_4x_no_confidence_vote() -> void:
	pass

func _resolve_4x_political_crisis(_action: String) -> void:
	pass

func _resolve_4x_social_tension(_action: String) -> void:
	pass

func _set_4x_difficulty(_level: String) -> void:
	pass

func _choose_4x_spirit(_choice_id: String) -> void:
	pass

func _button_action(text_value: String, target_page: String) -> Button:
	var result := _button(text_value)
	result.pressed.connect(func(): _show_page(target_page))
	return result

func _format_number(value: int) -> String:
	return str(value)


func _country_flag(country_code: String) -> String:
	return ScenarioNames.flag_emoji(country_code)

