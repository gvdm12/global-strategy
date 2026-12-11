extends RefCounted
class_name Politics4X

static func process_month(state: Dictionary, _data: Dictionary) -> void:
	var support: Dictionary = state.get("factions", {"nobility":35.0,"merchants":30.0,"people":35.0})
	var laws: Array = state.get("active_laws", [])
	var stability := int(state.get("stability", 0))
	var happiness := int(state.get("happiness", 55))
	var trust := int(state.get("government_trust", 50))
	var gold_modifier := 0.0
	var science_modifier := 0.0
	var food_modifier := 0.0
	var defense_modifier := 0.0
	var social_modifier := 0.0
	var tax_efficiency_modifier := 0.0
	var production_modifier := 0.0
	var population_growth_modifier := 0.0
	var happiness_modifier := 0.0
	var unrest_reduction := 0.0
	var trade_modifier := 0.0
	var recurring_cost := 0.0
	var military_quality_modifier := 0.0
	var control_modifier := 0.0
	var state_control := clampf(float(state.get("state_control", 45.0)), 0.0, 100.0)
	var ideology_cooldown := maxi(0, int(state.get("ideology_change_cooldown", 0)))
	if ideology_cooldown > 0:
		state["ideology_change_cooldown"] = ideology_cooldown - 1
	var cooldown := maxi(0, int(state.get("government_change_cooldown", 0)))
	if cooldown > 0:
		state["government_change_cooldown"] = cooldown - 1
	if state_control >= 75.0:
		stability = mini(3, stability + 1)
		happiness = maxi(0, happiness - 1)
	elif state_control <= 20.0:
		trust = maxi(0, trust - 1)

	# Laws have persistent monthly effects and political trade-offs.
	for law_id in laws:
		match str(law_id):
			"land_reform":
				population_growth_modifier += 0.00015
				happiness_modifier += 0.15
			"tax_reform":
				tax_efficiency_modifier += 0.08
				trust = mini(100, trust + 1)
			"public_health":
				population_growth_modifier += 0.0002
				happiness_modifier += 0.25
				recurring_cost += 0.35
			"public_works", "infrastructure_act":
				stability = mini(3, stability + 1)
				production_modifier += 0.025
				gold_modifier -= 0.8
			"censorship":
				control_modifier += 0.2
				support["people"] = maxf(0.0, float(support.get("people", 0.0)) - 1.5)
				support["nobility"] = minf(100.0, float(support.get("nobility", 0.0)) + 1.0)
				trust = maxi(0, trust - 1)
			"press_freedom":
				support["people"] = minf(100.0, float(support.get("people", 0.0)) + 1.0)
				happiness = mini(100, happiness + 1)
			"public_education", "research_grants":
				science_modifier += 0.75
				happiness_modifier += 0.15
				gold_modifier -= 0.5
			"industrial_subsidies":
				gold_modifier -= 0.6
				production_modifier += 0.02
			"military_industry":
				gold_modifier -= 0.6
				defense_modifier += 1.0
				military_quality_modifier += 0.025
			"food_rationing":
				food_modifier += 0.2
				happiness = maxi(0, happiness - 1)
			"welfare", "housing_program", "labor_protection":
				social_modifier += 1.0
				happiness_modifier += 0.35
				unrest_reduction += 0.45
				recurring_cost += 0.25
			"conscription":
				defense_modifier += 1.5
				military_quality_modifier += 0.015
				happiness = maxi(0, happiness - 1)
			"professional_army":
				defense_modifier -= 1.0
				military_quality_modifier += 0.04
				gold_modifier -= 0.8
			"free_trade":
				gold_modifier += 0.6
				trade_modifier += 0.18
			"tariffs", "corporate_tax":
				gold_modifier += 0.8
				tax_efficiency_modifier += 0.04
				support["merchants"] = maxf(0.0, float(support.get("merchants", 0.0)) - 0.8)
			"neutrality_act":
				defense_modifier -= 0.5
				military_quality_modifier -= 0.01
				trust = mini(100, trust + 1)
			"central_planning":
				gold_modifier -= 0.3
				science_modifier += 0.3
			"local_autonomy":
				control_modifier -= 0.2
				stability = mini(3, stability + 1)
				unrest_reduction += 0.3
				happiness_modifier += 0.2
				gold_modifier -= 0.2
			"civil_service":
				control_modifier += 0.15
				trust = mini(100, trust + 1)
				gold_modifier -= 0.2
			"currency_control":
				gold_modifier += 0.4
				happiness = maxi(0, happiness - 1)
			"environmental_standards":
				gold_modifier -= 0.3
				happiness_modifier += 0.25
				recurring_cost += 0.15

	var government := str(state.get("government_form", "parliamentary"))
	match government:
		"parliamentary":
			control_modifier -= 0.1
			happiness = mini(100, happiness + 1)
			support["people"] = minf(100.0, float(support.get("people", 0.0)) + 0.3)
		"authoritarian":
			control_modifier += 0.35
			stability = mini(3, stability + 1)
			happiness = maxi(0, happiness - 1)
			support["nobility"] = minf(100.0, float(support.get("nobility", 0.0)) + 0.3)
		"technocratic":
			control_modifier += 0.1
			science_modifier += 1.0
			gold_modifier -= 0.4
			support["merchants"] = minf(100.0, float(support.get("merchants", 0.0)) + 0.3)

	var total := 0.0
	for key in support.keys():
		support[key] = clampf(float(support[key]), 0.0, 100.0)
		total += float(support[key])
	if total > 0.0:
		for key in support.keys():
			support[key] = roundf(float(support[key]) * 100.0 / total)
	state["factions"] = support
	state["stability"] = clampi(stability, -3, 3)
	state["happiness"] = clampi(happiness, 0, 100)
	state["government_trust"] = clampi(trust, 0, 100)
	state_control = clampf(state_control + control_modifier, 0.0, 100.0)
	state["state_control"] = state_control
	_process_faction_politics(state, support)
	_process_ideological_movements(state)
	_process_parliament(state)
	_update_political_legitimacy(state)
	_process_political_events(state)
	_apply_cabinet_effects(state)
	var cabinet_effects: Dictionary = state.get("cabinet_effects", {})
	var government_ideology := str(state.get("government_ideology", "social_democracy"))
	match government_ideology:
		"communism":
			gold_modifier -= 0.25
			production_modifier += 0.025
			social_modifier += 0.5
		"socialism":
			social_modifier += 0.45
			unrest_reduction += 0.15
		"liberalism":
			trade_modifier += 0.08
			tax_efficiency_modifier += 0.02
		"conservatism", "monarchism":
			control_modifier += 0.08
			stability = mini(3, stability + 1)
		"nationalism":
			defense_modifier += 0.4
		"fascism":
			defense_modifier += 0.8
			control_modifier += 0.25
			trust = maxi(0, trust - 1)
		"agrarianism":
			food_modifier += 0.08
	state["government_trust"] = clampi(trust, 0, 100)
	state["state_control"] = clampf(state_control + control_modifier, 0.0, 100.0)
	state["stability"] = clampi(stability, -3, 3)
	var cabinet_effects: Dictionary = state.get("cabinet_effects", {})
	state["law_modifiers"] = {
		"gold":gold_modifier + float(cabinet_effects.get("gold", 0.0)),"science":science_modifier + float(cabinet_effects.get("science", 0.0)),"food":food_modifier,
		"defense":defense_modifier,"social":social_modifier,
		"tax_efficiency":tax_efficiency_modifier,"production":production_modifier,
		"population_growth":population_growth_modifier,"happiness":happiness_modifier,
		"unrest_reduction":unrest_reduction + float(cabinet_effects.get("unrest_reduction", 0.0)),"trade":trade_modifier + float(cabinet_effects.get("trade", 0.0)),"recurring_cost":recurring_cost,
		"military_quality":military_quality_modifier + float(cabinet_effects.get("military_quality", 0.0))
	}

