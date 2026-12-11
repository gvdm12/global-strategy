extends RefCounted
class_name Economy4X

static func process_month(state: Dictionary, data: Dictionary) -> void:
	var stability_factor := clampf(0.5 + (float(state.get("stability", 0)) + 3.0) * (0.7 / 6.0), 0.5, 1.2)
	var income := 0.0
	var food := 0.0
	var materials := 0.0
	var oil := 0.0
	var coal := 0.0
	for province_value in state.get("provinces", []):
		if typeof(province_value) != TYPE_DICTIONARY:
			continue
		var province: Dictionary = province_value
		if str(province.get("owner", "")) != str(state.get("player_id", "")):
			continue
		var modifiers := float(province.get("modifier", 0.0))
		var multiplier := maxf(0.1, 1.0 + modifiers) * stability_factor
		income += float(province.get("gold", 1.0)) * multiplier
		food += float(province.get("food", 1.0)) * multiplier
		materials += float(province.get("materials", 1.0)) * multiplier
		if str(province.get("resource", "")) == "oil":
			oil += 1.0 * multiplier
		elif str(province.get("resource", "")) == "coal":
			coal += 1.0 * multiplier
	var trade_income := 0.0
	for relation_value in state.get("relations", []):
		if typeof(relation_value) == TYPE_DICTIONARY and bool(relation_value.get("trade", false)):
			trade_income += float(relation_value.get("trade_income", 1.0))
	var upkeep := float(state.get("army_count", 0)) * 0.08 + float(state.get("building_upkeep", 0.0))
	var balance := income + trade_income - upkeep
	state["resources"]["gold"] = float(state["resources"].get("gold", 0.0)) + balance
	state["resources"]["food"] = float(state["resources"].get("food", 0.0)) + food - float(state.get("population", 1.0)) * 0.015
	state["resources"]["materials"] = float(state["resources"].get("materials", 0.0)) + materials
	state["resources"]["oil"] = float(state["resources"].get("oil", 0.0)) + oil
	state["resources"]["coal"] = float(state["resources"].get("coal", 0.0)) + coal
	state["last_economy"] = {"income": income + trade_income, "upkeep": upkeep, "balance": balance, "food": food, "materials": materials, "oil": oil, "coal": coal}
	if float(state["resources"]["gold"]) < 0.0:
		state["resources"]["gold"] = 0.0
		state["stability"] = maxi(-3, int(state.get("stability", 0)) - 1)
	if float(state["resources"]["food"]) < 0.0:
		state["resources"]["food"] = 0.0
		state["stability"] = maxi(-3, int(state.get("stability", 0)) - 1)
