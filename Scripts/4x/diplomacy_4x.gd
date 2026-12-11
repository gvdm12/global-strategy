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
		relations[index] = relation
	state["relations"] = relations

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
				relation["trust"] = mini(100, trust + 8)
			"non_aggression":
				if status == "war" or bool(relation.get("non_aggression", false)) or trust < 35:
					return false
				relation["non_aggression"] = true
				relation["trust"] = mini(100, trust + 4)
			"guarantee":
				if status == "war" or bool(relation.get("guaranteed", false)) or trust < 50:
					return false
				relation["guaranteed"] = true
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
				relation["war_started_turn"] = int(state.get("turn", 1))
				relation["war_score"] = 0
				relation["peace_offer"] = false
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
				relation["peace_offer"] = false
				relation["peace_terms"] = {"territories_transferred": occupied_count, "accepted_turn": int(state.get("turn", 1))}
				relation["trust"] = maxi(0, trust - 5)
				state["last_war_report"] = "Мирный договор заключён. Аннексировано оккупированных провинций: %d." % occupied_count
			_:
				return false
		relations[index] = relation
		state["relations"] = relations
		return true
	return false
