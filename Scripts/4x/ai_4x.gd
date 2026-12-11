extends RefCounted
class_name AI4X

static func process_month(state: Dictionary, _data: Dictionary) -> void:
	var relations: Array = state.get("relations", [])
	var turn := int(state.get("turn", 1))
	var player_power := float(state.get("military_power", 50.0))
	for index in range(relations.size()):
		if typeof(relations[index]) != TYPE_DICTIONARY:
			continue
		var relation: Dictionary = relations[index]
		var status := str(relation.get("status", "peace"))
		var personality := str(relation.get("personality", "cautious"))
		var trust := int(relation.get("trust", 50))
		var target_power := float(relation.get("power", 50.0))
		var difficulty := str(state.get("difficulty", "normal"))
		var difficulty_factor := 0.75 if difficulty == "easy" else (1.3 if difficulty == "hard" else 1.0)
		var power_ratio := target_power / maxf(1.0, player_power)
		var roll := posmod(absi(hash(str(relation.get("id", "")) + ":" + str(turn) + ":diplomacy")), 100)
		if status == "peace":
			if personality == "aggressor":
				var nation_id := str(relation.get("id", ""))
				var earliest_year := int({"DEU":1939,"ITA":1940,"SOV":1939,"JPN":1937}.get(nation_id, 1936))
				var historically_available := int(state.get("year", 1936)) >= earliest_year
				var aggression_score := (power_ratio * 35.0 + (100 - trust) * 0.45) * difficulty_factor
				if historically_available and aggression_score >= 55.0 and roll < clampi(roundi(aggression_score - 42.0), 4, 24):
					relation["status"] = "war"
					relation["last_action"] = "Объявлена война"
					relation["trust"] = maxi(0, trust - 35)
				elif trust < 35 and roll < 5:
					relation["status"] = "war"
					relation["last_action"] = "Военная эскалация"
			elif personality == "trader":
				if trust >= 48 and roll < 9:
					relation["trade"] = true
					relation["last_action"] = "Торговое соглашение предложено ИИ"
					relation["trust"] = mini(100, trust + 2)
			else:
				if power_ratio > 1.35 and roll < 3:
					relation["last_action"] = "Усилена оборонительная готовность"
				elif trust >= 70 and roll < 5:
					relation["trade"] = true
					relation["last_action"] = "Осторожное торговое предложение"
		else:
			if personality == "cautious" and trust >= 45 and roll < 4:
				relation["last_action"] = "Запрошено дипломатическое посредничество"
		relations[index] = relation
	state["relations"] = relations

	# AI armies receive a one-province order when their country is at war with the player.
	var armies: Array = state.get("armies", [])
	var player_id := str(state.get("player_id", ""))
	for army_index in range(armies.size()):
		if typeof(armies[army_index]) != TYPE_DICTIONARY:
			continue
		var army: Dictionary = armies[army_index]
		var owner := str(army.get("owner", ""))
		if owner.is_empty() or owner == player_id or not str(army.get("destination", "")).is_empty():
			continue
		var at_war := false
		for relation in relations:
			if str(relation.get("id", "")) == owner and str(relation.get("status", "peace")) == "war":
				at_war = true
				break
		if not at_war:
			continue
		var current := str(army.get("location", ""))
		for next_id in Military4X.ADJACENCY.get(current, []):
			for province_value in state.get("provinces", []):
				if typeof(province_value) != TYPE_DICTIONARY:
					continue
				var province: Dictionary = province_value
				if str(province.get("id", "")) == str(next_id) and str(province.get("owner", "")) == player_id:
					army["destination"] = str(next_id)
					army["movement_progress"] = 0
					break
			if not str(army.get("destination", "")).is_empty():
				break
		armies[army_index] = army
	state["armies"] = armies
