extends "res://Scripts/game_screen_ui_3.gd"

var map_context_panel: PanelContainer
var map_context_body: VBoxContainer
var map_context_title: Label
var campaign_outcome_panel: PanelContainer
var outcome_panel_dismissed := false
var peace_offer_panel: PanelContainer
var peace_offer_target_id := ""
var peace_offer_province_ids: Array[String] = []
var peace_offer_checks: Array[CheckBox] = []
var peace_offer_settlement: OptionButton
var peace_offer_scroll: ScrollContainer
var peace_offer_reparations: SpinBox
var peace_offer_send: Button
var peace_offer_status: Label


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

func _build_settings() -> void:
	var audio_card := _card("ЗВУК")
	audio_card.add_child(_label("Общая громкость игры", 11, "#aebfbd"))
	var volume := HSlider.new()
	volume.min_value = 0.0
	volume.max_value = 1.0
	volume.step = 0.05
	volume.value = float(GameState.user_settings.get("master_volume", 0.8))
	volume.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volume.value_changed.connect(func(value: float): GameState.set_user_setting("master_volume", value))
	audio_card.add_child(volume)
	var gameplay_card := _card("ИГРОВОЙ ПРОЦЕСС")
	var speed := OptionButton.new()
	var speeds := [1, 2, 3, 5]
	for value in speeds:
		speed.add_item("x%d" % value, value)
	var current_speed := int(GameState.user_settings.get("auto_turn_speed", 1))
	speed.select(speeds.find(current_speed) if speeds.has(current_speed) else 0)
	speed.item_selected.connect(func(index: int):
		turn_speed = speeds[index]
		GameState.set_user_setting("auto_turn_speed", turn_speed)
		if speed_button != null:
			speed_button.text = "x%d" % turn_speed
		if turn_timer != null:
			turn_timer.wait_time = 3.0 / float(turn_speed)
	)
	gameplay_card.add_child(_label("Скорость автоматического хода", 11, "#aebfbd"))
	gameplay_card.add_child(speed)
	var language_card := _card("ЯЗЫК")
	var language := OptionButton.new()
	language.add_item("Русский", 0)
	language.add_item("English", 1)
	language.select(1 if str(GameState.user_settings.get("language", "ru")) == "en" else 0)
	language.item_selected.connect(func(index: int): GameState.set_user_setting("language", "en" if index == 1 else "ru"))
	language_card.add_child(language)
	language_card.add_child(_label("Настройка языка сохраняется в профиле приложения.", 10, "#aebfbd"))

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

func _offer_4x_peace(target_id: String) -> void:
	_show_peace_offer_dialog(target_id)

