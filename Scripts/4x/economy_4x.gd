extends RefCounted
class_name Economy4X

const BUILDING_CATALOG := {
	"farm":{"name":"Агрокомплекс","gold":22.0,"materials":8.0,"months":2,"upkeep":0.4},
	"factory":{"name":"Промышленный завод","gold":35.0,"materials":18.0,"months":3,"upkeep":0.8},
	"road":{"name":"Дорожная сеть","gold":18.0,"materials":10.0,"months":2,"upkeep":0.3},
	"railway":{"name":"Железнодорожный узел","gold":32.0,"materials":20.0,"months":3,"upkeep":0.6},
	"port":{"name":"Морской порт","gold":38.0,"materials":24.0,"months":4,"upkeep":0.9},
	"market":{"name":"Рынок","gold":28.0,"materials":12.0,"months":2,"upkeep":0.55},
	"university":{"name":"Университет","gold":30.0,"materials":15.0,"months":3,"upkeep":0.7},
	"fortification":{"name":"Укрепления","gold":26.0,"materials":18.0,"months":3,"upkeep":0.5},
	"barracks":{"name":"Казармы","gold":24.0,"materials":16.0,"months":2,"upkeep":0.6},
	"military_base":{"name":"Военная база","gold":48.0,"materials":32.0,"months":4,"upkeep":1.4},
	"housing":{"name":"Жилой комплекс","gold":25.0,"materials":12.0,"months":2,"upkeep":0.6},
	"school":{"name":"Школа","gold":22.0,"materials":10.0,"months":2,"upkeep":0.5},
	"hospital":{"name":"Больница","gold":28.0,"materials":14.0,"months":3,"upkeep":0.7},
	"power":{"name":"Электростанция","gold":34.0,"materials":22.0,"months":3,"upkeep":0.9},
	"research_center":{"name":"Научный центр","gold":36.0,"materials":16.0,"months":3,"upkeep":0.8}
}

static func building_catalog() -> Dictionary:
	return BUILDING_CATALOG.duplicate(true)

