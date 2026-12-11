extends RefCounted
class_name Social4X

# Monthly population and civil stability simulation for player-owned provinces.
static func process_month(state: Dictionary, _data: Dictionary) -> void:
	var player_id := str(state.get("player_id", ""))
	var provinces: Array = state.get("provinces", [])
	var resources: Dictionary = state.get("resources", {})
	var food_stock := float(resources.get("food", 0.0))
	var tax_rate := float(state.get("tax_rate", 15.0))
	var healthcare := float(state.get("healthcare_budget", 7.0))
	var education := float(state.get("education_budget", 8.0))
	var social_budget := float(state.get("social_budget", 4.0))
	var national_happiness := float(state.get("happiness", 55.0))
	var active_laws: Array = state.get("active_laws", [])
	var law_modifiers: Dictionary = state.get("law_modifiers", {})
	var total_population := 0.0
	var weighted_happiness := 0.0
	var weighted_unrest := 0.0
	var protests := 0
	var riots := 0
	var rebel_provinces := 0
	var newly_independent: Array = []
	var news: Array = state.get("world_news", [])

	for index in range(provinces.size()):
		if typeof(provinces[index]) != TYPE_DICTIONARY:
			continue
		var province: Dictionary = provinces[index]
		if str(province.get("owner", "")) != player_id:
			continue
		var population := maxf(0.05, float(province.get("population", 1.0)))
		var happiness := clampf(float(province.get("happiness", national_happiness)), 0.0, 100.0)
		var unrest := clampf(float(province.get("unrest", 100.0 - happiness)), 0.0, 100.0)
		var growth_rate := 0.00065
		growth_rate += clampf((happiness - 50.0) / 10000.0, -0.003, 0.003)
		growth_rate += clampf((healthcare - 7.0) / 10000.0, -0.0015, 0.0015)
		growth_rate += clampf((education - 8.0) / 18000.0, -0.001, 0.001)
		if food_stock < maxf(1.0, float(state.get("population", 1.0)) * 0.35):
			growth_rate -= 0.004
		growth_rate += float(law_modifiers.get("population_growth", 0.0))
		if active_laws.has("public_health"):
			growth_rate += 0.0002
		growth_rate = clampf(growth_rate, -0.006, 0.0035)
		population = maxf(0.05, population * (1.0 + growth_rate))

		var happiness_delta := 0.0
		happiness_delta += clampf((20.0 - tax_rate) * 0.12, -1.5, 1.5)
		happiness_delta += clampf((social_budget - 4.0) * 0.10, -0.8, 0.8)
		happiness_delta += clampf((healthcare - 7.0) * 0.07, -0.6, 0.6)
		if food_stock < maxf(1.0, population * 0.35):
			happiness_delta -= 3.0
		elif food_stock > population * 2.0:
			happiness_delta += 0.6
		if tax_rate >= 28.0:
			happiness_delta -= 0.8
		if int(state.get("stability", 0)) < 0:
			happiness_delta -= 0.5
		if active_laws.has("censorship"):
			happiness_delta -= 0.25
		if active_laws.has("welfare_program") or active_laws.has("welfare"):
			happiness_delta += 0.45
		if active_laws.has("local_autonomy"):
			happiness_delta += 0.25
		happiness_delta += float(law_modifiers.get("happiness", 0.0))
		happiness = clampf(happiness + happiness_delta, 0.0, 100.0)
		unrest = clampf(unrest + (50.0 - happiness) * 0.055 + (tax_rate - 20.0) * 0.025 - float(law_modifiers.get("unrest_reduction", 0.0)), 0.0, 100.0)
		unrest = clampf(unrest - maxf(0.0, social_budget - 4.0) * 0.06, 0.0, 100.0)

		var protest_state := str(province.get("civil_unrest_state", "calm"))
		var next_state := "calm"
		if unrest >= 80.0:
			next_state = "rebellion"
		elif unrest >= 65.0:
			next_state = "riot"
		elif unrest >= 50.0:
			next_state = "protest"
		if next_state != protest_state:
			if next_state == "protest":
				news.push_front(_news(state, "Массовые протесты", "В провинции %s начались массовые протесты из-за недовольства населения." % str(province.get("name", province.get("id", ""))), "society"))
			elif next_state == "riot":
				news.push_front(_news(state, "Беспорядки", "В провинции %s вспыхнули беспорядки. Правительству необходимо принять меры." % str(province.get("name", province.get("id", ""))), "society"))
			elif next_state == "rebellion":
				news.push_front(_news(state, "Восстание", "В провинции %s сформировалось организованное повстанческое движение." % str(province.get("name", province.get("id", ""))), "society"))
			elif next_state == "calm" and protest_state != "calm":
				news.push_front(_news(state, "Порядок восстановлен", "Напряжённость в провинции %s снизилась." % str(province.get("name", province.get("id", ""))), "society"))
		province["population"] = population
		province["population_growth_rate"] = growth_rate
		province["happiness"] = happiness
		province["unrest"] = unrest
		province["civil_unrest_state"] = next_state
		province["rebellion_months"] = int(province.get("rebellion_months", 0)) + 1 if next_state == "rebellion" else 0
		if next_state == "protest":
			protests += 1
		elif next_state == "riot":
			riots += 1
		elif next_state == "rebellion":
			rebel_provinces += 1

		# A sustained revolt may create a local breakaway polity. This is deliberately
		# limited to one province at a time and records the new state for the world UI.
		if int(province.get("rebellion_months", 0)) >= 6 and unrest >= 92.0:
			var new_id := "REV_" + str(province.get("id", index))
			var emergent: Array = state.get("emergent_states", [])
			var already_exists := false
			for emergent_value in emergent:
				if typeof(emergent_value) == TYPE_DICTIONARY and str(emergent_value.get("id", "")) == new_id:
					already_exists = true
					break
			if not already_exists:
				var new_state := {
					"id": new_id,
					"name": str(province.get("rebel_name", "Республика " + str(province.get("name", "Свободная территория")))),
					"government": "provisional_republic",
					"origin_province": str(province.get("id", "")),
					"population": population,
					"created_year": int(state.get("year", 1936)),
					"created_turn": int(state.get("turn", 1))
				}
				emergent.append(new_state)
				state["emergent_states"] = emergent
				province["owner"] = new_id
				province["independence_status"] = "independent"
				province["civil_unrest_state"] = "independent"
				province["unrest"] = 20.0
				newly_independent.append(new_state["name"])
				news.push_front(_news(state, "Провозглашена независимость", "%s провозгласила независимость после продолжительного восстания." % new_state["name"], "society"))
		provinces[index] = province
		if str(province.get("owner", "")) == player_id:
			total_population += population
			weighted_happiness += happiness * population
			weighted_unrest += unrest * population

	state["provinces"] = provinces
	state["population"] = total_population
	if total_population > 0.0:
		state["happiness"] = weighted_happiness / total_population
		state["national_unrest"] = weighted_unrest / total_population
	state["active_protests"] = protests
	state["active_riots"] = riots
	state["rebel_provinces"] = rebel_provinces
	state["emergent_states"] = state.get("emergent_states", [])
	state["world_news"] = news.slice(0, 60)
	state["last_social_report"] = "Протесты: %d • Беспорядки: %d • Повстанческие провинции: %d • Новые государства: %d" % [protests, riots, rebel_provinces, newly_independent.size()]

static func _news(state: Dictionary, headline: String, body: String, category: String) -> Dictionary:
	return {
		"turn": int(state.get("turn", 1)),
		"year": int(state.get("year", 1936)),
		"month": int(state.get("month", 1)),
		"category": category,
		"headline": headline,
		"body": body
	}