func _show_peace_offer_dialog(target_id: String) -> void:
	if peace_offer_panel != null and is_instance_valid(peace_offer_panel):
		peace_offer_panel.queue_free()
	peace_offer_target_id = target_id
	peace_offer_province_ids.clear()
	peace_offer_checks.clear()
	var campaign: Dictionary = Historical4X.state
	var player_id := str(campaign.get("player_id", ""))
	var target_name := target_id
	for relation_value in campaign.get("relations", []):
		if typeof(relation_value) == TYPE_DICTIONARY and str(relation_value.get("id", "")) == target_id:
			target_name = str(relation_value.get("name", target_id))
			break
	peace_offer_panel = PanelContainer.new()
	peace_offer_panel.name = "PeaceOfferPanel"
	peace_offer_panel.z_index = 30
	peace_offer_panel.clip_contents = true
	peace_offer_panel.set_anchors_preset(Control.PRESET_CENTER)
	peace_offer_panel.offset_left = -310.0
	peace_offer_panel.offset_right = 310.0
	peace_offer_panel.offset_top = -240.0
	peace_offer_panel.offset_bottom = 240.0
	peace_offer_panel.custom_minimum_size = Vector2(620.0, 480.0)
	peace_offer_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_apply_panel_style(peace_offer_panel, "#1c2a31", "#d0ae68")
	add_child(peace_offer_panel)
	var outer := VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", 8)
	peace_offer_panel.add_child(outer)
	var title := _label("МИРНЫЕ ПЕРЕГОВОРЫ", 20, "#e5c27b")
	outer.add_child(title)
	outer.add_child(_label("Условия для государства: %s" % target_name, 13, "#dce3df"))
	peace_offer_settlement = OptionButton.new()
	peace_offer_settlement.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	peace_offer_settlement.add_item("Аннексия занятых провинций (до 3)", 0)
	peace_offer_settlement.add_item("Вассализация", 1)
	peace_offer_settlement.add_item("Контрибуция", 2)
	outer.add_child(peace_offer_settlement)
	peace_offer_settlement.item_selected.connect(func(_index: int): _refresh_peace_offer_controls())
	outer.add_child(_label("Выбери провинции, которые твоя армия оккупировала:", 12, "#9fb0b4"))
	peace_offer_scroll = ScrollContainer.new()
	peace_offer_scroll.custom_minimum_size = Vector2(0, 170)
	peace_offer_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	peace_offer_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	peace_offer_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	peace_offer_scroll.clip_contents = true
	outer.add_child(peace_offer_scroll)
	var province_list := VBoxContainer.new()
	province_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	peace_offer_scroll.add_child(province_list)
	var occupied_count := 0
	for province_value in campaign.get("provinces", []):
		if typeof(province_value) != TYPE_DICTIONARY:
			continue
		var province: Dictionary = province_value
		if str(province.get("owner", "")) != target_id or str(province.get("occupied_by", "")) != player_id:
			continue
		var province_id := str(province.get("id", ""))
		var province_name := ScenarioNames.province_name(province_id, str(province.get("name", province_id)))
		var check := CheckBox.new()
		check.text = "%s  •  %s" % [province_name, province_id]
		check.custom_minimum_size = Vector2(0, 28)
		check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		check.tooltip_text = ScenarioNames.province_name_tooltip(province_id)
		province_list.add_child(check)
		peace_offer_province_ids.append(province_id)
		peace_offer_checks.append(check)
		check.toggled.connect(func(_pressed: bool): _refresh_peace_offer_controls())
		occupied_count += 1
	if occupied_count == 0:
		province_list.add_child(_label("Нет занятых провинций для аннексии.", 12, "#b8c8c6"))
		peace_offer_settlement.set_item_disabled(0, true)
		peace_offer_settlement.select(1)
	var reparations_row := HBoxContainer.new()
	reparations_row.add_child(_label("Контрибуция (до 25):", 12, "#b8c8c6"))
	peace_offer_reparations = SpinBox.new()
	peace_offer_reparations.min_value = 0.0
	peace_offer_reparations.max_value = 25.0
	peace_offer_reparations.step = 1.0
	peace_offer_reparations.value = 5.0
	peace_offer_reparations.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reparations_row.add_child(peace_offer_reparations)
	outer.add_child(reparations_row)
	peace_offer_status = _label("Предложение стоит 2 очка дипломатии.", 11, "#9fb0b4")
	outer.add_child(peace_offer_status)
	var buttons := HBoxContainer.new()
	buttons.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cancel := _button("ОТМЕНА")
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel.pressed.connect(func():
		peace_offer_panel.hide()
	)
	buttons.add_child(cancel)
	peace_offer_send = _button("ОТПРАВИТЬ ПРЕДЛОЖЕНИЕ")
	peace_offer_send.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	peace_offer_send.pressed.connect(_submit_peace_offer)
	buttons.add_child(peace_offer_send)
	outer.add_child(buttons)
	_position_peace_offer_panel()
	peace_offer_panel.show()
	_refresh_peace_offer_controls()

func _position_peace_offer_panel() -> void:
	if peace_offer_panel == null:
		return
	var panel_width := minf(620.0, maxf(320.0, size.x - 24.0))
	var panel_height := minf(480.0, maxf(320.0, size.y - 24.0))
	peace_offer_panel.offset_left = -panel_width * 0.5
	peace_offer_panel.offset_right = panel_width * 0.5
	peace_offer_panel.offset_top = -panel_height * 0.5
	peace_offer_panel.offset_bottom = panel_height * 0.5
	peace_offer_panel.custom_minimum_size = Vector2(panel_width, panel_height)

