extends "res://Scripts/game_screen_ui_2.gd"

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
		var province_id := str(province.get("id", ""))
		province_select.add_item(ScenarioNames.province_name(province_id, str(province.get("name", province_id))))
		province_select.set_item_metadata(province_select.item_count - 1, province_id)
		province_select.set_item_tooltip(province_select.item_count - 1, ScenarioNames.province_name_tooltip(province_id))
		var display_province_name := ScenarioNames.province_name(str(province.get("id", "")), str(province.get("name", "")))
		if display_province_name == selected_city or (selected_city == str(GameState.country_profile.get("capital", "")) and bool(province.get("capital", false))):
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
	selected_city = ScenarioNames.province_name(str(selected_province.get("id", "")), str(selected_province.get("name", selected_city)))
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
	var province_card := _card(ScenarioNames.province_name(selected_region_id, str(region.get("name", "Провинция"))).to_upper())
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
					location_name = ScenarioNames.province_name(location_id, str(province_value.get("name", location_id)))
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
						destination_name = ScenarioNames.province_name(destination_id, str(province_value.get("name", destination_id)))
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