static func toggle_law(state: Dictionary, law_id: String, data: Dictionary) -> bool:
	var law: Dictionary = {}
	for item in data.get("laws", []):
		if str(item.get("id", "")) == law_id:
			law = item
			break
	if law.is_empty():
		return false
	var active: Array = state.get("active_laws", [])
	if active.has(law_id):
		active.erase(law_id)
	else:
		var cost := float(law.get("cost", 0.0))
		var resources: Dictionary = state.get("resources", {})
		if float(resources.get("gold", 0.0)) < cost:
			return false
		resources["gold"] = float(resources.get("gold", 0.0)) - cost
		state["resources"] = resources
		active.append(law_id)
		var faction := str(law.get("faction", "people"))
		var factions: Dictionary = state.get("factions", {})
		factions[faction] = minf(100.0, float(factions.get(faction, 0.0)) + 3.0)
		state["factions"] = factions
	state["active_laws"] = active
	return true


static func resolve_social_tension(state: Dictionary, action: String) -> bool:
	var specs := {
		"dialogue": {"cost":8.0,"unrest":8.0,"happiness":3,"trust":4,"stability":0,"control":-3.0,"headline":"Начат общественный диалог","body":"Правительство открыло переговоры с представителями регионов."},
		"social_package": {"cost":18.0,"unrest":14.0,"happiness":5,"trust":2,"stability":1,"control":0.0,"headline":"Принят социальный пакет","body":"Дополнительные средства направлены на поддержку населения и снижение напряжённости."},
		"administrative_reform": {"cost":12.0,"unrest":5.0,"happiness":1,"trust":6,"stability":1,"control":4.0,"headline":"Проведена административная реформа","body":"Государственные учреждения обновлены, а управление регионами стало эффективнее."}
	}
	if not specs.has(action):
		return false
	var spec: Dictionary = specs[action]
	var resources: Dictionary = state.get("resources", {})
	if float(resources.get("gold", 0.0)) < float(spec["cost"]):
		return false
	resources["gold"] = float(resources.get("gold", 0.0)) - float(spec["cost"])
	state["resources"] = resources
	state["happiness"] = clampi(int(state.get("happiness", 55)) + int(spec["happiness"]), 0, 100)
	state["government_trust"] = clampi(int(state.get("government_trust", 50)) + int(spec["trust"]), 0, 100)
	state["stability"] = clampi(int(state.get("stability", 0)) + int(spec["stability"]), -3, 3)
	state["state_control"] = clampf(float(state.get("state_control", 45.0)) + float(spec["control"]), 0.0, 100.0)
	var provinces: Array = state.get("provinces", [])
	var player_id := str(state.get("player_id", ""))
	for index in range(provinces.size()):
		if typeof(provinces[index]) != TYPE_DICTIONARY:
			continue
		var province: Dictionary = provinces[index]
		if str(province.get("owner", "")) != player_id:
			continue
		var current_unrest := float(province.get("unrest", 100.0 - float(province.get("happiness", state.get("happiness", 55)))))
		province["unrest"] = clampf(current_unrest - float(spec["unrest"]), 0.0, 100.0)
		province["happiness"] = clampf(float(province.get("happiness", state["happiness"])) + float(spec["happiness"]) * 0.5, 0.0, 100.0)
		provinces[index] = province
	state["provinces"] = provinces
	var news: Array = state.get("world_news", [])
	news.push_front({"turn":int(state.get("turn", 1)),"year":int(state.get("year", 1936)),"month":int(state.get("month", 1)),"category":"politics","headline":str(spec["headline"]),"body":str(spec["body"])})
	state["world_news"] = news.slice(0, 60)
	return true


