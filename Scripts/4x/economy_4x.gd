extends RefCounted
class_name Economy4X

# Monthly resource model. Values are abstract game units, not historical currency.
static func process_month(state: Dictionary, _data: Dictionary) -> void:
	var resources: Dictionary = state.get("resources", {}).duplicate(true)
	var player_id := str(state.get("player_id", ""))
	var provinces: Array = state.get("provinces", [])
	var stability_factor := clampf(0.82 + float(state.get("stability", 0)) * 0.045, 0.55, 1.12)
	var tax_rate := clampf(float(state.get("tax_rate", 15.0)), 5.0, 35.0)
	var tax_efficiency := 1.0
	if state.get("active_laws", []).has("tax_reform"):
		tax_efficiency += 0.08
	if state.get("active_laws", []).has("corporate_tax"):
		tax_efficiency += 0.06
	if state.get("active_laws", []).has("local_autonomy"):
		tax_efficiency -= 0.04

	var population := 0.0
	var gross_output := {"gold":0.0,"food":0.0,"materials":0.0,"oil":0.0,"coal":0.0}
	var region_count := 0
	var industry_levels := 0.0
	var agriculture_levels := 0.0
	var development_levels := 0.0
	var building_upkeep := 0.0
	for province_value in provinces:
		if typeof(province_value) != TYPE_DICTIONARY:
			continue
		var province: Dictionary = province_value
		if str(province.get("owner", "")) != player_id:
			continue
		region_count += 1
		var local_population := maxf(0.1, float(province.get("population", 1.0)))
		population += local_population
		var modifier := float(province.get("modifier", 0.0))
		var infrastructure := float(province.get("infrastructure", 40.0)) / 100.0
		var output_factor := maxf(0.25, 1.0 + modifier) * stability_factor * (0.85 + infrastructure * 0.3)
		gross_output["gold"] += float(province.get("gold", 1.0)) * output_factor
		gross_output["food"] += float(province.get("food", 1.0)) * output_factor
		gross_output["materials"] += float(province.get("materials", 1.0)) * output_factor
		match str(province.get("resource", "none")):
			"oil":
				gross_output["oil"] += 1.0 * output_factor
			"coal":
				gross_output["coal"] += 1.0 * output_factor
		industry_levels += float(province.get("industry", 40.0))
		agriculture_levels += float(province.get("agriculture", 40.0))
		development_levels += float(province.get("development", 40.0))
		for building_value in province.get("buildings", []):
			if typeof(building_value) == TYPE_DICTIONARY:
				building_upkeep += float(building_value.get("upkeep", 0.0))

	if region_count == 0:
		region_count = 1
	var tax_income := population * tax_rate * 0.12 * tax_efficiency
	var industrial_income := industry_levels / float(region_count) * 0.035 * float(region_count)
	var trade_income := 0.0
	var import_food := 0.0
	var import_materials := 0.0
	var trade_cost := 0.0
	var relations: Array = state.get("relations", [])
	for relation_value in relations:
		if typeof(relation_value) != TYPE_DICTIONARY:
			continue
		var relation: Dictionary = relation_value
		if not bool(relation.get("trade", false)):
			continue
		var volume := maxf(0.0, float(relation.get("trade_volume", relation.get("trade_income", 1.0))))
		var tariff := clampf(float(relation.get("tariff_percent", 5.0)) / 100.0, 0.0, 0.35)
		trade_income += volume * (0.65 + tariff)
		import_food += maxf(0.0, float(relation.get("food_import", 0.15)))
		import_materials += maxf(0.0, float(relation.get("materials_import", 0.1)))
		trade_cost += volume * 0.45

	var consumption_rate := 0.34
	if state.get("active_laws", []).has("food_rationing"):
		consumption_rate -= 0.06
	var food_consumption := population * consumption_rate
	var army_count := 0
	for army_value in state.get("armies", []):
		if typeof(army_value) == TYPE_DICTIONARY and str(army_value.get("owner", player_id)) == player_id:
			army_count += 1
	var army_upkeep := float(army_count) * 0.9
	var administration := float(region_count) * 0.22
	var education := float(state.get("education_budget", 8.0))
	var healthcare := float(state.get("healthcare_budget", 7.0))
	var infrastructure_cost := float(state.get("infrastructure_budget", 6.0))
	var defense := float(state.get("defense_budget", 8.0))
	var social := float(state.get("social_budget", 4.0))
	var total_income := tax_income + industrial_income + gross_output["gold"] + trade_income
	var total_expenses := administration + education + healthcare + infrastructure_cost + defense + social + army_upkeep + building_upkeep + trade_cost
	var law_modifiers: Dictionary = state.get("law_modifiers", {})
	total_income += float(law_modifiers.get("gold", 0.0))
	food_consumption = maxf(0.0, food_consumption - float(law_modifiers.get("food", 0.0)))
	defense += float(law_modifiers.get("defense", 0.0))
	social += float(law_modifiers.get("social", 0.0))
	total_expenses = administration + education + healthcare + infrastructure_cost + defense + social + army_upkeep + building_upkeep + trade_cost
	var balance := total_income - total_expenses

	resources["gold"] = maxf(0.0, float(resources.get("gold", 0.0)) + balance)
	resources["food"] = maxf(0.0, float(resources.get("food", 0.0)) + gross_output["food"] + import_food - food_consumption)
	resources["materials"] = maxf(0.0, float(resources.get("materials", 0.0)) + gross_output["materials"] + import_materials - float(state.get("materials_consumption", 0.6)))
	resources["oil"] = maxf(0.0, float(resources.get("oil", 0.0)) + gross_output["oil"] - float(state.get("oil_consumption", 0.35)))
	resources["coal"] = maxf(0.0, float(resources.get("coal", 0.0)) + gross_output["coal"] - float(state.get("coal_consumption", 0.25)))
	state["resources"] = resources
	state["population"] = population
	state["last_economy"] = {
		"income":total_income,"tax_income":tax_income,"industrial_income":industrial_income,
		"trade_income":trade_income,"upkeep":total_expenses,"balance":balance,
		"food_produced":gross_output["food"],"food_consumed":food_consumption,
		"materials_produced":gross_output["materials"],"oil_produced":gross_output["oil"],
		"coal_produced":gross_output["coal"],"army_upkeep":army_upkeep,
		"administration":administration,"education":education,"healthcare":healthcare,
		"infrastructure":infrastructure_cost,"defense":defense,"social":social,
		"building_upkeep":building_upkeep,"trade_cost":trade_cost,
		"population":population,"regions":region_count
	}
	var food_stock := float(resources.get("food", 0.0))
	if food_stock < 1.0:
		state["stability"] = maxi(-3, int(state.get("stability", 0)) - 1)
		state["happiness"] = maxi(0, int(state.get("happiness", 50)) - 4)
		state["last_economy"]["shortage"] = "Продовольственный кризис"
	elif food_stock > population * 3.0:
		state["happiness"] = mini(100, int(state.get("happiness", 50)) + 1)
	if balance < -8.0:
		state["stability"] = maxi(-3, int(state.get("stability", 0)) - 1)
		state["government_trust"] = maxi(0, int(state.get("government_trust", 50)) - 2)
	elif balance > 8.0:
		state["government_trust"] = mini(100, int(state.get("government_trust", 50)) + 1)

static func set_tax_rate(state: Dictionary, value: float) -> bool:
	state["tax_rate"] = clampf(value, 5.0, 35.0)
	return true

static func set_budget(state: Dictionary, category: String, value: float) -> bool:
	if not ["education", "healthcare", "infrastructure", "defense", "social"].has(category):
		return false
	state[category + "_budget"] = clampf(value, 0.0, 30.0)
	return true
