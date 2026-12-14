extends RefCounted
class_name Diplomacy4X

static func process_month(state: Dictionary, _data: Dictionary) -> void:
	var relations: Array = state.get("relations", [])
	for index in range(relations.size()):
		if typeof(relations[index]) != TYPE_DICTIONARY:
			continue
		var relation: Dictionary = relations[index]
		var status := str(relation.get("status", "peace"))
		var trust_delta := 1
		if status == "alliance":
			trust_delta = 2
		if status == "war":
			trust_delta = -2
		if bool(relation.get("trade", false)):
			trust_delta += 1
			relation["trade_income"] = maxf(0.5, float(relation.get("trade_income", 1.0)))
		relation["trust"] = clampi(int(relation.get("trust", 50)) + trust_delta, 0, 100)
		relation["relation"] = int(relation["trust"])
		relations[index] = relation
	state["relations"] = relations
	process_tensions(state)

static func act(state: Dictionary, target_id: String, action: String) -> bool:
	var relations: Array = state.get("relations", [])
	for index in range(relations.size()):
		if typeof(relations[index]) != TYPE_DICTIONARY:
			continue
		var relation: Dictionary = relations[index]
		if str(relation.get("id", "")) != target_id:
			continue
		var status := str(relation.get("status", "peace"))
		var trust := int(relation.get("trust", 50))
		var resources: Dictionary = state.get("resources", {})
		match action:
			"trade":
				if status == "war" or bool(relation.get("trade", false)) or trust < 25:
					return false
				relation["trade"] = true
				relation["trade_volume"] = maxf(1.0, float(relation.get("power", 40.0)) * 0.035)
				relation["trade_income"] = relation["trade_volume"] * 0.7
				relation["trust"] = mini(100, trust + 5)
			"alliance":
				if trust < 65 or status != "peace" or not bool(relation.get("non_aggression", false)):
					return false
				relation["status"] = "alliance"
				relation["alliance"] = true
				relation["trust"] = mini(100, trust + 8)
				relation["relation"] = int(relation["trust"])
			"non_aggression":
				if status == "war" or bool(relation.get("non_aggression", false)) or trust < 35:
					return false
				relation["non_aggression"] = true
				relation["trust"] = mini(100, trust + 4)
			"guarantee":
				if status == "war" or bool(relation.get("guaranteed", false)) or trust < 50:
					return false
				relation["guaranteed"] = true
				relation["guarantee_from"] = str(state.get("player_id", ""))
				relation["trust"] = mini(100, trust + 3)
			"access":
				if status == "war" or bool(relation.get("military_access", false)) or trust < 55:
					return false
				relation["military_access"] = true
				relation["trust"] = mini(100, trust + 2)
			"aid":
				var aid_cost := 8.0
				if float(resources.get("gold", 0.0)) < aid_cost or status == "war":
					return false
				resources["gold"] = float(resources.get("gold", 0.0)) - aid_cost
				state["resources"] = resources
				relation["trust"] = mini(100, trust + 10)
				relation["aid_received"] = float(relation.get("aid_received", 0.0)) + aid_cost
			"war":
				if status == "war" or status == "alliance":
					return false
				relation["status"] = "war"
				relation["war_initiated_by"] = "player"
				relation["alliance"] = false
				relation["war_started_turn"] = int(state.get("turn", 1))
				relation["war_score"] = 0
				relation["peace_offer"] = {}
				relation["trade"] = false
				relation["trade_income"] = 0.0
				relation["trust"] = maxi(0, trust - 35)
				state["stability"] = maxi(-3, int(state.get("stability", 0)) - 1)
				var coalitions: Array = state.get("war_coalitions", [])
				var attackers: Array[String] = [str(state.get("player_id", ""))]
				var defenders: Array[String] = [target_id]
				for ally_value in relations:
					if typeof(ally_value) != TYPE_DICTIONARY:
						continue
					var ally: Dictionary = ally_value
					var ally_id := str(ally.get("id", ""))
					if str(ally.get("status", "peace")) == "alliance" and not ally_id.is_empty() and ally_id != target_id:
						ally["joined_war_target"] = target_id
						ally["joined_war_side"] = "attacker"
						attackers.append(ally_id)
				relations[index] = relation
				state["relations"] = relations
				coalitions.append({"target":target_id,"attackers":attackers,"defenders":defenders,"started_turn":int(state.get("turn", 1))})
				state["war_coalitions"] = coalitions
				state["last_war_report"] = "Объявлена война государству %s. Началась мобилизация." % str(relation.get("name", target_id))
			"peace":
				if status != "war":
					return false
				var occupied_count := 0
				var provinces: Array = state.get("provinces", [])
				for province_index in range(provinces.size()):
					if typeof(provinces[province_index]) != TYPE_DICTIONARY:
						continue
					var province: Dictionary = provinces[province_index]
					if str(province.get("owner", "")) == target_id and str(province.get("occupied_by", "")) == str(state.get("player_id", "")):
						province["owner"] = str(state.get("player_id", ""))
						province["occupied_by"] = ""
						province["garrison"] = maxf(20.0, float(province.get("garrison", 25.0)))
						provinces[province_index] = province
						occupied_count += 1
				state["provinces"] = provinces
				for ally_index in range(relations.size()):
					if typeof(relations[ally_index]) == TYPE_DICTIONARY and str(relations[ally_index].get("joined_war_target", "")) == target_id:
						relations[ally_index].erase("joined_war_target")
						relations[ally_index].erase("joined_war_side")
				state["relations"] = relations
				relation["status"] = "peace"
				relation.erase("war_initiated_by")
				relation["alliance"] = false
				relation["peace_offer"] = false
				relation["peace_terms"] = {"territories_transferred": occupied_count, "accepted_turn": int(state.get("turn", 1))}
				relation["trust"] = maxi(0, trust - 5)
				relation["relation"] = int(relation["trust"])
				state["last_war_report"] = "Мирный договор заключён. Аннексировано оккупированных провинций: %d." % occupied_count
			_:
				return false
		relations[index] = relation
		state["relations"] = relations
		return true
	return false