func _refresh_peace_offer_controls() -> void:
	if peace_offer_settlement == null or peace_offer_send == null:
		return
	var settlement_id := peace_offer_settlement.get_selected_id()
	var selected_count := 0
	for check in peace_offer_checks:
		if check.button_pressed:
			selected_count += 1
	peace_offer_scroll.visible = settlement_id == 0
	peace_offer_reparations.get_parent().visible = settlement_id == 2
	var enough_diplomacy_points := int(Historical4X.state.get("diplomacy_points", 0)) >= 2
	peace_offer_send.disabled = not enough_diplomacy_points or (settlement_id == 0 and (selected_count == 0 or selected_count > 3))
	if not enough_diplomacy_points:
		peace_offer_status.text = "Недостаточно очков дипломатии: требуется 2."
	elif settlement_id == 0 and selected_count > 3:
		peace_offer_status.text = "Можно запросить не более трёх провинций."
	elif settlement_id == 0 and selected_count == 0:
		peace_offer_status.text = "Выбери хотя бы одну оккупированную провинцию."
	elif settlement_id == 1:
		peace_offer_status.text = "Вассализация требует высокого военного превосходства или усталости противника."
	elif settlement_id == 2:
		peace_offer_status.text = "Контрибуция — выплата золотом при принятии условий."
	else:
		peace_offer_status.text = "Предложение стоит 2 очка дипломатии."

func _submit_peace_offer() -> void:
	if peace_offer_target_id.is_empty() or peace_offer_settlement == null:
		return
	var settlement_id := peace_offer_settlement.get_selected_id()
	var settlement := "annexation"
	match settlement_id:
		1: settlement = "vassal"
		2: settlement = "contribution"
	var selected_provinces: Array[String] = []
	if settlement_id == 0:
		for index in range(peace_offer_checks.size()):
			if peace_offer_checks[index].button_pressed:
				selected_provinces.append(peace_offer_province_ids[index])
			if selected_provinces.size() > 3:
				return
	var reparations := float(peace_offer_reparations.value) if settlement_id == 2 else 0.0
	if Historical4X.offer_peace(peace_offer_target_id, selected_provinces, reparations, settlement):
		peace_offer_status.text = "Предложение отправлено. ИИ ответит после оценки условий."
		peace_offer_send.disabled = true
		_refresh_current_page()
	else:
		peace_offer_status.text = "Не удалось отправить предложение: проверь очки дипломатии и состояние войны."

func _refresh_campaign_outcome_panel() -> void:
	var campaign: Dictionary = Historical4X.state if Historical4X.initialized else {}
	var outcome := str(campaign.get("outcome", ""))
	var next_turn_button := get_node_or_null("AdvanceTurnButton") as Button
	if next_turn_button != null:
		next_turn_button.disabled = not outcome.is_empty()
	if outcome.is_empty():
		outcome_panel_dismissed = false
		if campaign_outcome_panel != null:
			campaign_outcome_panel.hide()
		return
	if outcome_panel_dismissed:
		return
	_ensure_campaign_outcome_panel(campaign, outcome)