# Monthly resource model. Values are abstract game units, not historical currency.
static func process_month(state: Dictionary, _data: Dictionary) -> void:
	_process_construction(state)
	var resources: Dictionary = state.get("resources", {}).duplicate(true)
	var player_id := str(state.get("player_id", ""))
	var provinces: Array = state.get("provinces", [])
	var stability_factor := clampf(0.82 + float(state.get("stability", 0)) * 0.045, 0.55, 1.12)
	var inflation := clampf(float(state.get("inflation", 0.0)), 0.0, 50.0)
	var inflation_factor := clampf(1.0 - inflation * 0.004, 0.65, 1.0)
	var bankruptcy_penalty := clampf(float(state.get("bankruptcy_penalty", 0.0)), 0.0, 100.0)
	var bankruptcy_factor := clampf(1.0 - bankruptcy_penalty * 0.004, 0.65, 1.0)
	var war_exhaustion: Dictionary = state.get("war_exhaustion", {})
	var player_exhaustion := float(war_exhaustion.get(player_id, 0.0))
	var war_economy_factor := clampf(1.0 - player_exhaustion * 0.002, 0.75, 1.0)
	var tax_rate := clampf(float(state.get("tax_rate", 15.0)), 5.0, 35.0)
	var law_modifiers: Dictionary = state.get("law_modifiers", {})
	var tax_efficiency := 1.0 + float(law_modifiers.get("tax_efficiency", 0.0))
	var technology_modifiers: Dictionary = state.get("technology_modifiers", {})
	tax_efficiency += float(technology_modifiers.get("tax_efficiency", 0.0))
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
		var output_factor := maxf(0.25, 1.0 + modifier) * stability_factor * inflation_factor * bankruptcy_factor * war_economy_factor * (0.85 + infrastructure * 0.3) * (1.0 + float(technology_modifiers.get("production", 0.0)) + float(law_modifiers.get("production", 0.0)))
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
	trade_income += float(law_modifiers.get("trade", 0.0))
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
	var food_consumption := population * consumption_rate
	var army_count := 0
	for army_value in state.get("armies", []):
		if typeof(army_value) == TYPE_DICTIONARY and str(army_value.get("owner", player_id)) == player_id:
			army_count += 1
	var army_budget := clampf(float(state.get("army_budget", 6.0)), 0.0, 30.0)
	var army_upkeep := float(army_count) * 0.9 * (0.4 + army_budget / 10.0)
	var administration := float(region_count) * 0.22
	var education := float(state.get("education_budget", 8.0))
	var healthcare := float(state.get("healthcare_budget", 7.0))
	var infrastructure_cost := float(state.get("infrastructure_budget", 6.0))
	var defense := float(state.get("defense_budget", 8.0))
	var social := float(state.get("social_budget", 4.0))
	var total_income: float = tax_income + industrial_income + float(gross_output.get("gold", 0.0)) + trade_income
	var debt: float = maxf(0.0, float(state.get("debt", 0.0)))
	var debt_interest := debt * (0.01 + inflation * 0.0004)
	var total_expenses: float = administration + education + healthcare + infrastructure_cost + defense + social + army_upkeep + building_upkeep + trade_cost + debt_interest
	total_income += float(law_modifiers.get("gold", 0.0))
	food_consumption = maxf(0.0, food_consumption - float(law_modifiers.get("food", 0.0)))
	defense += float(law_modifiers.get("defense", 0.0))
	social += float(law_modifiers.get("social", 0.0))
	total_expenses = administration + education + healthcare + infrastructure_cost + defense + social + army_upkeep + building_upkeep + trade_cost + float(law_modifiers.get("recurring_cost", 0.0)) + debt_interest
	var balance: float = total_income - total_expenses
	inflation = clampf(inflation + maxf(0.0, -balance) * 0.018 + (0.08 if float(resources.get("gold", 0.0)) <= 0.0 else 0.0) - (0.05 if balance > 0.0 else 0.0), 0.0, 50.0)
	state["inflation"] = inflation
	var treasury_after_balance := float(resources.get("gold", 0.0)) + balance
	if treasury_after_balance < 0.0:
		state["debt"] = debt + absf(treasury_after_balance)
		resources["gold"] = 0.0
	else:
		var repayment := minf(debt, treasury_after_balance)
		state["debt"] = debt - repayment
		resources["gold"] = treasury_after_balance - repayment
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
		"debt_interest":debt_interest,"debt":float(state.get("debt", 0.0)),
		"inflation":inflation,"army_budget":army_budget,"war_exhaustion":player_exhaustion,"bankruptcy_penalty":bankruptcy_penalty,
		"population":population,"regions":region_count
	}
	var food_stock := float(resources.get("food", 0.0))
	if food_stock < 1.0:
		state["stability"] = maxi(-3, int(state.get("stability", 0)) - 1)
		state["happiness"] = maxi(0, int(state.get("happiness", 50)) - 4)
		state["last_economy"]["shortage"] = "Продовольственный кризис"
	elif food_stock > population * 3.0:
		state["happiness"] = mini(100, int(state.get("happiness", 50)) + 1)
	if float(state.get("debt", 0.0)) > maxf(50.0, total_income * 12.0) and float(resources.get("gold", 0.0)) <= 0.0:
		state["bankrupt"] = true
		state["bankruptcy_penalty"] = minf(100.0, float(state.get("bankruptcy_penalty", 0.0)) + 5.0)
	else:
		state["bankrupt"] = false
	if bool(state.get("bankrupt", false)):
		state["stability"] = maxi(-3, int(state.get("stability", 0)) - 1)
		state["government_trust"] = maxi(0, int(state.get("government_trust", 50)) - 2)
	if player_exhaustion >= 70.0:
		state["stability"] = maxi(-3, int(state.get("stability", 0)) - 1)
		state["happiness"] = maxi(0, int(state.get("happiness", 50)) - 1)
	if balance < -8.0:
		state["stability"] = maxi(-3, int(state.get("stability", 0)) - 1)
		state["government_trust"] = maxi(0, int(state.get("government_trust", 50)) - 2)
	elif balance > 8.0:
		state["government_trust"] = mini(100, int(state.get("government_trust", 50)) + 1)

static func set_tax_rate(state: Dictionary, value: float) -> bool:
	state["tax_rate"] = clampf(value, 5.0, 35.0)
	return true

static func set_budget(state: Dictionary, category: String, value: float) -> bool:
	if not ["education", "healthcare", "infrastructure", "defense", "social", "army"].has(category):
		return false
	state[category + "_budget"] = clampf(value, 0.0, 30.0)
	return true