static func _process_faction_politics(state: Dictionary, factions: Dictionary) -> void:
	var people := float(factions.get("people", 35.0))
	var merchants := float(factions.get("merchants", 30.0))
	var nobility := float(factions.get("nobility", 35.0))
	var happiness := float(state.get("happiness", 55))
	var trust := float(state.get("government_trust", 50))
	var unrest := float(state.get("national_unrest", 0.0))
	var tax_rate := float(state.get("tax_rate", 15.0))
	var laws: Array = state.get("active_laws", [])
	people += (happiness - 50.0) * 0.012 - maxf(0.0, tax_rate - 20.0) * 0.025 - unrest * 0.008
	merchants += (20.0 - tax_rate) * 0.018
	nobility += (float(state.get("state_control", 45.0)) - 45.0) * 0.006
	if laws.has("welfare") or laws.has("labor_protection") or laws.has("housing_program"):
		people += 0.25
	if laws.has("free_trade") or laws.has("industrial_subsidies"):
		merchants += 0.2
	if laws.has("conscription") or laws.has("military_industry"):
		nobility += 0.2
	if laws.has("local_autonomy") or laws.has("press_freedom"):
		people += 0.15
	var total := maxf(1.0, people + merchants + nobility)
	factions["people"] = roundf(clampf(people * 100.0 / total, 0.0, 100.0))
	factions["merchants"] = roundf(clampf(merchants * 100.0 / total, 0.0, 100.0))
	factions["nobility"] = roundf(clampf(nobility * 100.0 / total, 0.0, 100.0))
	state["factions"] = factions

	var ruling := str(state.get("ruling_faction", "people"))
	var countdown := maxi(0, int(state.get("months_to_election", 48)) - 1)
	if countdown == 0:
		_hold_election(state, "Очередные выборы завершены")
		countdown = 48
		ruling = str(state.get("ruling_faction", "people"))
	state["months_to_election"] = countdown

	var crisis: Dictionary = state.get("political_crisis", {})
	var parliament: Dictionary = state.get("parliament", {})
	var majority := int(parliament.get("majority_seats", 0))
	if crisis.is_empty():
		var ruling_support := float(factions.get(ruling, 0.0))
		if ruling_support < 18.0 or trust < 22.0 or (happiness < 25.0 and unrest > 65.0) or (str(state.get("government_form", "parliamentary")) == "parliamentary" and majority < 45):
			var reason := "потеря поддержки правящей коалиции"
			if trust < 22.0:
				reason = "кризис доверия к правительству"
			elif happiness < 25.0 and unrest > 65.0:
				reason = "массовое общественное недовольство"
			elif majority < 45:
				reason = "правительство потеряло парламентское большинство"
			crisis = {"reason":reason,"months_left":3,"triggered_turn":int(state.get("turn", 1)),"stage":"confidence"}
			state["political_crisis"] = crisis
			_push_political_news(state, "Начался политический кризис", "В стране возник кризис: %s. Парламент и правительство должны согласовать дальнейший курс." % reason)
	else:
		var months_left := int(crisis.get("months_left", 3)) - 1
		crisis["months_left"] = months_left
		if months_left <= 0:
			_resolve_automatic_regime_transition(state, factions, crisis)
		else:
			state["political_crisis"] = crisis

static func _update_political_legitimacy(state: Dictionary) -> void:
	var trust := float(state.get("government_trust", 50.0))
	var happiness := float(state.get("happiness", 55.0))
	var unrest := float(state.get("national_unrest", 0.0))
	var legitimacy := clampf(trust * 0.55 + happiness * 0.45 - unrest * 0.12, 0.0, 100.0)
	var military_influence := float(state.get("military_influence", 30.0))
	var at_war := false
	for relation_value in state.get("relations", []):
		if typeof(relation_value) == TYPE_DICTIONARY and str(relation_value.get("status", "peace")) == "war":
			at_war = true
			break
	military_influence += 0.45 if at_war else -0.15
	military_influence += clampf(float(state.get("defense_budget", 8.0)) - 8.0, -4.0, 8.0) * 0.025
	if state.get("active_laws", []).has("conscription"):
		military_influence += 0.12
	if str(state.get("government_form", "parliamentary")) == "authoritarian":
		military_influence += 0.08
	else:
		military_influence -= 0.04
	state["political_legitimacy"] = roundf(legitimacy * 10.0) / 10.0
	state["military_influence"] = roundf(clampf(military_influence, 0.0, 100.0) * 10.0) / 10.0

static func _resolve_automatic_regime_transition(state: Dictionary, factions: Dictionary, crisis: Dictionary) -> void:
	var form := str(state.get("government_form", "parliamentary"))
	var legitimacy := float(state.get("political_legitimacy", 50.0))
	var military_influence := float(state.get("military_influence", 30.0))
	var parliament: Dictionary = state.get("parliament", {})
	var opposition := int(parliament.get("opposition_seats", 0))
	var headline := "Сформировано новое правительство"
	var body := ""
	if military_influence >= 72.0 and legitimacy < 30.0:
		state["government_form"] = "authoritarian"
		state["ruling_faction"] = "nobility"
		state["political_leader"] = "Переходный государственный совет"
		state["government_trust"] = maxi(0, int(state.get("government_trust", 50)) - 8)
		state["happiness"] = maxi(0, int(state.get("happiness", 55)) - 5)
		state["stability"] = clampi(int(state.get("stability", 0)) - 1, -3, 3)
		headline = "Внеочередная смена режима"
		body = "На фоне глубокого кризиса и усиления роли вооружённых сил прежний кабинет утратил полномочия. Сформирована временная администрация. Событие отражено как абстрактный политический переход."
	elif opposition >= 51:
		_form_opposition_government(state)
		state["government_trust"] = clampi(int(state.get("government_trust", 50)) - 3, 0, 100)
		headline = "Правительство сменилось после парламентского кризиса"
		body = "Оппозиционные партии сформировали новое большинство и получили возможность назначить кабинет."
	elif form == "parliamentary":
		_elect_parliament(state)
		state["government_form"] = "parliamentary"
		state["government_trust"] = clampi(int(state.get("government_trust", 50)) - 3, 0, 100)
		headline = "Назначены внеочередные парламентские выборы"
		body = "Правительство утратило доверие, но оппозиция не располагала готовым большинством. Состоялись новые выборы."
	else:
		var strongest := _strongest_faction(factions)
		state["ruling_faction"] = strongest
		state["government_form"] = _government_for_faction(strongest)
		state["political_leader"] = _faction_leader_title(strongest)
		state["government_trust"] = maxi(0, int(state.get("government_trust", 50)) - 5)
		body = "После распада прежней коалиции власть перешла к наиболее влиятельной общественной фракции."
	state["government_change_cooldown"] = 12
	state["regime_change_count"] = int(state.get("regime_change_count", 0)) + 1
	state["political_crisis"] = {}
	_push_political_news(state, headline, body)