# Relationship, grievance and negotiated-peace layer.
static func _add_news(state: Dictionary, headline: String, body: String, category: String = "diplomacy") -> void:
	var news: Array = state.get("world_news", [])
	news.push_front({
		"turn": int(state.get("turn", 1)),
		"year": int(state.get("year", 1936)),
		"month": int(state.get("month", 1)),
		"category": category,
		"headline": headline,
		"body": body
	})
	while news.size() > 60:
		news.pop_back()
	state["world_news"] = news

static func process_tensions(state: Dictionary) -> void:
	var relations: Array = state.get("relations", [])
	var provinces: Array = state.get("provinces", [])
	var armies: Array = state.get("armies", [])
	var player_id := str(state.get("player_id", ""))
	for relation_index in range(relations.size()):
		if typeof(relations[relation_index]) != TYPE_DICTIONARY:
			continue
		var relation: Dictionary = relations[relation_index]
		var target_id := str(relation.get("id", ""))
		var tension := int(relation.get("tension", 0))
		var border_pressure := 0
		if str(relation.get("status", "peace")) != "war":
			for army_value in armies:
				if typeof(army_value) != TYPE_DICTIONARY:
					continue
				var army: Dictionary = army_value
				if str(army.get("owner", "")) != player_id:
					continue
				var location := str(army.get("location", ""))
				for neighbor_id in Military4X.ADJACENCY.get(location, []):
					for province_value in provinces:
						if typeof(province_value) == TYPE_DICTIONARY and str(province_value.get("id", "")) == str(neighbor_id) and str(province_value.get("owner", "")) == target_id:
							border_pressure += 1
							break
			var pressure_delta := mini(8, border_pressure * 2)
			if pressure_delta > 0:
				tension = mini(100, tension + pressure_delta)
			else:
				tension = maxi(0, tension - 2)
			if bool(relation.get("rivalry", false)):
				tension = mini(100, tension + 1)
			if bool(relation.get("military_aid_active", false)):
				tension = mini(100, tension + 2)
		relation["border_pressure"] = border_pressure
		relation["tension"] = tension
		relation["war_risk"] = tension >= 75 and str(relation.get("status", "peace")) != "war"
		relations[relation_index] = relation
	state["relations"] = relations

