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
	dialog.dialog_text = "Выбери историческую точку старта. Для сценариев с неполной базой неизвестные сведения будут явно отмечены."
	var options := OptionButton.new()
	options.add_item("1936 — Мир на пороге перемен", 0)
	options.add_item("1914 — Мир перед Первой мировой войной", 1)
	options.add_item("2025 — Современный мир", 2)
	options.select(0)
	dialog.add_child(options)
	dialog.confirmed.connect(func():
		GameState.pending_scenario_id = ["world_1936", "world_1914", "world_2025"][options.selected]
		get_tree().change_scene_to_file(WORLD_MAP_SCENE)
	)
	add_child(dialog)
	dialog.popup_centered(Vector2i(560, 190))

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