static func _strongest_faction(factions: Dictionary) -> String:
	var strongest := "people"
	var best := -1.0
	for faction in ["people", "merchants", "nobility"]:
		var value := float(factions.get(faction, 0.0))
		if value > best:
			best = value
			strongest = faction
	return strongest

static func _faction_leader_title(faction: String) -> String:
	match faction:
		"nobility":
			return "Кабинет знати"
		"merchants":
			return "Технократическая коалиция"
		_:
			return "Народная коалиция"

static func _government_for_faction(faction: String) -> String:
	match faction:
		"nobility":
			return "authoritarian"
		"merchants":
			return "technocratic"
		_:
			return "parliamentary"

static func _hold_election(state: Dictionary, headline: String) -> void:
	var factions: Dictionary = state.get("factions", {})
	var winner := _strongest_faction(factions)
	var previous := str(state.get("ruling_faction", "people"))
	state["ruling_faction"] = winner
	_elect_parliament(state)
	var elected_parliament: Dictionary = state.get("parliament", {})
	state["political_leader"] = _party_name(str(elected_parliament.get("ruling_party", "social_democrats")))
	if previous != winner:
		state["government_trust"] = mini(100, int(state.get("government_trust", 50)) + 3)
		_push_political_news(state, headline, "По итогам голосования большинство получила фракция «%s». Сформирован новый кабинет." % _faction_leader_title(winner))
	else:
		_push_political_news(state, headline, "Правящая коалиция сохранила большинство. Кабинет продолжит работу.")

static func call_vote_of_no_confidence(state: Dictionary) -> bool:
	if not str(state.get("political_crisis", {}).get("reason", "")).is_empty():
		return false
	if str(state.get("government_form", "parliamentary")) != "parliamentary":
		return false
	var parliament: Dictionary = state.get("parliament", {})
	if int(parliament.get("opposition_seats", 0)) < 51:
		return false
	state["political_crisis"] = {"reason":"парламент вынес вотум недоверия кабинету","months_left":1,"triggered_turn":int(state.get("turn", 1)),"stage":"confidence_vote"}
	_push_political_news(state, "Парламент вынес вотум недоверия", "Оппозиция собрала большинство голосов и потребовала сформировать новое правительство.")
	return true

static func _form_opposition_government(state: Dictionary) -> void:
	var parliament: Dictionary = state.get("parliament", {})
	var support: Dictionary = parliament.get("party_support", {})
	var seats: Dictionary = parliament.get("seats", {})
	var old_coalition: Array = parliament.get("coalition", [])
	var winner := _strongest_party_excluding(support, old_coalition)
	if winner.is_empty():
		winner = _strongest_party(support)
	var coalition: Array = [winner]
	var coalition_seats := int(seats.get(winner, 0))
	while coalition_seats < 51 and coalition.size() < support.size():
		var partner := _strongest_party_excluding(support, coalition + old_coalition)
		if partner.is_empty():
			break
		coalition.append(partner)
		coalition_seats += int(seats.get(partner, 0))
	parliament["ruling_party"] = winner
	parliament["coalition"] = coalition
	parliament["majority_seats"] = coalition_seats
	parliament["opposition_seats"] = maxi(0, 100 - coalition_seats)
	parliament["government_name"] = _party_name(winner) + (" и коалиция" if coalition.size() > 1 else "")
	state["parliament"] = parliament
	state["government_form"] = "parliamentary"
	state["political_leader"] = _party_name(winner)
	state["ruling_faction"] = "people" if winner == "social_democrats" else ("merchants" if winner == "liberals" else "nobility")
	state["government_ideology"] = str({"social_democrats":"social_democracy","liberals":"liberalism","conservatives":"conservatism","nationalists":"nationalism","agrarians":"agrarianism"}.get(winner, "social_democracy"))
	state["government_change_cooldown"] = 12

