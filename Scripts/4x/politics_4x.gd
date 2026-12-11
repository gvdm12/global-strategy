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
	state["law_modifiers"] = {
		"gold":gold_modifier,"science":science_modifier,"food":food_modifier,
		"defense":defense_modifier,"social":social_modifier,
		"tax_efficiency":tax_efficiency_modifier,"production":production_modifier,
		"population_growth":population_growth_modifier,"happiness":happiness_modifier,
		"unrest_reduction":unrest_reduction,"trade":trade_modifier,"recurring_cost":recurring_cost,
		"military_quality":military_quality_modifier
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
	if crisis.is_empty():
		var ruling_support := float(factions.get(ruling, 0.0))
		if ruling_support < 18.0 or trust < 18.0 or (happiness < 18.0 and unrest > 70.0):
			var reason := "потеря поддержки правящей коалиции"
			if trust < 18.0:
				reason = "кризис доверия к правительству"
			elif happiness < 18.0 and unrest > 70.0:
				reason = "массовое общественное недовольство"
			crisis = {"reason":reason,"months_left":3,"triggered_turn":int(state.get("turn", 1))}
			state["political_crisis"] = crisis
			_push_political_news(state, "Начался политический кризис", "В стране возник кризис: %s. Правительству необходимо договориться с фракциями или провести досрочные выборы." % reason)
	else:
		var months_left := int(crisis.get("months_left", 3)) - 1
		crisis["months_left"] = months_left
		if months_left <= 0:
			var strongest := _strongest_faction(factions)
			state["ruling_faction"] = strongest
			state["political_leader"] = _faction_leader_title(strongest)
			state["government_form"] = _government_for_faction(strongest)
			state["government_change_cooldown"] = 6
			state["government_trust"] = maxi(0, int(state.get("government_trust", 50)) - 5)
			state["stability"] = maxi(-3, int(state.get("stability", 0)) - 1)
			state["political_crisis"] = {}
			_push_political_news(state, "Правительство потеряло власть", "После затяжного политического кризиса сформировано новое правительство: %s." % str(state.get("political_leader", "Новый кабинет")))
		else:
			state["political_crisis"] = crisis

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
	state["political_leader"] = _faction_leader_title(winner)
	if previous != winner:
		state["government_trust"] = mini(100, int(state.get("government_trust", 50)) + 3)
		_push_political_news(state, headline, "По итогам голосования большинство получила фракция «%s». Сформирован новый кабинет." % _faction_leader_title(winner))
	else:
		_push_political_news(state, headline, "Правящая коалиция сохранила большинство. Кабинет продолжит работу.")

static func resolve_political_crisis(state: Dictionary, action: String) -> bool:
	var crisis: Dictionary = state.get("political_crisis", {})
	if crisis.is_empty():
		return false
	var costs := {"coalition":12.0,"reforms":18.0,"early_election":5.0}
	if not costs.has(action):
		return false
	var resources: Dictionary = state.get("resources", {})
	var cost := float(costs[action])
	if float(resources.get("gold", 0.0)) < cost:
		return false
	resources["gold"] = float(resources.get("gold", 0.0)) - cost
	state["resources"] = resources
	match action:
		"coalition":
			var factions: Dictionary = state.get("factions", {})
			var strongest := _strongest_faction(factions)
			state["ruling_faction"] = strongest
			state["political_leader"] = _faction_leader_title(strongest)
			state["government_trust"] = mini(100, int(state.get("government_trust", 50)) + 8)
			state["stability"] = clampi(int(state.get("stability", 0)) + 1, -3, 3)
			_push_political_news(state, "Сформировано коалиционное правительство", "Фракции договорились о совместной программе и распределении ответственности.")
		"reforms":
			state["ruling_faction"] = "people"
			state["political_leader"] = _faction_leader_title("people")
			state["government_form"] = "parliamentary"
			state["government_change_cooldown"] = 6
			state["government_trust"] = mini(100, int(state.get("government_trust", 50)) + 10)
			state["happiness"] = mini(100, int(state.get("happiness", 55)) + 6)
			state["stability"] = clampi(int(state.get("stability", 0)) + 1, -3, 3)
			_push_political_news(state, "Правительство объявило пакет реформ", "Реформы расширили общественное представительство и восстановили часть доверия.")
		"early_election":
			_hold_election(state, "Проведены досрочные выборы")
			state["months_to_election"] = 48
	state["political_crisis"] = {}
	return true

static func _push_political_news(state: Dictionary, headline: String, body: String) -> void:
	var news: Array = state.get("world_news", [])
	news.push_front({"turn":int(state.get("turn", 1)),"year":int(state.get("year", 1936)),"month":int(state.get("month", 1)),"category":"politics","headline":headline,"body":body})
	state["world_news"] = news.slice(0, 60)