func _ensure_campaign_outcome_panel(campaign: Dictionary, outcome: String) -> void:
	if campaign_outcome_panel != null and is_instance_valid(campaign_outcome_panel):
		campaign_outcome_panel.show()
		return
	if map_context_panel != null:
		map_context_panel.hide()
	if page_panel != null:
		page_panel.hide()
	campaign_outcome_panel = PanelContainer.new()
	campaign_outcome_panel.name = "CampaignOutcomePanel"
	campaign_outcome_panel.z_index = 30
	campaign_outcome_panel.clip_contents = true
	campaign_outcome_panel.set_anchors_preset(Control.PRESET_CENTER)
	campaign_outcome_panel.offset_left = -280.0
	campaign_outcome_panel.offset_right = 280.0
	campaign_outcome_panel.offset_top = -220.0
	campaign_outcome_panel.offset_bottom = 220.0
	campaign_outcome_panel.custom_minimum_size = Vector2(560.0, 440.0)
	campaign_outcome_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_apply_panel_style(campaign_outcome_panel, "#1c2a31", "#d0ae68")
	add_child(campaign_outcome_panel)
	var outer := VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", 10)
	campaign_outcome_panel.add_child(outer)
	var is_victory := outcome == "victory"
	var title := _label("ПОБЕДА" if is_victory else "ПОРАЖЕНИЕ", 25, "#e5c27b" if is_victory else "#d58b7e")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(title)
	var description := _label(Historical4X.outcome_description(), 14, "#dce3df")
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(description)
	var divider := HSeparator.new()
	outer.add_child(divider)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.clip_contents = true
	outer.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 7)
	scroll.add_child(grid)
	var player_id := str(campaign.get("player_id", ""))
	var player_armies := 0
	for army_value in campaign.get("armies", []):
		if typeof(army_value) == TYPE_DICTIONARY and str(army_value.get("owner", "")) == player_id:
			player_armies += 1
	var buildings_total := 0
	for province_value in campaign.get("provinces", []):
		if typeof(province_value) != TYPE_DICTIONARY or str(province_value.get("owner", "")) != player_id:
			continue
		buildings_total += (province_value.get("buildings", []) as Array).size()
	var battle_history: Array = campaign.get("battle_history", [])
	var stats: Dictionary = campaign.get("statistics", {})
	var resources: Dictionary = campaign.get("resources", {})
	var research_count := (campaign.get("completed_technologies", []) as Array).size()
	var active_wars := 0
	for relation_value in campaign.get("relations", []):
		if typeof(relation_value) == TYPE_DICTIONARY and str(relation_value.get("status", "peace")) == "war":
			active_wars += 1
	var values := [
		["Ходов", str(campaign.get("turn", 0))],
		["Провинций", _format_number(int(campaign.get("owned_provinces", 0)))],
		["Население", _format_number(int(campaign.get("population", 0)))],
		["Армии", str(player_armies)],
		["Активные войны", str(active_wars)],
		["Победы в боях", str(stats.get("battles_won", 0))],
		["Поражения в боях", str(stats.get("battles_lost", 0))],
		["Потери", _format_number(int(stats.get("casualties_suffered", 0)))],
		["Зданий", str(buildings_total)],
		["Исследования", str(research_count)],
		["Казна", "%.1f" % float(resources.get("gold", 0.0))],
		["Престиж", str(campaign.get("prestige", 0))],
		["Записей о боях", str(battle_history.size())]
	]
	for value in values:
		var stat_label := _label(str(value[0]), 12, "#9fb0b4")
		var stat_value := _label(str(value[1]), 14, "#f0eee3")
		grid.add_child(stat_label)
		grid.add_child(stat_value)
	var close_button := _button("ЗАКРЫТЬ ИТОГИ")
	close_button.custom_minimum_size = Vector2(0, 40)
	close_button.pressed.connect(func():
		outcome_panel_dismissed = true
		campaign_outcome_panel.hide()
	)
	outer.add_child(close_button)

func _ensure_map_context_panel() -> void:
	if map_context_panel != null and is_instance_valid(map_context_panel):
		return
	map_context_panel = PanelContainer.new()
	map_context_panel.name = "MapContextPanel"
	map_context_panel.z_index = 14
	map_context_panel.clip_contents = true
	map_context_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	map_context_panel.custom_minimum_size = Vector2(280, 236)
	map_context_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_apply_panel_style(map_context_panel, "#202f34", "#c1a36b")
	add_child(map_context_panel)
	var context_scroll := ScrollContainer.new()
	context_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	context_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	context_scroll.clip_contents = true
	context_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	map_context_panel.add_child(context_scroll)
	map_context_body = VBoxContainer.new()
	map_context_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_context_body.clip_contents = true
	map_context_body.add_theme_constant_override("separation", 5)
	context_scroll.add_child(map_context_body)
	map_context_title = _label("ВЫБРАНО", 12, "#e8d5a5")
	map_context_body.add_child(map_context_title)
	var close := _button("✕")
	close.custom_minimum_size = Vector2(26, 24)
	close.pressed.connect(func(): map_context_panel.hide())
	var close_row := HBoxContainer.new()
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_row.add_child(spacer)
	close_row.add_child(close)
	close_row.set_meta("context_close_row", true)
	map_context_body.add_child(close_row)