static func resolve_political_crisis(state: Dictionary, action: String) -> bool:
	var crisis: Dictionary = state.get("political_crisis", {})
	if crisis.is_empty():
		return false
	var costs := {"coalition":12.0,"reforms":18.0,"early_election":5.0,"emergency_transition":20.0}
	if not costs.has(action):
		return false
	if action == "emergency_transition" and (float(state.get("political_legitimacy", 50.0)) > 40.0 or float(state.get("military_influence", 30.0)) < 45.0):
		return false
	var resources: Dictionary = state.get("resources", {})
	var cost := float(costs[action])
	if float(resources.get("gold", 0.0)) < cost:
		return false
	resources["gold"] = float(resources.get("gold", 0.0)) - cost
	state["resources"] = resources
	match action:
		"coalition":
			var parliament: Dictionary = state.get("parliament", {})
			var support: Dictionary = parliament.get("party_support", {})
			var strongest_party := _strongest_party(support)
			var partner := _strongest_party_excluding(support, [strongest_party])
			var coalition: Array = [strongest_party]
			var seats: Dictionary = parliament.get("seats", {})
			var coalition_seats := int(seats.get(strongest_party, 0))
			if coalition_seats < 51 and not partner.is_empty():
				coalition.append(partner)
				coalition_seats += int(seats.get(partner, 0))
			parliament["ruling_party"] = strongest_party
			parliament["coalition"] = coalition
			parliament["majority_seats"] = coalition_seats
			parliament["opposition_seats"] = maxi(0, 100 - coalition_seats)
			state["parliament"] = parliament
			state["government_form"] = "parliamentary"
			state["government_change_cooldown"] = 12
			state["political_leader"] = _party_name(strongest_party)
			state["ruling_faction"] = "people" if strongest_party in ["social_democrats", "agrarians"] else ("merchants" if strongest_party == "liberals" else "nobility")
			state["government_ideology"] = str({"social_democrats":"social_democracy","liberals":"liberalism","conservatives":"conservatism","nationalists":"nationalism","agrarians":"agrarianism"}.get(strongest_party, "social_democracy"))
			state["government_trust"] = mini(100, int(state.get("government_trust", 50)) + 8)
			state["stability"] = clampi(int(state.get("stability", 0)) + 1, -3, 3)
			_push_political_news(state, "Сформировано коалиционное правительство", "Партии согласовали программу и восстановили парламентское большинство.")
		"reforms":
			state["government_form"] = "parliamentary"
			state["government_change_cooldown"] = 12
			state["government_trust"] = mini(100, int(state.get("government_trust", 50)) + 10)
			state["happiness"] = mini(100, int(state.get("happiness", 55)) + 6)
			state["stability"] = clampi(int(state.get("stability", 0)) + 1, -3, 3)
			_elect_parliament(state)
			_push_political_news(state, "Проведены конституционные реформы", "Полномочия кабинета ограничены парламентскими процедурами, сформировано новое правительство.")
		"early_election":
			_elect_parliament(state)
			state["government_form"] = "parliamentary"
			state["government_change_cooldown"] = 12
			state["months_to_election"] = 48
			state["government_trust"] = mini(100, int(state.get("government_trust", 50)) + 4)
		"emergency_transition":
			state["government_form"] = "authoritarian"
			state["ruling_faction"] = "nobility"
			state["political_leader"] = "Переходный государственный совет"
			state["government_change_cooldown"] = 18
			state["government_trust"] = maxi(0, int(state.get("government_trust", 50)) - 6)
			state["happiness"] = maxi(0, int(state.get("happiness", 55)) - 4)
			state["state_control"] = clampf(float(state.get("state_control", 45.0)) + 8.0, 0.0, 100.0)
			state["regime_change_count"] = int(state.get("regime_change_count", 0)) + 1
			_push_political_news(state, "Произошла внеочередная смена режима", "В условиях кризиса прежнее правительство уступило полномочия временному государственному совету. Это абстрактное политическое событие изменило форму правления и внутренние показатели.")
	state["political_crisis"] = {}
	return true

static func _push_political_news(state: Dictionary, headline: String, body: String) -> void:
	var news: Array = state.get("world_news", [])
	news.push_front({"turn":int(state.get("turn", 1)),"year":int(state.get("year", 1936)),"month":int(state.get("month", 1)),"category":"politics","headline":headline,"body":body})
	state["world_news"] = news.slice(0, 60)


static func ideology_definitions() -> Array:
	return [
		{"id":"communism","name":"Коммунизм","description":"Общественная собственность и централизованное планирование.","color":"#b65b55"},
		{"id":"socialism","name":"Социализм","description":"Сильная социальная политика и перераспределение.","color":"#c47b68"},
		{"id":"social_democracy","name":"Социал-демократия","description":"Рыночная экономика с развитой системой социальной защиты.","color":"#d29a70"},
		{"id":"liberalism","name":"Либерализм","description":"Гражданские свободы, конкуренция и свободная торговля.","color":"#78a9b5"},
		{"id":"conservatism","name":"Консерватизм","description":"Традиционные институты и постепенные изменения.","color":"#9d9b78"},
		{"id":"nationalism","name":"Национализм","description":"Приоритет национального суверенитета и единства.","color":"#b88d55"},
		{"id":"fascism","name":"Фашизм","description":"Авторитарный ультранационализм; в игре связан с ограничением свобод и ростом напряжённости.","color":"#a65b55"},
		{"id":"agrarianism","name":"Аграризм","description":"Приоритет сельских регионов и интересов землевладельцев.","color":"#8ca477"},
		{"id":"monarchism","name":"Монархизм","description":"Сохранение или восстановление наследственной монархии.","color":"#a28ab5"}
	]

static func ideology_name(ideology_id: String) -> String:
	for ideology in ideology_definitions():
		if str(ideology["id"]) == ideology_id:
			return str(ideology["name"])
	return "Неизвестное течение"

static func _process_ideological_movements(state: Dictionary) -> void:
	var support: Dictionary = state.get("ideology_support", {})
	if support.is_empty():
		support = {"communism":7.0,"socialism":12.0,"social_democracy":20.0,"liberalism":18.0,"conservatism":17.0,"nationalism":10.0,"fascism":4.0,"agrarianism":8.0,"monarchism":4.0}
	var happiness := float(state.get("happiness", 55))
	var unrest := float(state.get("national_unrest", 0.0))
	var trust := float(state.get("government_trust", 50))
	var laws: Array = state.get("active_laws", [])
	var war := false
	for relation_value in state.get("relations", []):
		if typeof(relation_value) == TYPE_DICTIONARY and str(relation_value.get("status", "peace")) == "war":
			war = true
			break
	var changes := {
		"communism":(unrest - 45.0) * 0.012 + (4.0 if laws.has("central_planning") else 0.0),
		"socialism":(55.0 - happiness) * 0.009 + (2.0 if laws.has("welfare") or laws.has("labor_protection") else 0.0),
		"social_democracy":(happiness - 45.0) * 0.006 + (2.0 if laws.has("public_health") or laws.has("public_education") else 0.0),
		"liberalism":(trust - 45.0) * 0.008 + (2.0 if laws.has("press_freedom") or laws.has("free_trade") else 0.0),
		"conservatism":(float(state.get("state_control", 45.0)) - 45.0) * 0.006 + (1.5 if laws.has("civil_service") else 0.0),
		"nationalism":(3.0 if war else 0.0) + (2.0 if float(state.get("tension_average", 0.0)) > 55.0 else 0.0),
		"fascism":(unrest - 65.0) * 0.014 + (3.0 if war and trust < 35.0 else 0.0),
		"agrarianism":(2.0 if float(state.get("food_security", 50.0)) < 35.0 else 0.0),
		"monarchism":(2.0 if str(state.get("government_form", "parliamentary")) == "authoritarian" else -0.2)
	}
	for ideology_id in changes.keys():
		support[ideology_id] = clampf(float(support.get(ideology_id, 5.0)) + float(changes[ideology_id]) * 0.08, 0.5, 65.0)
	var total := 0.0
	for ideology_id in support.keys():
		total += float(support[ideology_id])
	if total > 0.0:
		for ideology_id in support.keys():
			support[ideology_id] = roundf(float(support[ideology_id]) * 100.0 / total * 10.0) / 10.0
	var dominant := "social_democracy"
	var highest := -1.0
	for ideology_id in support.keys():
		if float(support[ideology_id]) > highest:
			highest = float(support[ideology_id])
			dominant = str(ideology_id)
	state["ideology_support"] = support
	state["dominant_ideology"] = dominant
	state["active_political_movement"] = dominant if highest >= 22.0 else ""
	state["movement_pressure"] = clampf(float(state.get("movement_pressure", 0.0)) + (maxf(0.0, highest - 30.0) * 0.025 if highest >= 30.0 else -0.4), 0.0, 100.0)
	if float(state.get("movement_pressure", 0.0)) >= 75.0 and str(state.get("political_crisis", {}).get("reason", "")) == "":
		state["political_crisis"] = {"reason":"рост влияния крупного политического движения","months_left":3,"triggered_turn":int(state.get("turn", 1))}
		_push_political_news(state, "Политический кризис из-за массового движения", "Сильное общественное движение требует изменения курса. Правительству предстоит провести переговоры или реформы.")

