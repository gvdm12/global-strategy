extends Control

const WORLD_MAP_SCENE := "res://WorldMap.tscn"
const GAME_SCENE := "res://GameScreen.tscn"
const UI = preload("res://Scripts/strategy_theme.gd")

func _ready() -> void:
	$MenuMap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_menu()

func _build_menu() -> void:
	# Keep the world atlas visible; the menu is a compact overlay rather than a blocking screen.
	var top := PanelContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 18
	top.offset_top = 14
	top.offset_right = -18
	top.offset_bottom = 72
	UI.apply_panel(top, "dark")
	add_child(top)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	top.add_child(top_row)
	var crest := PanelContainer.new()
	crest.custom_minimum_size = Vector2(40, 40)
	UI.apply_panel(crest, "raised")
	top_row.add_child(crest)
	var crest_label := UI.label("✦", 24, UI.GOLD_LIGHT, false)
	crest_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crest_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crest.add_child(crest_label)
	var brand := VBoxContainer.new()
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brand.add_child(UI.label("WORLD DOMINION", 17, UI.TEXT, false))
	brand.add_child(UI.label("ГЛОБАЛЬНАЯ ИСТОРИЧЕСКАЯ СТРАТЕГИЯ", 9, UI.GOLD_LIGHT, false))
	top_row.add_child(brand)
	top_row.add_child(UI.label("EARLY ACCESS • 0.2", 9, UI.MUTED, false))

	var left := PanelContainer.new()
	left.position = Vector2(22, 92)
	left.custom_minimum_size = Vector2(310, 0)
	left.size = Vector2(310, 420)
	UI.apply_panel(left, "dark")
	add_child(left)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	left.add_child(column)
	column.add_child(UI.label("СТРАТЕГИЧЕСКАЯ КАМПАНИЯ", 10, UI.GOLD_LIGHT, false))
	var title := UI.label("ТВОЯ ИСТОРИЯ.\nТВОЯ ДЕРЖАВА.", 27, UI.TEXT)
	title.add_theme_constant_override("line_spacing", -2)
	column.add_child(title)
	column.add_child(UI.label("Выбери историческую эпоху, затем государство прямо на карте мира.", 12, UI.MUTED))
	column.add_child(UI.divider())
	var new_game := Button.new()
	new_game.text = "НОВАЯ КАМПАНИЯ  →"
	new_game.custom_minimum_size.y = 48
	UI.apply_button(new_game, "gold", 14)
	new_game.pressed.connect(_open_world_map)
	column.add_child(new_game)
	if GameState.has_save():
		var resume := Button.new()
		resume.text = "ПРОДОЛЖИТЬ КАМПАНИЮ"
		resume.custom_minimum_size.y = 42
		UI.apply_button(resume, "default", 12)
		resume.pressed.connect(_resume_game)
		column.add_child(resume)
	var guide := Button.new()
	guide.text = "КАК ИГРАТЬ"
	guide.custom_minimum_size.y = 38
	UI.apply_button(guide, "quiet", 11)
	guide.pressed.connect(_show_guide)
	column.add_child(guide)
	var settings_button := Button.new()
	settings_button.text = "НАСТРОЙКИ"
	settings_button.custom_minimum_size.y = 36
	UI.apply_button(settings_button, "quiet", 11)
	settings_button.pressed.connect(_open_settings)
	column.add_child(settings_button)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)
	column.add_child(UI.label("ЛКМ — выбор • Зажать ЛКМ — перемещение\nКолесо мыши — масштаб карты", 9, UI.MUTED))
	var quit := Button.new()
	quit.text = "ВЫХОД"
	quit.custom_minimum_size.y = 32
	UI.apply_button(quit, "quiet", 10)
	quit.pressed.connect(func(): get_tree().quit())
	column.add_child(quit)

func _add_feature(parent: VBoxContainer, heading: String, description: String) -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.add_child(UI.label(heading, 12, UI.GOLD_LIGHT, false))
	row.add_child(UI.label(description, 11, UI.TEXT))
	parent.add_child(row)