func _position_map_context_panel() -> void:
	if map_context_panel == null or not is_instance_valid(map_context_panel):
		return
	var panel_width := clampf(size.x * 0.23, 260.0, 310.0)
	var panel_height := 236.0
	var left := 10.0
	var navigation := get_node_or_null("NavigationPanel") as Control
	if navigation != null and navigation.visible:
		left = navigation.get_global_rect().end.x + 10.0
	var right_limit := size.x - 10.0
	if page_panel != null and page_panel.visible:
		right_limit = page_panel.get_global_rect().position.x - 10.0
	if left + panel_width > right_limit:
		left = maxf(10.0, right_limit - panel_width)
	var top := clampf((size.y - panel_height) * 0.5, 118.0, maxf(118.0, size.y - panel_height - 68.0))
	map_context_panel.offset_left = left
	map_context_panel.offset_right = left + panel_width
	map_context_panel.offset_top = top
	map_context_panel.offset_bottom = top + panel_height
	map_context_panel.custom_minimum_size = Vector2(panel_width, panel_height)

func _position_map_context_panel_if_visible() -> void:
	if map_context_panel != null and map_context_panel.visible:
		_position_map_context_panel()

func _close_map_context_panel() -> void:
	if map_context_panel != null:
		map_context_panel.hide()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_update_page_panel_width()
		_position_map_context_panel_if_visible()
		_position_peace_offer_panel()

func _append_country_map_summary(country_name: String, relation: Dictionary, own_country: bool) -> void:
	var player_id := str(Historical4X.state.get("player_id", GameState.country_state.country_id)) if Historical4X.initialized else str(GameState.country_state.country_id)
	var country_id := str(relation.get("id", player_id if own_country else ""))
	var leader_fallback := str(relation.get("leader_name", relation.get("head_of_state_name", "неизвестно")))
	var leader := ScenarioNames.leader_name(country_id, leader_fallback)
	var population := float(relation.get("population", 0.0))
	if own_country:
		leader = GameState.president_name if not GameState.president_name.is_empty() else leader
		population = float(Historical4X.state.get("population", GameState.campaign_state.get("population", 0.0))) if Historical4X.initialized else float(GameState.campaign_state.get("population", 0.0))
	if population > 1000000.0:
		population /= 1000000.0
	var armies: Array = Historical4X.state.get("armies", []) if Historical4X.initialized else GameState.campaign_state.get("armies", [])
	var army_count := 0
	for army_value in armies:
		if typeof(army_value) == TYPE_DICTIONARY and str(army_value.get("owner", "")) == country_id:
			army_count += 1
	var relation_score := int(relation.get("relation", relation.get("trust", 50)))
	var relation_text := "ваше государство" if own_country else "%d/100" % relation_score
	var summary := _label("Флаг: %s\nЛидер: %s\nНаселение: %.1f млн\nАрмия: %d соединений\nОтношение: %s" % [
		_country_flag(country_id), leader, population, army_count, relation_text
	], 10, "#d5d9cd")
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	map_context_body.add_child(summary)

func _clear_map_context_actions() -> void:
	_ensure_map_context_panel()
	for child in map_context_body.get_children():
		if child != map_context_title and not bool(child.get_meta("context_close_row", false)) and child.get_parent() == map_context_body:
			map_context_body.remove_child(child)
			child.queue_free()

func _add_map_context_action(caption: String, page: String, tip: String) -> void:
	var action := _button(caption)
	action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action.custom_minimum_size.y = 32
	action.tooltip_text = tip
	action.pressed.connect(func():
		map_context_panel.hide()
		_show_page(page)
	)
	map_context_body.add_child(action)