static func endorse_ideology(state: Dictionary, ideology_id: String) -> bool:
	var valid := false
	for ideology in ideology_definitions():
		if str(ideology["id"]) == ideology_id:
			valid = true
			break
	if not valid or int(state.get("ideology_change_cooldown", 0)) > 0:
		return false
	var resources: Dictionary = state.get("resources", {})
	if float(resources.get("gold", 0.0)) < 10.0:
		return false
	resources["gold"] = float(resources.get("gold", 0.0)) - 10.0
	state["resources"] = resources
	var support: Dictionary = state.get("ideology_support", {})
	if support.is_empty():
		_process_ideological_movements(state)
		support = state.get("ideology_support", {})
	for key in support.keys():
		support[key] = maxf(0.5, float(support[key]) - (5.0 if str(key) != ideology_id else 0.0))
	support[ideology_id] = float(support.get(ideology_id, 5.0)) + 8.0
	var total := 0.0
	for key in support.keys():
		total += float(support[key])
	for key in support.keys():
		support[key] = roundf(float(support[key]) * 1000.0 / maxf(1.0, total)) / 10.0
	state["ideology_support"] = support
	state["government_ideology"] = ideology_id
	state["ideology_change_cooldown"] = 12
	state["movement_pressure"] = maxf(0.0, float(state.get("movement_pressure", 0.0)) - 8.0)
	_push_political_news(state, "Правительство объявило идеологический курс", "Правительство официально обозначило курс: %s. Решение повлияет на общественную поддержку и внутреннюю политику." % ideology_id)
	return true

static func _party_definitions() -> Array:
	return [
		{"id":"social_democrats","name":"Социал-демократы","ideology":"Социал-демократия","people":0.82,"merchants":0.18,"nobility":0.05},
		{"id":"liberals","name":"Либералы","ideology":"Либерализм","people":0.28,"merchants":0.82,"nobility":0.12},
		{"id":"conservatives","name":"Консерваторы","ideology":"Консерватизм","people":0.12,"merchants":0.28,"nobility":0.82},
		{"id":"nationalists","name":"Национальный блок","ideology":"Национализм","people":0.32,"merchants":0.18,"nobility":0.72},
		{"id":"agrarians","name":"Аграрная партия","ideology":"Аграризм","people":0.58,"merchants":0.08,"nobility":0.42}
	]

static func _calculate_party_support(factions: Dictionary, ideology_support: Dictionary = {}) -> Dictionary:
	var raw: Dictionary = {}
	var total := 0.0
	for party in _party_definitions():
		var score := float(factions.get("people", 35.0)) * float(party["people"]) + float(factions.get("merchants", 30.0)) * float(party["merchants"]) + float(factions.get("nobility", 35.0)) * float(party["nobility"])
		var party_id := str(party["id"])
		var ideology_bonus := 0.0
		for ideology_id in ideology_support.keys():
			var mapped_party := "social_democrats" if str(ideology_id) in ["communism", "socialism", "social_democracy"] else ("liberals" if str(ideology_id) == "liberalism" else ("conservatives" if str(ideology_id) in ["conservatism", "monarchism"] else ("nationalists" if str(ideology_id) in ["nationalism", "fascism"] else "agrarians")))
			if mapped_party == party_id:
				ideology_bonus += float(ideology_support[ideology_id]) * 0.35
		score += ideology_bonus
		raw[party_id] = maxf(0.1, score)
		total += maxf(0.1, score)
	for party_id in raw.keys():
		raw[party_id] = roundf(float(raw[party_id]) * 100.0 / maxf(1.0, total))
	return raw

static func _party_name(party_id: String) -> String:
	for party in _party_definitions():
		if str(party["id"]) == party_id:
			return str(party["name"])
	return "Независимые депутаты"