func _open_world_map() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "ВЫБОР СЦЕНАРИЯ"
	dialog.dialog_text = "Выбери эпоху. Карта показывает стартовое распределение территорий; серым отмечены территории без подтверждённых данных."
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	dialog.add_child(content)
	var preview := Control.new()
	preview.set_script(load("res://Scripts/scenario_preview.gd"))
	preview.custom_minimum_size = Vector2(500, 190)
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(preview)
	var options := OptionButton.new()
	options.add_item("1936 — Мир на пороге перемен", 0)
	options.add_item("1914 — Мир перед Первой мировой войной", 1)
	options.add_item("2025 — Современный мир", 2)
	options.select(0)
	var boundary_warning := UI.label("", 10, UI.GOLD_LIGHT, false)
	boundary_warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	boundary_warning.custom_minimum_size.y = 34
	content.add_child(boundary_warning)
	var update_boundary_warning := func(index: int) -> void:
		if index == 0:
			boundary_warning.text = "Важно: для 1936 года используются современные геометрические границы провинций; исторические владельцы и названия накладываются отдельно."
		elif index == 1:
			boundary_warning.text = "Важно: для 1914 года используются современные геометрические границы провинций; исторические владельцы и названия накладываются отдельно."
		elif not WorldMapData.call("_has_2025_map_files"):
			boundary_warning.text = "Внимание: отдельный набор геометрии 2025 года отсутствует. Будет использована базовая карта провинций."
		else:
			boundary_warning.text = "Для современного сценария загружена отдельная карта границ."
	update_boundary_warning.call(options.selected)
	options.item_selected.connect(func(index: int):
		preview.call("set_scenario", ["world_1936", "world_1914", "world_2025"][index])
		update_boundary_warning.call(index)
	)
	content.add_child(options)
	var difficulty := OptionButton.new()
	difficulty.add_item("Лёгкая сложность", 0)
	difficulty.add_item("Нормальная сложность", 1)
	difficulty.add_item("Сложная сложность", 2)
	difficulty.select(1 if GameState.pending_difficulty == "normal" else (2 if GameState.pending_difficulty == "hard" else 0))
	content.add_child(difficulty)
	var historicity := OptionButton.new()
	historicity.add_item("Исторический режим", 0)
	historicity.add_item("Свободное развитие", 1)
	historicity.select(1 if GameState.pending_historicity == "sandbox" else 0)
	content.add_child(historicity)
	dialog.confirmed.connect(func():
		GameState.pending_scenario_id = ["world_1936", "world_1914", "world_2025"][options.selected]
		GameState.pending_difficulty = ["easy", "normal", "hard"][difficulty.selected]
		GameState.pending_historicity = "sandbox" if historicity.selected == 1 else "historical"
		get_tree().change_scene_to_file(WORLD_MAP_SCENE)
	)
	add_child(dialog)
	dialog.popup_centered(Vector2i(640, 500))

func _open_settings() -> void:
	var dialog := AcceptDialog.new()
	dialog.title = "НАСТРОЙКИ ИГРЫ"
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	dialog.add_child(content)
	var volume_label := UI.label("Громкость: %d%%" % roundi(float(GameState.user_settings.get("master_volume", 0.8)) * 100.0), 11, UI.TEXT, false)
	content.add_child(volume_label)
	var volume := HSlider.new()
	volume.min_value = 0.0
	volume.max_value = 1.0
	volume.step = 0.05
	volume.value = float(GameState.user_settings.get("master_volume", 0.8))
	volume.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volume.value_changed.connect(func(value: float):
		GameState.set_user_setting("master_volume", value)
		volume_label.text = "Громкость: %d%%" % roundi(value * 100.0)
	)
	content.add_child(volume)
	content.add_child(UI.label("Скорость автоматического хода", 11, UI.TEXT, false))
	var speed := OptionButton.new()
	var speeds := [1, 2, 3, 5]
	for value in speeds:
		speed.add_item("x%d" % value, value)
	var current_speed := int(GameState.user_settings.get("auto_turn_speed", 1))
	speed.select(speeds.find(current_speed) if speeds.has(current_speed) else 0)
	speed.item_selected.connect(func(index: int):
		GameState.set_user_setting("auto_turn_speed", speeds[index])
	)
	content.add_child(speed)
	content.add_child(UI.label("Язык интерфейса", 11, UI.TEXT, false))
	var language := OptionButton.new()
	language.add_item("Русский", 0)
	language.add_item("English", 1)
	language.select(1 if str(GameState.user_settings.get("language", "ru")) == "en" else 0)
	language.item_selected.connect(func(index: int):
		GameState.set_user_setting("language", "en" if index == 1 else "ru")
	)
	content.add_child(language)
	content.add_child(UI.label("Выбор языка сохраняется. Полный перевод всех игровых экранов будет добавлен отдельно.", 9, UI.MUTED))
	add_child(dialog)
	dialog.popup_centered(Vector2i(420, 340))

func _resume_game() -> void:
	if GameState.load_game():
		get_tree().change_scene_to_file(GAME_SCENE)

func _show_guide() -> void:
	var dialog := AcceptDialog.new()
	dialog.title = "КАК ИГРАТЬ"
	dialog.dialog_text = "1. Выбери государство на карте мира.\n\n2. На панели управления изучи обзор страны и выбери направление: политика, экономика, города, регионы, строительство, армия, дипломатия или исследования.\n\n3. Используй кнопку «Следующий день», чтобы продвигать время. Включи автоматический ход, если хочешь ускорить симуляцию.\n\n4. Следи за казной и бюджетом: доходы должны покрывать расходы. Строй объекты и развивай инфраструктуру.\n\n5. В дипломатии выбирай государство на карте или в списке, затем заключай соглашения и следи за отношениями.\n\n6. Переключай режимы карты, чтобы увидеть население, экономику, развитие и владение."
	dialog.ok_button_text = "ПОНЯТНО"
	add_child(dialog)
	dialog.popup_centered(Vector2i(620, 480))