func _on_map_empty_space_clicked() -> void:
	if page_panel != null:
		page_panel.hide()
	if map_context_panel != null:
		map_context_panel.hide()
	current_page = "Карта"
	selected_diplomacy_id = ""

func _on_campaign_country_selected(country_name: String) -> void:
	var handler_started := Time.get_ticks_usec()
	var own_country := str(GameState.country_profile.get("map_name", GameState.country_state.country_name))
	var own_selected := country_name == own_country
	var relations: Array = Historical4X.state.get("relations", []) if Historical4X.initialized else GameState.relations
	var selected_relation: Dictionary = {}
	selected_diplomacy_id = ""
	if not own_selected:
		for relation_value in relations:
			if typeof(relation_value) != TYPE_DICTIONARY:
				continue
			var relation: Dictionary = relation_value
			if str(relation.get("map_name", relation.get("name", ""))) == country_name:
				selected_relation = relation
				selected_diplomacy_id = str(relation.get("id", ""))
				break
	else:
		selected_relation = {"id": str(Historical4X.state.get("player_id", GameState.country_state.country_id)) if Historical4X.initialized else GameState.country_state.country_id}
	_ensure_map_context_panel()
	_clear_map_context_actions()
	var country_id := str(selected_relation.get("id", ""))
	var display_country_name := ScenarioNames.country_name(country_id, country_name)
	map_context_title.text = (_country_flag(country_id) + "  " if not country_id.is_empty() else "") + display_country_name.to_upper()
	map_context_title.tooltip_text = ScenarioNames.country_name_tooltip(country_id)
	_append_country_map_summary(country_name, selected_relation, own_selected)
	if own_selected:
		_add_map_context_action("Обзор страны", "Обзор", "Показатели и состояние вашего государства")
		_add_map_context_action("Экономика и торговля", "Экономика", "Бюджет, торговля и хозяйственные решения")
		_add_map_context_action("Армия и укрепления", "Армия", "Военные соединения и управление армией")
	else:
		_add_map_context_action("Дипломатия", "Дипломатия", "Отношения, соглашения и дипломатические действия")
		_add_map_context_action("Торговля", "Дипломатия", "Открыть торговые соглашения и пошлины")
		_add_map_context_action("Война и мир", "Дипломатия", "Военные отношения, конфликты и мирные предложения")
	_position_map_context_panel()
	map_context_panel.show()
	_animate_panel_in(map_context_panel)
	if map_view != null:
		map_view.set("last_signal_handler_ms", float(Time.get_ticks_usec() - handler_started) / 1000.0)

func _on_region_selected(region_id: String, region_name: String) -> void:
	if not GameState.region_states.has(region_id):
		return
	selected_region_id = region_id
	_ensure_map_context_panel()
	_clear_map_context_actions()
	map_context_title.text = region_name.to_upper()
	_add_map_context_action("Построить", "Регионы", "Открыть строительство в выбранной провинции")
	_add_map_context_action("Нанять", "Армия", "Открыть формирование военных соединений")
	_add_map_context_action("Улучшить форт", "Регионы", "Открыть региональные улучшения и оборонительные сооружения")
	_position_map_context_panel()
	map_context_panel.show()
	_animate_panel_in(map_context_panel)

