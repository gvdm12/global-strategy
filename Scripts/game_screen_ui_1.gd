extends "res://Scripts/game_screen_base.gd"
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
	overview.add_child(_label("Долг: %.1f • Инфляция: %.1f%% • Очки дипломатии: %d • Недовольство: %.0f/100" % [float(campaign.get("debt", 0.0)), float(campaign.get("inflation", 0.0)), int(campaign.get("diplomacy_points", 0)), float(campaign.get("national_unrest", 0.0))], 10, "#d9c58f"))
	var war_exhaustion: Dictionary = campaign.get("war_exhaustion", {})
	overview.add_child(_label("Военная усталость: %.1f/100" % float(war_exhaustion.get(str(campaign.get("player_id", "")), 0.0)), 10, "#e5a078"))
	var national_goal: Dictionary = campaign.get("country_goal", {})
	if not national_goal.is_empty():
		var goal_card := _card("НАЦИОНАЛЬНАЯ ЦЕЛЬ")
		goal_card.add_child(_label(str(national_goal.get("description", "Выполнить стратегические задачи государства.")), 11, "#e8d5a5"))
		if int(national_goal.get("min_additional_provinces", 0)) > 0:
			var required_owned := int(campaign.get("victory_initial_owned_provinces", 0)) + int(national_goal.get("min_additional_provinces", 0))
			goal_card.add_child(_label("Территория: %d / %d провинций" % [int(campaign.get("owned_provinces", 0)), required_owned], 10, "#c7d0c8"))
		if int(national_goal.get("survival_turns", 0)) > 0:
			goal_card.add_child(_label("Выживание: %d / %d ходов" % [int(campaign.get("statistics", {}).get("turns_survived", 0)), int(national_goal.get("survival_turns", 0))], 10, "#c7d0c8"))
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
	economy_controls.add_child(_label("Налоги: %d%% • инфляция: %.1f%%" % [roundi(float(campaign.get("tax_rate", 15.0))), float(campaign.get("inflation", 0.0))], 10, "#d9c58f"))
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
		{"id":"army","name":"Содержание армии"},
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
	economy_controls.add_child(_label("Государственный долг: %.1f • ежемесячные проценты: %.2f" % [float(campaign.get("debt", 0.0)), float(last_economy.get("debt_interest", 0.0))], 10, "#e5a078"))
	economy_controls.add_child(_label("Банкротство: %s • долг %.1f • проценты %.2f/мес." % ["риск" if bool(campaign.get("bankrupt", false)) else "нет", float(campaign.get("debt", 0.0)), float(last_economy.get("debt_interest", 0.0))], 10, "#e5a078"))
	var loan_row := HBoxContainer.new()
	var loan_button := _button("ВЗЯТЬ ЗАЁМ +50")
	loan_button.pressed.connect(func(): Historical4X.take_loan(50.0))
	loan_row.add_child(loan_button)
	var repay_button := _button("ПОГАСИТЬ 50")
	repay_button.disabled = float(campaign.get("debt", 0.0)) <= 0.0 or float(resources.get("gold", 0.0)) <= 0.0
	repay_button.pressed.connect(func(): Historical4X.repay_debt(50.0))
	loan_row.add_child(repay_button)
	economy_controls.add_child(loan_row)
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
		var law_button := _button((" %s  •  %s  •  %.0f золота" % [str(law.get("name", "")), "ВКЛ" if law_active else "ВЫКЛ", law_cost]))
		law_button.tooltip_text = str(law.get("effect", ""))
		law_button.disabled = not law_active and float(resources.get("gold", 0.0)) < law_cost
		law_button.pressed.connect(_toggle_4x_law.bind(law_id))
		politics.add_child(law_button)
		law_count += 1
	var diplomacy := _card("ДИПЛОМАТИЯ • ОЧКИ: %d" % int(campaign.get("diplomacy_points", 0)))
	for relation in campaign.get("relations", []):
		if typeof(relation) != TYPE_DICTIONARY:
			continue
		var relation_name := str(relation.get("name", ""))
		diplomacy.add_child(_label("%s  •  %s  •  доверие %d/100" % [relation_name, str(relation.get("status", "peace")), int(relation.get("trust", 50))], 10, "#c7d0c8"))
		diplomacy.add_child(_label("ИИ: %s • казна %.1f • долг %.1f • инфляция %.1f%% • людские резервы %.1f • промышленность %.0f • армий %d" % [str(relation.get("ai_strategy", "balanced")), float(relation.get("ai_treasury", 0.0)), float(relation.get("ai_debt", 0.0)), float(relation.get("ai_inflation", 0.0)), float(relation.get("ai_manpower", 0.0)), float(relation.get("ai_industry", relation.get("power", 40.0))), int(relation.get("ai_armies", 0))], 9, "#aebfbd"))
		if bool(relation.get("ai_bankrupt", false)):
			diplomacy.add_child(_label("Экономика ИИ: банкротство — ограничены возможности найма и строительства.", 9, "#e5a078"))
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
		var treaty_summary := ""
		if bool(relation.get("trade", false)):
			treaty_summary += "торговля"
		if bool(relation.get("non_aggression", false)):
			treaty_summary += (" • " if not treaty_summary.is_empty() else "") + "пакт о ненападении"
		if bool(relation.get("alliance", false)) or str(relation.get("status", "peace")) == "alliance":
			treaty_summary += (" • " if not treaty_summary.is_empty() else "") + "альянс"
		if bool(relation.get("guaranteed", false)):
			treaty_summary += (" • " if not treaty_summary.is_empty() else "") + "вы гарантируете независимость"
		elif not str(relation.get("guaranteed_by", "")).is_empty():
			treaty_summary += (" • " if not treaty_summary.is_empty() else "") + "ИИ гарантирует вашу независимость"
		if bool(relation.get("military_access", false)):
			treaty_summary += (" • " if not treaty_summary.is_empty() else "") + "свободный проход"
		if str(relation.get("status", "peace")) == "vassal":
			treaty_summary += (" • " if not treaty_summary.is_empty() else "") + "вассалитет"
		if treaty_summary.is_empty():
			treaty_summary = "нет активных соглашений"
		diplomacy.add_child(_label("Соглашения: " + treaty_summary, 9, "#d9c58f"))
		diplomacy.add_child(_label("Напряжённость: %d/100  •  Давление у границ: %d  •  Риск войны: %s" % [int(relation.get("tension", 0)), int(relation.get("border_pressure", 0)), "ВЫСОКИЙ" if bool(relation.get("war_risk", false)) else "низкий"], 9, "#e4c98c"))
		if str(relation.get("status", "peace")) == "war":
			var exhaustion: Dictionary = campaign.get("war_exhaustion", {})
			diplomacy.add_child(_label("Военный счёт: %+.0f • усталость вашей страны %.1f/100 • противника %.1f/100" % [float(relation.get("war_score", 0.0)), float(exhaustion.get(str(campaign.get("player_id", "")), 0.0)), float(exhaustion.get(target_id, 0.0))], 9, "#e5a078"))
			var war_goal: Dictionary = relation.get("war_goal", {})
			if not war_goal.is_empty():
				diplomacy.add_child(_label("Цель войны: %s • провинция: %s" % [str(war_goal.get("type", "не указана")), str(war_goal.get("province_id", "—"))], 9, "#d9c58f"))
		diplomacy.add_child(_label("Соперничество: %s  •  Территориальные претензии: %d" % ["да" if bool(relation.get("rivalry", false)) else "нет", relation.get("claims", []).size()], 9, "#aebfbd"))
		var improve_button := _button("Улучшить отношения • 2 очка + 5 золота: " + relation_name)
		improve_button.disabled = int(campaign.get("diplomacy_points", 0)) < 2 or str(relation.get("status", "peace")) == "war" or float(resources.get("gold", 0.0)) < 5.0
		improve_button.pressed.connect(_diplomacy_4x_action.bind(target_id, "improve_relations"))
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
				claim_select.add_item(ScenarioNames.province_name(str(province_value.get("id", "")), str(province_value.get("name", province_value.get("id", "Провинция")))))
				claim_select.set_item_metadata(claim_count, str(province_value.get("id", "")))
				claim_count += 1
		claim_select.disabled = claim_count == 0
		if claim_count > 0:
			claim_select.select(0)
		diplomacy.add_child(claim_select)
		var cb_reason_select := OptionButton.new()
		cb_reason_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for cb_option in [{"id":"territorial_claim","name":"Повод: территориальная претензия"},{"id":"border_incident","name":"Повод: пограничный инцидент"},{"id":"protect_ally","name":"Повод: защита союзника"},{"id":"humiliation","name":"Повод: унижение"}]:
			cb_reason_select.add_item(str(cb_option["name"]))
			cb_reason_select.set_item_metadata(cb_reason_select.item_count - 1, str(cb_option["id"]))
		if cb_reason_select.item_count > 0:
			cb_reason_select.select(0)
		diplomacy.add_child(cb_reason_select)
		var claim_button := _button("Заявить претензию • 1 очко: " + relation_name)
		claim_button.disabled = claim_count == 0 or int(campaign.get("diplomacy_points", 0)) < 1 or str(relation.get("status", "peace")) == "war"
		claim_button.pressed.connect(func():
			if claim_select.item_count > 0 and claim_select.selected >= 0:
				_claim_4x_territory(target_id, str(claim_select.get_item_metadata(claim_select.selected)))
		)
		diplomacy.add_child(claim_button)
		var casus_belli: Dictionary = relation.get("casus_belli", {})
		var has_allied_partner := false
		for ally_value in campaign.get("relations", []):
			if typeof(ally_value) == TYPE_DICTIONARY and str(ally_value.get("id", "")) != target_id and (str(ally_value.get("status", "peace")) == "alliance" or bool(ally_value.get("alliance", false))):
				has_allied_partner = true
				break
		var justify_button := _button("ОБОСНОВАТЬ ВОЙНУ • 8 ОЧКОВ: " + relation_name)
		var cb_locked := int(campaign.get("diplomacy_points", 0)) < 8 or str(relation.get("status", "peace")) in ["war", "alliance", "vassal"] or not casus_belli.is_empty()
		var cb_initial_reason := str(cb_reason_select.get_item_metadata(cb_reason_select.selected))
		justify_button.disabled = cb_locked or (cb_initial_reason == "territorial_claim" and claim_count == 0) or (cb_initial_reason == "border_incident" and int(relation.get("tension", 0)) < 45 and int(relation.get("border_pressure", 0)) < 25) or (cb_initial_reason == "protect_ally" and (not has_allied_partner or int(relation.get("tension", 0)) < 30)) or (cb_initial_reason == "humiliation" and int(relation.get("trust", 50)) > 35)
		cb_reason_select.item_selected.connect(func(index: int):
			var reason := str(cb_reason_select.get_item_metadata(index))
			justify_button.disabled = cb_locked or (reason == "territorial_claim" and claim_count == 0) or (reason == "border_incident" and int(relation.get("tension", 0)) < 45 and int(relation.get("border_pressure", 0)) < 25) or (reason == "protect_ally" and (not has_allied_partner or int(relation.get("tension", 0)) < 30)) or (reason == "humiliation" and int(relation.get("trust", 50)) > 35)
		)
		justify_button.pressed.connect(func():
			if cb_reason_select.selected < 0:
				return
			var reason := str(cb_reason_select.get_item_metadata(cb_reason_select.selected))
			var province_id := str(claim_select.get_item_metadata(claim_select.selected)) if reason == "territorial_claim" and claim_select.selected >= 0 else ""
			if reason != "territorial_claim" or not province_id.is_empty():
				Historical4X.justify_war(target_id, reason, province_id)
				_refresh_4x_page()
		)
		diplomacy.add_child(justify_button)
		var trade_button := _button("Торговля • 3 очка: " + relation_name)
		trade_button.disabled = int(campaign.get("diplomacy_points", 0)) < 3 or str(relation.get("status", "peace")) == "war" or bool(relation.get("trade", false))
		trade_button.pressed.connect(_diplomacy_4x_action.bind(target_id, "trade"))
		diplomacy.add_child(trade_button)
		var pact_button := _button("Пакт о ненападении • 2 очка: " + relation_name)
		pact_button.disabled = int(campaign.get("diplomacy_points", 0)) < 2 or bool(relation.get("non_aggression", false)) or str(relation.get("status", "peace")) == "war"
		pact_button.pressed.connect(_diplomacy_4x_action.bind(target_id, "non_aggression"))
		diplomacy.add_child(pact_button)
		var alliance_button := _button("Предложить союз • 5 очков: " + relation_name)
		alliance_button.disabled = int(campaign.get("diplomacy_points", 0)) < 5 or int(relation.get("trust", 50)) < 65 or str(relation.get("status", "peace")) != "peace" or not bool(relation.get("non_aggression", false))
		alliance_button.pressed.connect(_diplomacy_4x_action.bind(target_id, "alliance"))
		diplomacy.add_child(alliance_button)
		var guarantee_button := _button("Гарантировать независимость • 3 очка: " + relation_name)
		guarantee_button.disabled = int(campaign.get("diplomacy_points", 0)) < 3 or bool(relation.get("guaranteed", false)) or int(relation.get("trust", 50)) < 50 or str(relation.get("status", "peace")) == "war"
		guarantee_button.pressed.connect(_diplomacy_4x_action.bind(target_id, "guarantee"))
		diplomacy.add_child(guarantee_button)
		var access_button := _button("Свободный проход • 2 очка: " + relation_name)
		access_button.disabled = int(campaign.get("diplomacy_points", 0)) < 2 or bool(relation.get("military_access", false)) or int(relation.get("trust", 50)) < 55 or str(relation.get("status", "peace")) == "war"
		access_button.pressed.connect(_diplomacy_4x_action.bind(target_id, "access"))
		diplomacy.add_child(access_button)
		var tribute_button := _button("ПОТРЕБОВАТЬ ДАНЬ • 4 ОЧКА: " + relation_name)
		tribute_button.disabled = int(campaign.get("diplomacy_points", 0)) < 4 or str(relation.get("status", "peace")) == "war" or float(relation.get("ai_treasury", 0.0)) < 8.0
		tribute_button.pressed.connect(_diplomacy_4x_action.bind(target_id, "tribute"))
		diplomacy.add_child(tribute_button)
		var vassal_button := _button("ПРЕДЛОЖИТЬ ВАССАЛИТЕТ • 10 ОЧКОВ: " + relation_name)
		vassal_button.disabled = int(campaign.get("diplomacy_points", 0)) < 10 or int(relation.get("trust", 50)) < 78 or str(relation.get("status", "peace")) in ["war", "alliance", "vassal"]
		vassal_button.pressed.connect(_diplomacy_4x_action.bind(target_id, "vassal"))
		diplomacy.add_child(vassal_button)
		var aid_button := _button("Подарок • 2 очка + 8 золота: " + relation_name)
		aid_button.disabled = int(campaign.get("diplomacy_points", 0)) < 2 or float(resources.get("gold", 0.0)) < 8.0 or str(relation.get("status", "peace")) == "war"
		aid_button.pressed.connect(_diplomacy_4x_action.bind(target_id, "gift"))
		diplomacy.add_child(aid_button)
		if str(relation.get("status", "peace")) == "vassal" and str(relation.get("vassal_of", "")) == str(campaign.get("player_id", "")):
			var release_button := _button("Освободить вассала • 2 очка: " + relation_name)
			release_button.disabled = int(campaign.get("diplomacy_points", 0)) < 2
			release_button.pressed.connect(_diplomacy_4x_action.bind(target_id, "release_vassal"))
			diplomacy.add_child(release_button)
		var war_button := _button("ОБЪЯВИТЬ ВОЙНУ • 3 ОЧКА: " + relation_name)
		war_button.disabled = int(campaign.get("diplomacy_points", 0)) < 3 or casus_belli.is_empty() or str(relation.get("status", "peace")) in ["war", "alliance", "vassal"]
		war_button.pressed.connect(func():
			Historical4X.declare_war(target_id)
			_refresh_4x_page()
		)
		diplomacy.add_child(war_button)
		if str(relation.get("status", "peace")) == "war":
			var peace_select := ItemList.new()
			peace_select.select_mode = ItemList.SELECT_MULTI
			peace_select.custom_minimum_size.y = 90
			var occupied_ids: Array[String] = []
			for occupied_value in campaign.get("provinces", []):
				if typeof(occupied_value) != TYPE_DICTIONARY:
					continue
				var occupied: Dictionary = occupied_value
				if str(occupied.get("owner", "")) == target_id and str(occupied.get("occupied_by", "")) == str(campaign.get("player_id", "")):
					peace_select.add_item(str(occupied.get("name", occupied.get("id", "Провинция"))))
					occupied_ids.append(str(occupied.get("id", "")))
			diplomacy.add_child(peace_select)
			var settlement_select := OptionButton.new()
			settlement_select.add_item("Аннексия выбранных провинций")
			settlement_select.set_item_metadata(0, "annexation")
			settlement_select.add_item("Сделать вассалом")
			settlement_select.set_item_metadata(1, "vassal")
			settlement_select.add_item("Контрибуция без территорий")
			settlement_select.set_item_metadata(2, "contribution")
			settlement_select.select(0)
			diplomacy.add_child(settlement_select)
			var reparations_input := SpinBox.new()
			reparations_input.min_value = 0
			reparations_input.max_value = 25
			reparations_input.step = 1
			reparations_input.value = 0
			reparations_input.prefix = "Контрибуция: "
			reparations_input.suffix = " золота"
			diplomacy.add_child(reparations_input)
			var peace_button := _button("НАПРАВИТЬ УСЛОВИЯ МИРА • 2 ОЧКА: " + relation_name)
			peace_button.disabled = int(campaign.get("diplomacy_points", 0)) < 2 or occupied_ids.is_empty()
			settlement_select.item_selected.connect(func(index: int):
				peace_button.disabled = int(campaign.get("diplomacy_points", 0)) < 2 or (str(settlement_select.get_item_metadata(index)) == "annexation" and occupied_ids.is_empty())
			)
			peace_button.pressed.connect(func():
				var selected_indices := peace_select.get_selected_items()
				var selected_ids: Array = []
				for selected_index in selected_indices:
					if selected_index >= 0 and selected_index < occupied_ids.size():
						selected_ids.append(occupied_ids[selected_index])
				var settlement := str(settlement_select.get_item_metadata(settlement_select.selected))
				if settlement != "annexation" or not selected_ids.is_empty():
					Historical4X.offer_peace(target_id, selected_ids, reparations_input.value, settlement)
					_refresh_4x_page()
			)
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
		society.add_child(_label("%s • счастье %.0f • недовольство %.0f • %s" % [ScenarioNames.province_name(str(social_province.get("id", "")), str(social_province.get("name", social_province.get("id", "Провинция")))), float(social_province.get("happiness", average_happiness)), float(social_province.get("unrest", 0.0)), civil_label], 9, "#c7d0c8"))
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
	army.add_child(_label("Людские резервы: %.1f / %.1f • восстановление каждый месяц" % [float(campaign.get("manpower", 0.0)), float(campaign.get("manpower_capacity", 0.0))], 10, "#d9c58f"))
	army.add_child(_label("Найм требует золото, материалы и людские резервы. Выбери свою провинцию на карте; если она не выбрана, используется столица.", 9, "#aebfbd"))
	var unit_count := 0
	for unit in Historical4X.data.get("units", []):
		if str(unit.get("era", "")) != str(campaign.get("era", "industrial")):
			continue
		var unit_cost := float(unit.get("cost", 20.0))
		var unit_materials := float(unit.get("materials", 5.0))
		var unit_manpower := float(unit.get("manpower", unit.get("manpower_cost", 2.0)))
		var unit_button := _button("Нанять: %s • %.0f золота • %.0f материалов • %.1f людей" % [str(unit.get("name", "")), unit_cost, unit_materials, unit_manpower])
		unit_button.disabled = float(resources.get("gold", 0.0)) < unit_cost or float(resources.get("materials", 0.0)) < unit_materials or float(campaign.get("manpower", 0.0)) < unit_manpower
		unit_button.tooltip_text = "Стоимость найма списывается сразу. Людские резервы восстанавливаются каждый месяц."
		unit_button.pressed.connect(_recruit_4x_unit_at.bind(str(unit.get("id", "")), selected_historical_province_id))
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
				location_name = ScenarioNames.province_name(location_id, str(province_value.get("name", location_id)))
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
		if str(army_data.get("owner", campaign.get("player_id", ""))) == str(campaign.get("player_id", "")):
			var split_button := _button("РАЗДЕЛИТЬ СТЕК")
			split_button.disabled = float(army_data.get("strength", 0.0)) < 20.0 or not str(army_data.get("destination", "")).is_empty()
			split_button.pressed.connect(func():
				Historical4X.split_army(army_id)
				_refresh_4x_page()
			)
			army_row.add_child(split_button)
			var merge_select := OptionButton.new()
			var merge_ids: Array[int] = []
			for other_value in campaign_armies:
				if typeof(other_value) != TYPE_DICTIONARY:
					continue
				var other: Dictionary = other_value
				if int(other.get("id", -1)) == army_id or str(other.get("owner", "")) != str(campaign.get("player_id", "")) or str(other.get("location", "")) != location_id or not str(other.get("destination", "")).is_empty():
					continue
				merge_select.add_item(str(other.get("name", "Армия")) + " • #" + str(other.get("id", -1)))
				merge_ids.append(int(other.get("id", -1)))
			army_row.add_child(merge_select)
			var merge_button := _button("ОБЪЕДИНИТЬ СТЕКИ")
			merge_button.disabled = merge_ids.is_empty() or not str(army_data.get("destination", "")).is_empty()
			merge_button.pressed.connect(func():
				if merge_select.selected >= 0 and merge_select.selected < merge_ids.size():
					Historical4X.merge_armies(army_id, merge_ids[merge_select.selected])
					_refresh_4x_page()
			)
			army_row.add_child(merge_button)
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
					siege_name = ScenarioNames.province_name(siege_name, str(province_value.get("name", siege_name)))
					break
			siege_card.add_child(_label("%s • месяц осады %d/%d" % [siege_name, int(siege.get("months", 0)), int(siege.get("duration", 0))], 10, "#d9c58f"))
	var province_card := _card("ПРОВИНЦИИ СЦЕНАРИЯ")
	for province_value in campaign.get("provinces", []):
		if typeof(province_value) != TYPE_DICTIONARY:
			continue
		var province: Dictionary = province_value
		var marker := "★ " if bool(province.get("capital", false)) else ""
		var owner_id := str(province.get("owner", ""))
		var owner_mark := "НАША" if owner_id == str(campaign.get("player_id", "")) else ScenarioNames.country_name(owner_id, owner_id)
		var occupation := str(province.get("occupied_by", ""))
		var occupation_text := " • ОККУПИРОВАНО НАМИ" if occupation == str(campaign.get("player_id", "")) else (" • ОККУПИРОВАНО: " + occupation if not occupation.is_empty() else "")
		var province_id := str(province.get("id", ""))
		var province_display_name := ScenarioNames.province_name(province_id, str(province.get("name", "")))
		var province_label := _label("%s%s — %s%s • население %.1f млн • укрепления %d" % [marker, province_display_name, owner_mark, occupation_text, float(province.get("population", 0.0)), int(province.get("fort_level", 0))], 9, "#c7d0c8")
		province_label.tooltip_text = ScenarioNames.province_name_tooltip(province_id)
		province_card.add_child(province_label)
	if not selected_historical_province_id.is_empty():
		for province_value in campaign.get("provinces", []):
			if typeof(province_value) != TYPE_DICTIONARY:
				continue
			var selected_province: Dictionary = province_value
			if str(selected_province.get("id", "")) != selected_historical_province_id:
				continue
			var selected_owner := str(selected_province.get("owner", ""))
			var selected_name_id := str(selected_province.get("id", ""))
			var province_inspector := _card("ВЫБРАННАЯ ПРОВИНЦИЯ • " + ScenarioNames.province_name(selected_name_id, str(selected_province.get("name", ""))))
			province_inspector.tooltip_text = ScenarioNames.province_name_tooltip(selected_name_id)
			var selected_owner_name := ScenarioNames.country_name(selected_owner, selected_owner)
			province_inspector.add_child(_label("ID: %s  •  Владелец: %s  •  Население: %.1f млн" % [selected_historical_province_id, selected_owner_name, float(selected_province.get("population", 0.0))], 11, "#e4e9e1"))
			province_inspector.add_child(_label("Ресурсы: золото %.1f  •  продовольствие %.1f  •  материалы %.1f  •  укрепления %d" % [float(selected_province.get("gold", 0.0)), float(selected_province.get("food", 0.0)), float(selected_province.get("materials", 0.0)), int(selected_province.get("fort_level", 0))], 10, "#c7d0c8"))
			if bool(selected_province.get("revolt_active", false)):
				province_inspector.add_child(_label("ВОССТАНИЕ: действует повстанческий отряд • сила %.0f" % float(selected_province.get("revolt_strength", 0.0)), 10, "#e5a078"))
			if selected_owner == str(campaign.get("player_id", "")):
				province_inspector.add_child(_label("Эта провинция находится под вашим контролем. Армии можно направлять сюда из соседних областей.", 10, "#d9c58f"))
			else:
				province_inspector.add_child(_label("Чужая территория. Перемещение возможно только при объявленной войне и из соседней провинции.", 10, "#d9c58f"))
				var player_id := str(campaign.get("player_id", ""))
				var at_war := false
				for relation_value in campaign.get("relations", []):
					if typeof(relation_value) == TYPE_DICTIONARY and str(relation_value.get("id", "")) == selected_owner and str(relation_value.get("status", "peace")) == "war":
						at_war = true
				var adjacent_army := false
				for army_value in campaign.get("armies", []):
					if typeof(army_value) == TYPE_DICTIONARY and str(army_value.get("owner", "")) == player_id and Military4X.neighbor_ids(campaign, str(army_value.get("location", ""))).has(selected_historical_province_id):
						adjacent_army = true
						break
				var siege_button := _button("НАЧАТЬ ОСАДУ")
				siege_button.disabled = not at_war or not adjacent_army or int(selected_province.get("fort_level", 0)) <= 0
				siege_button.pressed.connect(func():
					Historical4X.start_siege(selected_historical_province_id)
					_refresh_4x_page()
				)
				province_inspector.add_child(siege_button)
			break
	if not selected_historical_province_id.is_empty():
		var selected_build_province: Dictionary = {}
		for province_value in campaign.get("provinces", []):
			if typeof(province_value) == TYPE_DICTIONARY and str(province_value.get("id", "")) == selected_historical_province_id:
				selected_build_province = province_value
				break
		if not selected_build_province.is_empty() and str(selected_build_province.get("owner", "")) == str(campaign.get("player_id", "")):
			var construction_name_id := str(selected_build_province.get("id", ""))
			var construction_card := _card("СТРОИТЕЛЬСТВО • " + ScenarioNames.province_name(construction_name_id, str(selected_build_province.get("name", ""))))
			construction_card.tooltip_text = ScenarioNames.province_name_tooltip(construction_name_id)
			construction_card.add_child(_label("Стоимость оплачивается сразу. Завершение занимает несколько месяцев; каждый объект имеет содержание и меняет показатели провинции.", 10, "#aebfbd"))
			for building in [
				{"id":"farm","name":"Агрокомплекс","cost":"22 золота / 8 материалов"},
				{"id":"factory","name":"Промышленный завод","cost":"35 золота / 18 материалов"},
				{"id":"road","name":"Дорожная сеть","cost":"18 золота / 10 материалов"},
				{"id":"railway","name":"Железнодорожный узел","cost":"32 золота / 20 материалов"},
				{"id":"port","name":"Морской порт","cost":"38 золота / 24 материала"},
				{"id":"market","name":"Рынок","cost":"28 золота / 12 материалов"},
				{"id":"university","name":"Университет","cost":"30 золота / 15 материалов"},
				{"id":"fortification","name":"Укрепления","cost":"26 золота / 18 материалов"},
				{"id":"barracks","name":"Казармы","cost":"24 золота / 16 материалов"},
				{"id":"military_base","name":"Военная база","cost":"48 золота / 32 материала"}
			]:
				var building_id := str(building["id"])
				var building_data: Dictionary = Economy4X.building_catalog().get(building_id, {})
				var build_button := _button("ПОСТРОИТЬ • %s • %s" % [str(building["name"]), str(building["cost"])])
				build_button.disabled = float(resources.get("gold", 0.0)) < float(building_data.get("gold", 0.0)) or float(resources.get("materials", 0.0)) < float(building_data.get("materials", 0.0))
				build_button.pressed.connect(_queue_4x_construction.bind(selected_historical_province_id, building_id))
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
	var political_factions: Dictionary = campaign.get("factions", {})
	var ruling_faction := str(campaign.get("ruling_faction", "people"))
	var faction_names := {"people":"Народ","merchants":"Купцы","nobility":"Знать"}
	factions_card.add_child(_label("Правящая коалиция: %s • Руководство: %s" % [str(faction_names.get(ruling_faction, ruling_faction)), str(campaign.get("political_leader", "Народная коалиция"))], 11, "#e4e9e1"))
	factions_card.add_child(_label("Поддержка: народ %.0f%% • купцы %.0f%% • знать %.0f%%" % [float(political_factions.get("people", 0.0)), float(political_factions.get("merchants", 0.0)), float(political_factions.get("nobility", 0.0))], 10, "#c7d0c8"))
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
	var political_movement := str(campaign.get("active_political_movement", ""))
	ideology_card.add_child(_label("Курс правительства: %s • наиболее влиятельное течение: %s" % [Politics4X.ideology_name(government_ideology), Politics4X.ideology_name(dominant_ideology)], 10, "#e4e9e1"))
	ideology_card.add_child(_label("Давление политических движений: %.0f/100%s" % [float(campaign.get("movement_pressure", 0.0)), " • " + Politics4X.ideology_name(political_movement) if not political_movement.is_empty() else ""], 10, "#d9c58f"))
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
		outcome_card.add_child(_label(Historical4X.outcome_description(), 11, "#d5d9cd"))