static func improve_relations(state: Dictionary, target_id: String) -> bool:
	var relations: Array = state.get("relations", [])
	for index in range(relations.size()):
		if typeof(relations[index]) != TYPE_DICTIONARY or str(relations[index].get("id", "")) != target_id:
			continue
		var relation: Dictionary = relations[index]
		if str(relation.get("status", "peace")) == "war":
			return false
		var resources: Dictionary = state.get("resources", {})
		if float(resources.get("gold", 0.0)) < 5.0:
			return false
		resources["gold"] = float(resources.get("gold", 0.0)) - 5.0
		state["resources"] = resources
		relation["trust"] = mini(100, int(relation.get("trust", 50)) + 12)
		relation["tension"] = maxi(0, int(relation.get("tension", 0)) - 10)
		relation["last_diplomatic_action"] = "improve_relations"
		relations[index] = relation
		state["relations"] = relations
		_add_news(state, "Дипломатическое сближение", "Отношения с государством %s улучшились после дипломатической миссии." % str(relation.get("name", target_id)))
		return true
	return false

static func insult(state: Dictionary, target_id: String) -> bool:
	var relations: Array = state.get("relations", [])
	for index in range(relations.size()):
		if typeof(relations[index]) != TYPE_DICTIONARY or str(relations[index].get("id", "")) != target_id:
			continue
		var relation: Dictionary = relations[index]
		if str(relation.get("status", "peace")) == "war":
			return false
		relation["trust"] = maxi(0, int(relation.get("trust", 50)) - 18)
		relation["tension"] = mini(100, int(relation.get("tension", 0)) + 22)
		relation["last_diplomatic_action"] = "insult"
		relation["last_insult_turn"] = int(state.get("turn", 1))
		relations[index] = relation
		state["relations"] = relations
		_add_news(state, "Дипломатический скандал", "Официальное оскорбление в адрес государства %s вызвало резкое ухудшение отношений." % str(relation.get("name", target_id)))
		return true
	return false

static func declare_rivalry(state: Dictionary, target_id: String) -> bool:
	var relations: Array = state.get("relations", [])
	for index in range(relations.size()):
		if typeof(relations[index]) != TYPE_DICTIONARY or str(relations[index].get("id", "")) != target_id:
			continue
		var relation: Dictionary = relations[index]
		if str(relation.get("status", "peace")) == "war" or bool(relation.get("rivalry", false)):
			return false
		relation["rivalry"] = true
		relation["trust"] = maxi(0, int(relation.get("trust", 50)) - 12)
		relation["tension"] = mini(100, int(relation.get("tension", 0)) + 20)
		relations[index] = relation
		state["relations"] = relations
		_add_news(state, "Объявлено соперничество", "Государство %s объявлено стратегическим соперником." % str(relation.get("name", target_id)))
		return true
	return false

static func file_territorial_claim(state: Dictionary, target_id: String, province_id: String) -> bool:
	if int(state.get("diplomacy_points", 0)) < 1:
		return false
	var target_province: Dictionary = {}
	for province_value in state.get("provinces", []):
		if typeof(province_value) == TYPE_DICTIONARY and str(province_value.get("id", "")) == province_id:
			target_province = province_value
			break
	if target_province.is_empty() or str(target_province.get("owner", "")) != target_id:
		return false
	var relations: Array = state.get("relations", [])
	for index in range(relations.size()):
		if typeof(relations[index]) != TYPE_DICTIONARY or str(relations[index].get("id", "")) != target_id:
			continue
		var relation: Dictionary = relations[index]
		var claims: Array = relation.get("claims", [])
		if claims.has(province_id) or str(relation.get("status", "peace")) == "war":
			return false
		claims.append(province_id)
		relation["claims"] = claims
		state["diplomacy_points"] = int(state.get("diplomacy_points", 0)) - 1
		relation["trust"] = maxi(0, int(relation.get("trust", 50)) - 5)
		relation["tension"] = mini(100, int(relation.get("tension", 0)) + 12)
		relations[index] = relation
		state["relations"] = relations
		var claim_province_name := ScenarioNames.province_name(province_id, str(target_province.get("name", province_id)), str(state.get("scenario_id", "")))
		var claim_country_name := ScenarioNames.country_name(target_id, str(relation.get("name", target_id)), str(state.get("scenario_id", "")))
		_add_news(state, "Заявлена территориальная претензия", "Правительство заявило претензию на провинцию %s, принадлежащую государству %s." % [claim_province_name, claim_country_name])
		return true
	return false