static func _process_construction(state: Dictionary) -> void:
	var queue: Array = state.get("construction_queue", [])
	var remaining: Array = []
	var provinces: Array = state.get("provinces", [])
	for project_value in queue:
		if typeof(project_value) != TYPE_DICTIONARY:
			continue
		var project: Dictionary = project_value
		project["months_remaining"] = maxi(0, int(project.get("months_remaining", 1)) - 1)
		if int(project["months_remaining"]) > 0:
			remaining.append(project)
			continue
		var province_id := str(project.get("province_id", ""))
		for index in range(provinces.size()):
			if typeof(provinces[index]) != TYPE_DICTIONARY or str(provinces[index].get("id", "")) != province_id:
				continue
			var province: Dictionary = provinces[index]
			var buildings: Array = province.get("buildings", [])
			buildings.append({
				"id":str(project.get("building_id", "")),
				"name":str(project.get("name", "Объект")),
				"upkeep":float(project.get("upkeep", 0.0))
			})
			province["buildings"] = buildings
			match str(project.get("building_id", "")):
				"farm":
					province["food"] = float(province.get("food", 1.0)) + 1.5
					province["agriculture"] = mini(100, int(province.get("agriculture", 40)) + 8)
				"factory":
					province["gold"] = float(province.get("gold", 1.0)) + 1.2
					province["materials"] = float(province.get("materials", 1.0)) + 0.8
					province["industry"] = mini(100, int(province.get("industry", 40)) + 10)
				"road", "railway":
					province["infrastructure"] = mini(100, int(province.get("infrastructure", 40)) + 15)
				"port":
					province["gold"] = float(province.get("gold", 1.0)) + 1.0
					province["infrastructure"] = mini(100, int(province.get("infrastructure", 40)) + 8)
				"market":
					province["gold"] = float(province.get("gold", 1.0)) + 1.6
					province["market_level"] = mini(5, int(province.get("market_level", 0)) + 1)
					province["trade_value"] = float(province.get("trade_value", 0.0)) + 0.8
				"university":
					province["development"] = mini(100, int(province.get("development", 40)) + 12)
					state["science"] = float(state.get("science", 4.0)) + 0.5
				"fortification":
					province["fort_level"] = mini(5, int(province.get("fort_level", 0)) + 1)
				"barracks":
					province["garrison"] = minf(150.0, float(province.get("garrison", 70.0)) + 15.0)
				"military_base":
					province["military_base"] = true
					province["garrison"] = minf(180.0, float(province.get("garrison", 70.0)) + 30.0)
				"housing":
					province["population"] = float(province.get("population", 1.0)) + 0.15
					state["happiness"] = mini(100, int(state.get("happiness", 55)) + 2)
				"school":
					province["development"] = mini(100, int(province.get("development", 40)) + 8)
					state["science"] = float(state.get("science", 4.0)) + 0.25
				"hospital":
					state["happiness"] = mini(100, int(state.get("happiness", 55)) + 3)
				"power":
					province["industry"] = mini(100, int(province.get("industry", 40)) + 5)
					province["gold"] = float(province.get("gold", 1.0)) + 0.5
				"research_center":
					state["science"] = float(state.get("science", 4.0)) + 0.7
			provinces[index] = province
			var completed_province_name := ScenarioNames.province_name(province_id, str(province.get("name", province_id)), str(state.get("scenario_id", "")))
			state["last_construction_report"] = "Завершено строительство: %s — %s." % [completed_province_name, str(project.get("name", "объект"))]
			break
	state["provinces"] = provinces
	state["construction_queue"] = remaining

static func queue_construction(state: Dictionary, province_id: String, building_id: String) -> bool:
	var catalog: Dictionary = BUILDING_CATALOG
	if not catalog.has(building_id):
		return false
	var province_index := -1
	var provinces: Array = state.get("provinces", [])
	for index in range(provinces.size()):
		if typeof(provinces[index]) == TYPE_DICTIONARY and str(provinces[index].get("id", "")) == province_id and str(provinces[index].get("owner", "")) == str(state.get("player_id", "")):
			province_index = index
			break
	if province_index < 0:
		return false
	var province: Dictionary = provinces[province_index]
	var buildings: Array = province.get("buildings", [])
	var queue: Array = state.get("construction_queue", [])
	var occupied := buildings.size()
	for project_value in queue:
		if typeof(project_value) == TYPE_DICTIONARY and str(project_value.get("province_id", "")) == province_id:
			occupied += 1
	if occupied >= 4:
		return false
	var resources: Dictionary = state.get("resources", {})
	var spec: Dictionary = catalog[building_id]
	if float(resources.get("gold", 0.0)) < float(spec["gold"]) or float(resources.get("materials", 0.0)) < float(spec["materials"]):
		return false
	resources["gold"] = float(resources.get("gold", 0.0)) - float(spec["gold"])
	resources["materials"] = float(resources.get("materials", 0.0)) - float(spec["materials"])
	state["resources"] = resources
	queue.append({
		"id":int(state.get("next_project_id", 1)),
		"province_id":province_id,"building_id":building_id,
		"name":str(spec["name"]),"months_remaining":int(spec["months"]),
		"upkeep":float(spec["upkeep"])
	})
	state["next_project_id"] = int(state.get("next_project_id", 1)) + 1
	state["construction_queue"] = queue
	return true