static func _process_parliament(state: Dictionary) -> void:
	var factions: Dictionary = state.get("factions", {"people":35.0,"merchants":30.0,"nobility":35.0})
	var parliament: Dictionary = state.get("parliament", {})
	var support := _calculate_party_support(factions, state.get("ideology_support", {}))
	var seats: Dictionary = {}
	var total_seats := 0
	for party_id in support.keys():
		var count := roundi(float(support[party_id]))
		seats[party_id] = count
		total_seats += count
	if total_seats != 100:
		var largest := "social_democrats"
		for party_id in seats.keys():
			if int(seats[party_id]) > int(seats.get(largest, 0)):
				largest = str(party_id)
		seats[largest] = maxi(0, int(seats[largest]) + 100 - total_seats)
	parliament["party_support"] = support
	parliament["seats"] = seats
	parliament["total_seats"] = 100
	var ruling_party := str(parliament.get("ruling_party", "social_democrats"))
	if not seats.has(ruling_party):
		ruling_party = _strongest_party(support)
		parliament["ruling_party"] = ruling_party
	var coalition: Array = parliament.get("coalition", [])
	if coalition.is_empty():
		coalition = [ruling_party]
	var coalition_seats := 0
	for party_id in coalition:
		coalition_seats += int(seats.get(str(party_id), 0))
	# A minority cabinet remains vulnerable until the player negotiates a coalition or faces a confidence vote.
	parliament["coalition"] = coalition
	parliament["majority_seats"] = coalition_seats
	parliament["opposition_seats"] = maxi(0, 100 - coalition_seats)
	parliament["government_name"] = _party_name(ruling_party) + (" и коалиция" if coalition.size() > 1 else "")
	var opposition_party := _strongest_party_excluding(support, coalition)
	parliament["opposition_leader"] = opposition_party
	parliament["confidence"] = clampi(coalition_seats, 0, 100)
	state["parliament"] = parliament

static func _strongest_party(support: Dictionary) -> String:
	var best_id := "social_democrats"
	var best := -1.0
	for party_id in support.keys():
		if float(support[party_id]) > best:
			best = float(support[party_id])
			best_id = str(party_id)
	return best_id

static func _strongest_party_excluding(support: Dictionary, excluded: Array) -> String:
	var best_id := ""
	var best := -1.0
	for party_id in support.keys():
		if excluded.has(party_id):
			continue
		if float(support[party_id]) > best:
			best = float(support[party_id])
			best_id = str(party_id)
	return best_id

static func _elect_parliament(state: Dictionary) -> void:
	var factions: Dictionary = state.get("factions", {})
	var support := _calculate_party_support(factions, state.get("ideology_support", {}))
	var seat_counts: Dictionary = {}
	var total_seats := 0
	for party_id in support.keys():
		seat_counts[party_id] = roundi(float(support[party_id]))
		total_seats += int(seat_counts[party_id])
	if total_seats != 100:
		var largest_party := _strongest_party(support)
		seat_counts[largest_party] = maxi(0, int(seat_counts.get(largest_party, 0)) + 100 - total_seats)
	var winner := _strongest_party(support)
	var coalition: Array = [winner]
	var coalition_seats := int(seat_counts.get(winner, 0))
	if coalition_seats < 51:
		var partner := _strongest_party_excluding(support, coalition)
		if not partner.is_empty():
			coalition.append(partner)
			coalition_seats += int(seat_counts.get(partner, 0))
	var parliament := {
		"party_support":support,
		"seats":seat_counts,
		"total_seats":100,
		"ruling_party":winner,
		"coalition":coalition,
		"majority_seats":coalition_seats,
		"opposition_seats":maxi(0, 100 - coalition_seats),
		"last_election_turn":int(state.get("turn", 1)),
		"government_name":_party_name(winner) + (" и коалиция" if coalition.size() > 1 else ""),
		"opposition_leader":_strongest_party_excluding(support, coalition),
		"confidence":clampi(coalition_seats, 0, 100)
	}
	state["parliament"] = parliament
	state["political_leader"] = _party_name(winner)
	state["ruling_faction"] = "people" if winner in ["social_democrats", "agrarians"] else ("merchants" if winner == "liberals" else "nobility")
	_push_political_news(state, "Состоялись парламентские выборы", "Больше всего мест получила партия «%s». Правящая коалиция располагает %d из 100 мест." % [_party_name(winner), coalition_seats])

static func get_minister_candidates(portfolio: String) -> Array:
	var candidates := [
		{"id":"irina_volkova","name":"Ирина Волкова","party":"social_democrats","skill":3,"specialty":"социальная политика"},
		{"id":"pavel_smirnov","name":"Павел Смирнов","party":"social_democrats","skill":2,"specialty":"трудовые отношения"},
		{"id":"anna_morozova","name":"Анна Морозова","party":"liberals","skill":3,"specialty":"финансы и торговля"},
		{"id":"sergey_lebedev","name":"Сергей Лебедев","party":"liberals","skill":2,"specialty":"государственное управление"},
		{"id":"mikhail_orlov","name":"Михаил Орлов","party":"conservatives","skill":3,"specialty":"государственные институты"},
		{"id":"elena_belova","name":"Елена Белова","party":"conservatives","skill":2,"specialty":"внутренняя политика"},
		{"id":"viktor_sokolov","name":"Виктор Соколов","party":"nationalists","skill":3,"specialty":"безопасность"},
		{"id":"nina_egorova","name":"Нина Егорова","party":"nationalists","skill":2,"specialty":"дипломатия"},
		{"id":"alexey_ivanov","name":"Алексей Иванов","party":"agrarians","skill":3,"specialty":"региональное развитие"},
		{"id":"olga_fedorova","name":"Ольга Фёдорова","party":"agrarians","skill":2,"specialty":"продовольственная политика"}
	]
	var result: Array = []
	for candidate in candidates:
		result.append(candidate)
	return result

static func appoint_minister(state: Dictionary, portfolio: String, candidate_id: String) -> bool:
	var allowed := ["economy", "interior", "foreign", "defense"]
	if not allowed.has(portfolio):
		return false
	var candidate: Dictionary = {}
	for item in get_minister_candidates(portfolio):
		if str(item["id"]) == candidate_id:
			candidate = item
			break
	if candidate.is_empty():
		return false
	var resources: Dictionary = state.get("resources", {})
	if float(resources.get("gold", 0.0)) < 8.0:
		return false
	resources["gold"] = float(resources.get("gold", 0.0)) - 8.0
	state["resources"] = resources
	var cabinet: Dictionary = state.get("cabinet", {})
	cabinet[portfolio] = candidate.duplicate(true)
	state["cabinet"] = cabinet
	var parliament: Dictionary = state.get("parliament", {})
	var coalition: Array = parliament.get("coalition", [])
	var party_id := str(candidate.get("party", ""))
	if not coalition.has(party_id):
		var factions: Dictionary = state.get("factions", {})
		factions["people"] = float(factions.get("people", 35.0)) + 0.5
		state["factions"] = factions
		state["government_trust"] = maxi(0, int(state.get("government_trust", 50)) - 1)
	_push_political_news(state, "Назначен новый министр", "%s назначен(а) на должность %s. Квалификация: %d/3." % [str(candidate["name"]), _portfolio_name(portfolio), int(candidate["skill"])])
	return true

