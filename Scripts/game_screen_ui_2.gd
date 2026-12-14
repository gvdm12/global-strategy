extends "res://Scripts/game_screen_ui_1.gd"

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

func _recruit_4x_unit_at(unit_id: String, province_id: String) -> void:
	Historical4X.recruit(unit_id, province_id)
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
	turns.add_child(_label("«Следующий ход» продвигает календарь на один месяц. Авто-режим делает это автоматически. Скорость x1/x2/x5 меняет частоту автоматических ходов. События и изменения показателей появляются в ленте под картой.", 11, "#d4d0c3"))
	var economy := _card("2. БЮДЖЕТ И ЭКОНОМИКА")
	economy.add_child(_label("Казна — запас денег государства. Доходы поступают от налогов, промышленности, торговли и построек. Расходы идут на управление, инфраструктуру, население и армию. Если расходы постоянно выше доходов, казна будет сокращаться и формировать государственный долг. Займы дают временную ликвидность, но ежемесячные проценты увеличивают расходы.", 11, "#d4d0c3"))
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
	var head_label := _label("%s: %s" % [GameState.head_of_state_title, GameState.president_name], 15, "#e4e9e1")
	head_label.set_meta("world_dominion_value_key", "overview_head")
	stats.add_child(head_label)
	if not GameState.head_of_government_name.is_empty():
		var government_head_label := _label("%s: %s" % [GameState.head_of_government_title, GameState.head_of_government_name], 13, "#b8c8c6")
		government_head_label.set_meta("world_dominion_value_key", "overview_government_head")
		stats.add_child(government_head_label)
	var government_label := _label("Правительство: " + GameState.government_name, 13, "#b8c8c6")
	government_label.set_meta("world_dominion_value_key", "overview_government")
	stats.add_child(government_label)
	var course_label := _label("Политический курс: " + GameState.political_course, 13, "#b8c8c6")
	course_label.set_meta("world_dominion_value_key", "overview_course")
	stats.add_child(course_label)
	var population_label := _label("Население: " + _format_number(state.population) + " человек", 14, "#e4e9e1")
	population_label.set_meta("world_dominion_value_key", "overview_population")
	stats.add_child(population_label)
	var stability_label := _label("Стабильность: %d/100     Доверие: %d/100     Счастье: %d/100" % [state.stability, GameState.government_trust, GameState.happiness], 14, "#e4e9e1")
	stability_label.set_meta("world_dominion_value_key", "overview_stability")
	stats.add_child(stability_label)
	var development_label := _label("Развитие: %d     Промышленность: %d     Сельское хозяйство: %d     Инфраструктура: %d" % [state.development, state.industry, state.agriculture, state.infrastructure], 13, "#b8c8c6")
	development_label.set_meta("world_dominion_value_key", "overview_development")
	stats.add_child(development_label)

	var economy := _card("ЭКОНОМИКА • ИГРОВЫЕ ПОКАЗАТЕЛИ")
	var treasury_label := _label("Казна: %s млн игровых единиц" % _format_number(roundi(state.treasury)), 16, "#d9e7d8")
	treasury_label.set_meta("world_dominion_value_key", "overview_treasury")
	economy.add_child(treasury_label)
	var income_label := _label("Доходы за месяц: %.1f млн     Расходы: %.1f млн" % [GameState.monthly_income, GameState.monthly_expenses], 13, "#b8c8c6")
	income_label.set_meta("world_dominion_value_key", "overview_income")
	economy.add_child(income_label)
	var tax_label := _label("Налоговая ставка: %d%%" % GameState.tax_rate, 13, "#b8c8c6")
	tax_label.set_meta("world_dominion_value_key", "overview_tax")
	economy.add_child(tax_label)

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
		var province_name := ScenarioNames.province_name(str(province.get("id", "")), str(province.get("name", "Провинция")))
		var buildings_list: Array = province.get("buildings", [])
		var city_card := _card(province_name.to_upper() + ("  •  СТОЛИЦА" if bool(province.get("capital", false)) else ""))
		city_card.tooltip_text = ScenarioNames.province_name_tooltip(str(province.get("id", "")))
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
