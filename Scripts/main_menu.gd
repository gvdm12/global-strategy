extends Control

const WORLD_MAP_SCENE := "res://WorldMap.tscn"
const GAME_SCENE := "res://GameScreen.tscn"
const UI = preload("res://Scripts/strategy_theme.gd")

func _ready() -> void:
	$MenuMap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_menu()

func _build_menu() -> void:
	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 42
	top.offset_top = 28
	top.offset_right = -42
	top.offset_bottom = 78
	top.add_theme_constant_override("separation", 14)
	add_child(top)
	var crest := PanelContainer.new()
	crest.custom_minimum_size = Vector2(42, 42)
	UI.apply_panel(crest, "raised")
	top.add_child(crest)
	var crest_label := UI.label("✦", 25, UI.GOLD_LIGHT, false)
	crest_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crest_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crest.add_child(crest_label)
	var brand := VBoxContainer.new()
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brand.add_child(UI.label("WORLD DOMINION", 18, UI.TEXT, false))
	brand.add_child(UI.label("ГЛОБАЛЬНАЯ СТРАТЕГИЯ • WORLD ATLAS", 10, UI.GOLD_LIGHT, false))
	top.add_child(brand)
	var build := UI.label("EARLY ACCESS  •  BUILD 0.2", 10, UI.MUTED, false)
	build.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(build)

	var left := PanelContainer.new()
	left.position = Vector2(54, 118)
	left.size = Vector2(500, 650)
	UI.apply_panel(left, "dark")
	add_child(left)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 13)
	left.add_child(column)
	column.add_child(UI.label("СТРАТЕГИЧЕСКАЯ КАМПАНИЯ", 11, UI.GOLD_LIGHT, false))
	var title := UI.label("ТВОЯ ИСТОРИЯ.\nТВОЯ ДЕРЖАВА.", 37, UI.TEXT)
	title.add_theme_constant_override("line_spacing", -2)
	column.add_child(title)
	column.add_child(UI.label("Выбери страну, управляй её развитием и влияй на ход мировой истории.", 14, UI.MUTED))
	column.add_child(UI.divider())
	var new_game := Button.new()
	new_game.text = "НОВАЯ КАМПАНИЯ     →"
	new_game.custom_minimum_size.y = 54
	UI.apply_button(new_game, "gold", 15)
	new_game.pressed.connect(_open_world_map)
	column.add_child(new_game)
	if GameState.has_save():
		var resume := Button.new()
		resume.text = "ПРОДОЛЖИТЬ КАМПАНИЮ"
		resume.custom_minimum_size.y = 48
		UI.apply_button(resume, "default", 13)
		resume.pressed.connect(_resume_game)
		column.add_child(resume)
	var guide := Button.new()
	guide.text = "КАК ИГРАТЬ  •  ОСНОВНЫЕ СИСТЕМЫ"
	guide.custom_minimum_size.y = 44
	UI.apply_button(guide, "quiet", 12)
	guide.pressed.connect(_show_guide)
	column.add_child(guide)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)
	column.add_child(UI.divider())
	column.add_child(UI.label("Карта мира • дипломатия • экономика • политика\nПровинции • города • армия • исследования", 11, UI.MUTED))
	var quit := Button.new()
	quit.text = "ВЫХОД ИЗ ИГРЫ"
	quit.custom_minimum_size.y = 36
	UI.apply_button(quit, "quiet", 11)
	quit.pressed.connect(func(): get_tree().quit())
	column.add_child(quit)

	var right := PanelContainer.new()
	right.position = Vector2(610, 190)
	right.size = Vector2(520, 440)
	UI.apply_panel(right, "default")
	add_child(right)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 15)
	right.add_child(info)
	info.add_child(UI.label("МИР — ТВОЯ ШАХМАТНАЯ ДОСКА", 12, UI.GOLD_LIGHT, false))
	info.add_child(UI.label("Построй государство,\nкоторое останется в истории.", 27, UI.TEXT))
	info.add_child(UI.label("Каждый ход меняет положение страны. Решения в политике влияют на стабильность, бюджет и доверие. Экономика определяет возможности строительства и развития.", 13, UI.MUTED))
	info.add_child(UI.divider())
	_add_feature(info, "01  ГОСУДАРСТВО", "Управляй политикой, налогами, населением и внутренней стабильностью.")
	_add_feature(info, "02  МИРОВАЯ АРЕНА", "Заключай торговые соглашения, союзы и пакты, выстраивай отношения.")
	_add_feature(info, "03  РАЗВИТИЕ", "Строй объекты, развивай города и регионы, открывай технологии.")
	_add_feature(info, "04  КАРТА И ТЕРРИТОРИИ", "Изучай границы стран, провинции, владения и стратегические регионы.")

	var footer := UI.label("УПРАВЛЕНИЕ: ЛКМ — выбор • Зажать ЛКМ — перемещение карты • Колесо — масштаб", 10, UI.MUTED, false)
	footer.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_left = 58
	footer.offset_top = -40
	footer.offset_right = -58
	footer.offset_bottom = -16
	add_child(footer)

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