func _on_historical_province_selected(province_id: String, province_name: String) -> void:
	selected_historical_province_id = province_id
	var province_index: Dictionary = map_view.get("campaign_province_by_id") if map_view != null else {}
	var province: Dictionary = province_index.get(province_id, WorldMapData.get_province_by_id(province_id))
	var player_id := str(Historical4X.state.get("player_id", "")) if Historical4X.initialized else str(GameState.country_state.country_id)
	var owner_id := str(province.get("owner", ""))
	var owner_fallback := str(province.get("owner_name", owner_id if not owner_id.is_empty() else "неизвестно"))
	var display_owner_name := ScenarioNames.country_name(owner_id, owner_fallback)
	var is_owned := owner_id == player_id
	var relations: Array = Historical4X.state.get("relations", []) if Historical4X.initialized else GameState.relations
	var owner_relation: Dictionary = {}
	for relation_value in relations:
		if typeof(relation_value) == TYPE_DICTIONARY and (str(relation_value.get("id", "")) == owner_id or str(relation_value.get("province_owner_id", "")) == owner_id):
			owner_relation = relation_value
			break
	_ensure_map_context_panel()
	_clear_map_context_actions()
	if not is_owned and not owner_relation.is_empty():
		selected_diplomacy_id = str(owner_relation.get("id", owner_id))
		var relation_name_fallback := str(owner_relation.get("name", owner_fallback))
		display_owner_name = ScenarioNames.country_name(owner_id, relation_name_fallback)
		map_context_title.text = _country_flag(owner_id) + "  " + display_owner_name.to_upper()
		map_context_title.tooltip_text = ScenarioNames.country_name_tooltip(owner_id)
		_append_country_map_summary(display_owner_name, owner_relation, false)
	else:
		map_context_title.text = ScenarioNames.province_name(province_id, province_name).to_upper()
		map_context_title.tooltip_text = ScenarioNames.province_name_tooltip(province_id)
	var province_population := float(province.get("population_millions", province.get("population", 0.0)))
	if province_population > 1000000.0:
		province_population /= 1000000.0
	var details := _label("Провинция: %s\nВладелец: %s\nНаселение: %.2f млн\nДоход: %.2f\nФорт: %d" % [
		ScenarioNames.province_name(province_id, province_name),
		display_owner_name,
		province_population,
		float(province.get("income", province.get("gold", 0.0))),
		int(province.get("fort_level", 0))
	], 10, "#d5d9cd")
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.tooltip_text = ScenarioNames.province_name_tooltip(province_id)
	map_context_body.add_child(details)
	if is_owned:
		_add_map_context_action("Построить", "Историческая 4X", "Строительство в выбранной провинции")
		_add_map_context_action("Нанять", "Армия", "Формирование армии в выбранной провинции")
		_add_map_context_action("Улучшить форт", "Историческая 4X", "Оборонительные улучшения провинции")
	elif not owner_relation.is_empty():
		_add_map_context_action("Дипломатия", "Дипломатия", "Открыть отношения с владельцем провинции")
	_position_map_context_panel()
	map_context_panel.show()
	_animate_panel_in(map_context_panel)

func _refresh_current_page() -> void:
	var handler_started := Time.get_ticks_usec()
	# Rebuilding the active page recreates controls and theme resources.
	# Keep the page tree stable; update only explicitly marked live values.
	_refresh_header()
	_refresh_log()
	_refresh_page_values()
	_refresh_campaign_outcome_panel()
	if map_view != null:
		map_view.set("last_signal_handler_ms", float(Time.get_ticks_usec() - handler_started) / 1000.0)