static func _portfolio_name(portfolio: String) -> String:
	match portfolio:
		"economy":
			return "министра экономики"
		"interior":
			return "министра внутренних дел"
		"foreign":
			return "министра иностранных дел"
		"defense":
			return "министра обороны"
	return "министра"

static func _apply_cabinet_effects(state: Dictionary) -> void:
	var cabinet: Dictionary = state.get("cabinet", {})
	var effects := {"gold":0.0,"science":0.0,"unrest_reduction":0.0,"military_quality":0.0,"trade":0.0}
	var economy: Dictionary = cabinet.get("economy", {})
	var interior: Dictionary = cabinet.get("interior", {})
	var foreign: Dictionary = cabinet.get("foreign", {})
	var defense: Dictionary = cabinet.get("defense", {})
	var economy_skill := float(economy.get("skill", 0))
	var interior_skill := float(interior.get("skill", 0))
	var foreign_skill := float(foreign.get("skill", 0))
	var defense_skill := float(defense.get("skill", 0))
	effects["gold"] += economy_skill * 0.22
	effects["trade"] += economy_skill * 0.025
	effects["unrest_reduction"] += interior_skill * 0.12
	effects["science"] += foreign_skill * 0.08
	effects["military_quality"] += defense_skill * 0.008
	state["cabinet_effects"] = effects

static func _process_political_events(state: Dictionary) -> void:
	var pending: Dictionary = state.get("pending_political_event", {})
	if not pending.is_empty():
		return
	var turn := int(state.get("turn", 1))
	if turn < 4 or turn % 18 != 0:
		return
	var events := [
		{"id":"labor_dispute","title":"Трудовой спор","description":"Профсоюзы требуют улучшить условия труда. Коалиция спорит о цене уступок.","options":[{"id":"workers","name":"Пойти на уступки • 10 золота"},{"id":"employers","name":"Поддержать предпринимателей • 5 золота"}]},
		{"id":"budget_audit","title":"Скандал с бюджетом","description":"Комиссия парламента обнаружила спорные расходы министерства. Депутаты требуют расследования.","options":[{"id":"audit","name":"Провести независимую проверку • 8 золота"},{"id":"dismiss","name":"Отправить чиновников в отставку • 4 золота"}]},
		{"id":"education_bill","title":"Закон об образовании","description":"Парламент обсуждает расширение сети школ и университетов. Партии предлагают разные источники финансирования.","options":[{"id":"schools","name":"Принять компромиссный закон • 12 золота"},{"id":"delay","name":"Отложить законопроект"}]}
	]
	var event_index := floori(float(turn) / 18.0) % events.size()
	state["pending_political_event"] = events[event_index].duplicate(true)
	_push_political_news(state, str(events[event_index]["title"]), str(events[event_index]["description"]))

static func resolve_political_event(state: Dictionary, choice: String) -> bool:
	var event: Dictionary = state.get("pending_political_event", {})
	if event.is_empty():
		return false
	var effects := {
		"workers":{"cost":10.0,"happiness":4,"trust":2,"people":3.0,"merchants":-1.0,"unrest":-4.0,"body":"Правительство пошло на уступки работникам и профсоюзам."},
		"employers":{"cost":5.0,"happiness":-2,"trust":-1,"people":-2.0,"merchants":3.0,"unrest":2.0,"body":"Кабинет поддержал предпринимателей, вызвав недовольство части работников."},
		"audit":{"cost":8.0,"happiness":1,"trust":5,"people":1.0,"merchants":0.0,"unrest":-2.0,"body":"Независимая проверка бюджета укрепила доверие к государственным учреждениям."},
		"dismiss":{"cost":4.0,"happiness":0,"trust":2,"people":0.5,"merchants":0.0,"unrest":-1.0,"body":"Несколько чиновников отправлены в отставку после парламентского скандала."},
		"schools":{"cost":12.0,"happiness":3,"trust":3,"people":2.0,"merchants":1.0,"unrest":-1.0,"science":0.8,"body":"Парламент принял компромиссную программу развития образования."},
		"delay":{"cost":0.0,"happiness":-1,"trust":-1,"people":-1.0,"merchants":0.0,"unrest":1.0,"body":"Парламент отложил обсуждение законопроекта об образовании."}
	}
	if not effects.has(choice):
		return false
	var effect: Dictionary = effects[choice]
	var resources: Dictionary = state.get("resources", {})
	if float(resources.get("gold", 0.0)) < float(effect["cost"]):
		return false
	resources["gold"] = float(resources.get("gold", 0.0)) - float(effect["cost"])
	state["resources"] = resources
	state["happiness"] = clampi(int(state.get("happiness", 55)) + int(effect["happiness"]), 0, 100)
	state["government_trust"] = clampi(int(state.get("government_trust", 50)) + int(effect["trust"]), 0, 100)
	state["national_unrest"] = clampf(float(state.get("national_unrest", 0.0)) + float(effect["unrest"]), 0.0, 100.0)
	state["science"] = float(state.get("science", 0.0)) + float(effect.get("science", 0.0))
	var factions: Dictionary = state.get("factions", {})
	factions["people"] = maxf(0.0, float(factions.get("people", 35.0)) + float(effect["people"]))
	factions["merchants"] = maxf(0.0, float(factions.get("merchants", 30.0)) + float(effect["merchants"]))
	state["factions"] = factions
	state["pending_political_event"] = {}
	_push_political_news(state, "Парламент принял решение", str(effect["body"]))
	return true