static func offer_peace(state: Dictionary, target_id: String, province_ids: Array = [], reparations: float = 0.0, settlement: String = "annexation") -> bool:
	if int(state.get("diplomacy_points", 0)) < 2:
		return false
	var relations: Array = state.get("relations", [])
	for index in range(relations.size()):
		if typeof(relations[index]) != TYPE_DICTIONARY or str(relations[index].get("id", "")) != target_id:
			continue
		var relation: Dictionary = relations[index]
		var existing_offer: Variant = relation.get("peace_offer", {})
		if str(relation.get("status", "peace")) != "war" or (typeof(existing_offer) == TYPE_DICTIONARY and not existing_offer.is_empty()):
			return false
		if not ["annexation", "vassal", "contribution"].has(settlement):
			return false
		var validated_ids: Array[String] = []
		for province_id_value in province_ids:
			var province_id := str(province_id_value)
			for province_value in state.get("provinces", []):
				if typeof(province_value) == TYPE_DICTIONARY and str(province_value.get("id", "")) == province_id and str(province_value.get("owner", "")) == target_id and str(province_value.get("occupied_by", "")) == str(state.get("player_id", "")):
					validated_ids.append(province_id)
					break
		var requested_reparations := clampf(reparations, 0.0, 25.0)
		state["diplomacy_points"] = int(state.get("diplomacy_points", 0)) - 2
		relation["peace_offer"] = {
			"from": str(state.get("player_id", "")),
			"province_ids": validated_ids,
			"reparations": requested_reparations,
			"settlement": settlement,
			"offered_turn": int(state.get("turn", 1))
		}
		relations[index] = relation
		state["relations"] = relations
		_add_news(state, "Предложение о мире", "Государству %s направлено предложение о прекращении войны." % str(relation.get("name", target_id)))
		return true
	return false

static func respond_to_peace(state: Dictionary, target_id: String, accept: bool) -> bool:
	var relations: Array = state.get("relations", [])
	for index in range(relations.size()):
		if typeof(relations[index]) != TYPE_DICTIONARY or str(relations[index].get("id", "")) != target_id:
			continue
		var relation: Dictionary = relations[index]
		var offer_value: Variant = relation.get("peace_offer", {})
		var offer: Dictionary = offer_value if typeof(offer_value) == TYPE_DICTIONARY else {}
		if offer.is_empty() or str(offer.get("from", "")) == str(state.get("player_id", "")):
			return false
		if not accept:
			relation["peace_offer"] = {}
			relation["tension"] = mini(100, int(relation.get("tension", 0)) + 8)
			relations[index] = relation
			state["relations"] = relations
			_add_news(state, "Мирные переговоры сорваны", "Предложение о мире от государства %s отклонено." % str(relation.get("name", target_id)))
			return true
		var provinces: Array = state.get("provinces", [])
		var transferred := 0
		for province_index in range(provinces.size()):
			if typeof(provinces[province_index]) != TYPE_DICTIONARY:
				continue
			var province: Dictionary = provinces[province_index]
			if str(province.get("id", "")) in offer.get("province_ids", []) and str(province.get("owner", "")) == target_id and str(province.get("occupied_by", "")) == str(state.get("player_id", "")):
				province["owner"] = str(state.get("player_id", ""))
				province["occupied_by"] = ""
				provinces[province_index] = province
				transferred += 1
		state["provinces"] = provinces
		var resources: Dictionary = state.get("resources", {})
		resources["gold"] = float(resources.get("gold", 0.0)) + float(offer.get("reparations", 0.0))
		state["resources"] = resources
		relation["status"] = "peace"
		relation["peace_offer"] = {}
		relation["trust"] = maxi(0, int(relation.get("trust", 50)) - 3)
		relation["tension"] = maxi(0, int(relation.get("tension", 0)) - 25)
		relations[index] = relation
		state["relations"] = relations
		_add_news(state, "Мирный договор подписан", "Война с государством %s завершена. Передано провинций: %d." % [str(relation.get("name", target_id)), transferred])
		return true
	return false