func _refresh_page_values() -> void:
	if page_body == null or not page_panel.visible:
		return
	for node in page_body.find_children("*", "Label", true, false):
		if not node.has_meta("world_dominion_value_key"):
			continue
		match str(node.get_meta("world_dominion_value_key")):
			"turn":
				node.text = "ХОД %d" % GameState.current_turn
			"date":
				node.text = "%02d.%04d" % [GameState.current_month, GameState.current_year]
			"overview_head":
				node.text = "%s: %s" % [GameState.head_of_state_title, GameState.president_name]
			"overview_government_head":
				node.text = "%s: %s" % [GameState.head_of_government_title, GameState.head_of_government_name]
			"overview_government":
				node.text = "Правительство: " + GameState.government_name
			"overview_course":
				node.text = "Политический курс: " + GameState.political_course
			"overview_population":
				node.text = "Население: " + _format_number(GameState.country_state.population) + " человек"
			"overview_stability":
				node.text = "Стабильность: %d/100     Доверие: %d/100     Счастье: %d/100" % [GameState.country_state.stability, GameState.government_trust, GameState.happiness]
			"overview_development":
				node.text = "Развитие: %d     Промышленность: %d     Сельское хозяйство: %d     Инфраструктура: %d" % [GameState.country_state.development, GameState.country_state.industry, GameState.country_state.agriculture, GameState.country_state.infrastructure]
			"overview_treasury":
				node.text = "Казна: %s млн игровых единиц" % _format_number(roundi(GameState.country_state.treasury))
			"overview_income":
				node.text = "Доходы за месяц: %.1f млн     Расходы: %.1f млн" % [GameState.monthly_income, GameState.monthly_expenses]
			"overview_tax":
				node.text = "Налоговая ставка: %d%%" % GameState.tax_rate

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
	var gold := float(resources.get("gold", GameState.country_state.treasury if GameState.country_state != null else 0.0))
	var income := float(economy.get("income", economy.get("monthly_income", economy.get("balance", 0.0))))
	var diplomacy := int(campaign.get("diplomacy_points", GameState.country_profile.get("diplomacy_points", 0)))
	var stability := int(campaign.get("stability", GameState.country_profile.get("gameplay", {}).get("stability", 50)))
	var prestige := int(campaign.get("prestige", 0))
	if Historical4X.initialized:
		var historic: Dictionary = Historical4X.state
		var historic_resources: Dictionary = historic.get("resources", {})
		gold = float(historic_resources.get("gold", gold))
		income = float(historic.get("last_economy", {}).get("income", income))
		diplomacy = int(historic.get("diplomacy_points", diplomacy))
		stability = int(historic.get("stability", stability))
		prestige = int(historic.get("prestige", prestige))
	top_stats.text = "¤ %.1f" % gold
	top_stats.tooltip_text = "Казна: %.1f млн игровых единиц" % gold
	income_stats.text = "+%.1f/мес." % income
	income_stats.tooltip_text = "Доход за месяц: %.1f млн" % income
	diplomacy_stats.text = "✧ %d" % diplomacy
	diplomacy_stats.tooltip_text = "Очки дипломатии: %d" % diplomacy
	stability_stats.text = "◆ %d" % stability
	stability_stats.tooltip_text = "Стабильность: %d/100" % stability
	prestige_stats.text = "★ %d" % prestige
	prestige_stats.tooltip_text = "Престиж: %d" % prestige

func _refresh_log() -> void:
	if log_body == null:
		return
	for child in log_body.get_children():
		log_body.remove_child(child)
		child.queue_free()
	var message := "Мирная обстановка • ожидаются события" if GameState.event_log.is_empty() else "ПОСЛЕДНЕЕ СОБЫТИЕ  •  " + str(GameState.event_log[0])
	var notification_label := _label(message, 10, "#d0d9d2")
	notification_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	notification_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	notification_label.custom_minimum_size = Vector2(320, 22)
	log_body.add_child(notification_label)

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
	var label := UI.label(text_value, font_size, Color(color_value))
	if text_value.find("0") >= 0 or text_value.find("1") >= 0 or text_value.find("2") >= 0 or text_value.find("3") >= 0 or text_value.find("4") >= 0 or text_value.find("5") >= 0 or text_value.find("6") >= 0 or text_value.find("7") >= 0 or text_value.find("8") >= 0 or text_value.find("9") >= 0:
		label.tooltip_text = text_value
	return label

func _button(text_value: String) -> Button:
	var button := Button.new()
	button.text = text_value
	button.custom_minimum_size.y = 31
	UI.apply_button(button, "default", 11)
	button.pressed.connect(func(): AudioFeedback.play("click"))
	return button

func _apply_panel_style(panel: PanelContainer, background: String, border_color: String) -> void:
	panel.add_theme_stylebox_override("panel", UI.panel_style(Color(background), Color(border_color), 3, 10))

func _format_number(value: int) -> String:
	var raw := str(value)
	var result := ""
	for index in range(raw.length()):
		if index > 0 and (raw.length() - index) % 3 == 0:
			result += " "
		result += raw.substr(index, 1)
	return result
