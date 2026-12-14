extends RefCounted
class_name Stage3Systems4X

const DIPLOMACY_SCRIPT = preload("res://Scripts/4x/diplomacy_4x.gd")

static func initialize(state: Dictionary) -> void:
	state["diplomacy_points"] = maxi(0, int(state.get("diplomacy_points", 12)))
	state["debt"] = maxf(0.0, float(state.get("debt", 0.0)))
	state["rebellions"] = state.get("rebellions", [])
	state["victory_reason"] = str(state.get("victory_reason", ""))
	state["defeat_reason"] = str(state.get("defeat_reason", ""))

static func process_month(state: Dictionary) -> void:
	var player_id := str(state.get("player_id", ""))
	var owned := 0
	var relations: Array = state.get("relations", [])
	for province_value in state.get("provinces", []):
		if typeof(province_value) != TYPE_DICTIONARY:
			continue
		var province: Dictionary = province_value
		if str(province.get("owner", "")) != player_id:
			continue
		owned += 1
	var diplomacy_gain := 1 + int(floor(float(owned) / 12.0))
	if int(state.get("stability", 0)) >= 2:
		diplomacy_gain += 1
	state["diplomacy_points"] = mini(999, int(state.get("diplomacy_points", 12)) + diplomacy_gain)

	var resources: Dictionary = state.get("resources", {})
	for relation_index in range(relations.size()):
		if typeof(relations[relation_index]) != TYPE_DICTIONARY:
			continue
		var relation: Dictionary = relations[relation_index]
		if str(relation.get("status", "")) == "vassal" and str(relation.get("vassal_of", "")) == player_id:
			var tribute := maxf(0.0, float(relation.get("monthly_tribute", 2.0)))
			resources["gold"] = float(resources.get("gold", 0.0)) + tribute
			relation["last_tribute_paid"] = tribute
			relations[relation_index] = relation
	state["resources"] = resources
	state["relations"] = relations
	_process_ai_peace_responses(state)
	_process_unrest(state)


static func _process_ai_peace_responses(state: Dictionary) -> void:
	var relations: Array = state.get("relations", [])
	var provinces: Array = state.get("provinces", [])
	var resources: Dictionary = state.get("resources", {})
	var player_id := str(state.get("player_id", ""))
	var current_turn := int(state.get("turn", 1))
	var exhaustion: Dictionary = state.get("war_exhaustion", {})
	for relation_index in range(relations.size()):
		if typeof(relations[relation_index]) != TYPE_DICTIONARY:
			continue
		var relation: Dictionary = relations[relation_index]
		var offer_value: Variant = relation.get("peace_offer", {})
		if typeof(offer_value) != TYPE_DICTIONARY:
			continue
		var offer: Dictionary = offer_value
		if offer.is_empty() or str(offer.get("from", "")) != player_id or str(relation.get("status", "peace")) != "war":
			continue
		var requested: Array = offer.get("province_ids", [])
		var settlement := str(offer.get("settlement", "annexation"))
		var war_score := float(relation.get("war_score", 0.0))
		var months_at_war := int(state.get("turn", 1)) - int(relation.get("war_started_turn", state.get("turn", 1)))
		var ai_exhaustion := float(exhaustion.get(str(relation.get("id", "")), 0.0))
		var accepted := false
		if settlement == "vassal":
			accepted = (float(state.get("military_power", 50.0)) >= float(relation.get("power", 50.0)) * 1.35 and war_score >= 25.0) or (war_score >= 55.0 and ai_exhaustion >= 45.0)
		elif settlement == "contribution":
			accepted = war_score >= 12.0 or (months_at_war >= 5 and ai_exhaustion >= 35.0)
		else:
			accepted = requested.size() <= 3 and (war_score >= 12.0 + float(requested.size()) * 8.0 or (months_at_war >= 4 + requested.size() and ai_exhaustion >= 35.0))
		if accepted:
			var transferred := 0
			if settlement == "annexation":
				for province_index in range(provinces.size()):
					if typeof(provinces[province_index]) != TYPE_DICTIONARY:
						continue
					var province: Dictionary = provinces[province_index]
					if str(province.get("id", "")) in requested and str(province.get("owner", "")) == str(relation.get("id", "")) and str(province.get("occupied_by", "")) == player_id:
						province["owner"] = player_id
						province["occupied_by"] = ""
						provinces[province_index] = province
						transferred += 1
			elif settlement == "vassal":
				relation["status"] = "vassal"
				relation["vassal_of"] = player_id
				relation["monthly_tribute"] = maxf(1.0, float(relation.get("power", 30.0)) * 0.025)
			for province_index in range(provinces.size()):
				if typeof(provinces[province_index]) != TYPE_DICTIONARY:
					continue
				var occupied_province: Dictionary = provinces[province_index]
				if str(occupied_province.get("owner", "")) == str(relation.get("id", "")) and str(occupied_province.get("occupied_by", "")) == player_id:
					occupied_province["occupied_by"] = ""
					provinces[province_index] = occupied_province
			if settlement != "vassal":
				relation["status"] = "peace"
			var requested_reparations := clampf(float(offer.get("reparations", 0.0)), 0.0, 25.0)
			var paid_reparations := minf(requested_reparations, float(relation.get("ai_treasury", 0.0)))
			relation["ai_treasury"] = maxf(0.0, float(relation.get("ai_treasury", 0.0)) - paid_reparations)
			resources["gold"] = float(resources.get("gold", 0.0)) + paid_reparations
			relation["war_score"] = 0.0
			relation["tension"] = maxi(0, int(relation.get("tension", 0)) - 20)
			_add_news(state, "Мирная конференция завершена", "Государство %s приняло условия: %s. Передано провинций: %d." % [str(relation.get("name", relation.get("id", ""))), settlement, transferred], "diplomacy")
		else:
			if current_turn - int(offer.get("offered_turn", current_turn)) < 3:
				relations[relation_index] = relation
				continue
			relation["tension"] = mini(100, int(relation.get("tension", 0)) + 6)
			_add_news(state, "Мирное предложение отклонено", "Государство %s отклонило условия конференции." % str(relation.get("name", relation.get("id", ""))), "diplomacy")
		relation["peace_offer"] = {}
		relations[relation_index] = relation
	state["relations"] = relations
	state["provinces"] = provinces
	state["resources"] = resources

static func _process_unrest(state: Dictionary) -> void:
	var provinces: Array = state.get("provinces", [])
	var armies: Array = state.get("armies", [])
	var rebellions: Array = state.get("rebellions", [])
	var player_id := str(state.get("player_id", ""))
	var tax_rate := float(state.get("tax_rate", 15.0))
	var happiness := float(state.get("happiness", 55.0))
	var stability := float(state.get("stability", 0))
	for index in range(provinces.size()):
		if typeof(provinces[index]) != TYPE_DICTIONARY:
			continue
		var province: Dictionary = provinces[index]
		if str(province.get("owner", "")) != player_id:
			continue
		var unrest := float(province.get("unrest", 100.0 - float(province.get("happiness", happiness))))
		var local_happiness := float(province.get("happiness", happiness))
		unrest += maxf(0.0, 50.0 - local_happiness) * 0.025
		unrest += maxf(0.0, tax_rate - 20.0) * 0.12
		unrest -= maxf(0.0, stability) * 0.35
		if float(state.get("resources", {}).get("food", 0.0)) < 1.0:
			unrest += 1.5
		unrest = clampf(unrest, 0.0, 100.0)
		province["unrest"] = unrest
		if unrest >= 88.0 and not bool(province.get("revolt_active", false)):
			var seed := str(province.get("id", "")) + ":" + str(state.get("turn", 1))
			var roll := posmod(absi(hash(seed)), 100)
			if roll < 14:
				province["revolt_active"] = true
				province["revolt_strength"] = 35.0 + minf(40.0, (unrest - 80.0) * 1.5)
				var rebellion_id := str(province.get("id", ""))
				rebellions.append({"province_id":rebellion_id,"started_turn":int(state.get("turn", 1)),"strength":float(province["revolt_strength"])})
				var has_rebel_army := false
				for army_value in armies:
					if typeof(army_value) == TYPE_DICTIONARY and bool(army_value.get("rebel", false)) and str(army_value.get("location", "")) == rebellion_id:
						has_rebel_army = true
						break
				if not has_rebel_army:
					armies.append({"id":int(state.get("next_army_id", 1)),"unit_id":"rebels","name":"Повстанческий отряд","owner":"REBELS","rebel":true,"strength":float(province["revolt_strength"]),"morale":65,"supplied":false,"location":rebellion_id,"destination":"","movement_progress":0})
					state["next_army_id"] = int(state.get("next_army_id", 1)) + 1
				var rebellion_province_name := ScenarioNames.province_name(rebellion_id, str(province.get("name", rebellion_id)), str(state.get("scenario_id", "")))
				_add_news(state, "Вспыхнуло восстание", "В провинции %s началось восстание. Снизьте недовольство или направьте силы для восстановления контроля." % rebellion_province_name, "politics")
		provinces[index] = province
	state["provinces"] = provinces
	state["armies"] = armies
	state["rebellions"] = rebellions

static func diplomatic_action(state: Dictionary, target_id: String, action: String) -> bool:
	var relation_index := _relation_index(state, target_id)
	if relation_index < 0:
		return false
	var relations: Array = state.get("relations", [])
	var relation: Dictionary = relations[relation_index]
	var resources: Dictionary = state.get("resources", {})
	var points := int(state.get("diplomacy_points", 0))
	var cost := 0
	match action:
		"pact", "non_aggression", "access", "free_passage", "release_vassal": cost = 2
		"trade", "guarantee", "aid": cost = 3
		"alliance": cost = 5
		"tribute": cost = 4
		"gift", "improve_relations": cost = 2
		"vassal": cost = 10
		_: return false
	if points < cost:
		return false
	var status := str(relation.get("status", "peace"))
	var trust := int(relation.get("trust", relation.get("relation", 50)))
	if action == "improve_relations":
		if not DIPLOMACY_SCRIPT.improve_relations(state, target_id):
			return false
		relations = state.get("relations", [])
		relation_index = _relation_index(state, target_id)
		if relation_index < 0:
			return false
		relation = relations[relation_index]
	elif action == "gift":
		var gift_cost := 8.0
		if status == "war" or float(resources.get("gold", 0.0)) < gift_cost:
			return false
		resources["gold"] = float(resources.get("gold", 0.0)) - gift_cost
		state["resources"] = resources
		relation["trust"] = mini(100, trust + 10)
		relation["relation"] = int(relation["trust"])
		relation["last_diplomatic_action"] = "gift"
	elif action == "release_vassal":
		if status != "vassal" or str(relation.get("vassal_of", "")) != str(state.get("player_id", "")):
			return false
		relation["status"] = "peace"
		relation.erase("vassal_of")
		relation.erase("monthly_tribute")
		relation["trust"] = mini(100, trust + 12)
	elif action == "tribute":
		if status == "war" or float(relation.get("ai_treasury", 0.0)) < 8.0:
			return false
		var paid := minf(8.0, float(relation.get("ai_treasury", 0.0)))
		relation["ai_treasury"] = float(relation.get("ai_treasury", 0.0)) - paid
		resources["gold"] = float(resources.get("gold", 0.0)) + paid
		state["resources"] = resources
		relation["trust"] = maxi(0, trust - 4)
	elif action == "vassal":
		var player_power := float(state.get("military_power", 50.0))
		var ai_power := float(relation.get("power", 50.0))
		if status == "war" or status == "alliance" or status == "vassal" or trust < 78 or player_power < ai_power * 1.35:
			return false
		relation["status"] = "vassal"
		relation["vassal_of"] = str(state.get("player_id", ""))
		relation["monthly_tribute"] = maxf(1.0, float(relation.get("power", 30.0)) * 0.025)
		relation["trust"] = maxi(0, trust - 8)
	else:
		var base_action := "non_aggression" if action == "pact" else ("access" if action == "free_passage" else action)
		if not DIPLOMACY_SCRIPT.act(state, target_id, base_action):
			return false
		relations = state.get("relations", [])
		relation_index = _relation_index(state, target_id)
		if relation_index < 0:
			return false
		relation = relations[relation_index]
	state["diplomacy_points"] = points - cost
	relations = state.get("relations", [])
	relation_index = _relation_index(state, target_id)
	if relation_index >= 0:
		relations[relation_index] = relation
		state["relations"] = relations
	return true

static func justify_war(state: Dictionary, target_id: String, reason: String, province_id: String = "") -> bool:
	var relation_index := _relation_index(state, target_id)
	if relation_index < 0 or int(state.get("diplomacy_points", 0)) < 8:
		return false
	var relations: Array = state.get("relations", [])
	var relation: Dictionary = relations[relation_index]
	var status := str(relation.get("status", "peace"))
	var trust := int(relation.get("trust", relation.get("relation", 50)))
	var existing_cb: Dictionary = relation.get("casus_belli", {})
	if status in ["war", "alliance", "vassal"] or not existing_cb.is_empty():
		return false
	if reason == "territorial_claim":
		var claims: Array = relation.get("claims", [])
		if province_id.is_empty() or not claims.has(province_id):
			return false
	elif reason == "border_incident":
		if int(relation.get("tension", 0)) < 45 and int(relation.get("border_pressure", 0)) < 25:
			return false
	elif reason == "protect_ally":
		var has_allied_partner := false
		for ally_value in relations:
			if typeof(ally_value) != TYPE_DICTIONARY:
				continue
			var ally_relation: Dictionary = ally_value
			if str(ally_relation.get("id", "")) != target_id and (str(ally_relation.get("status", "peace")) == "alliance" or bool(ally_relation.get("alliance", false))):
				has_allied_partner = true
				break
		if not has_allied_partner or int(relation.get("tension", 0)) < 30:
			return false
	elif reason == "humiliation":
		if trust > 35:
			return false
	else:
		return false
	relation["casus_belli"] = {"reason":reason,"province_id":province_id,"expires_turn":int(state.get("turn", 1)) + 6}
	relations[relation_index] = relation
	state["relations"] = relations
	state["diplomacy_points"] = int(state.get("diplomacy_points", 0)) - 8
	_add_news(state, "Подготовлен повод для войны", "Правительство подготовило дипломатическое обоснование против государства %s." % str(relation.get("name", target_id)), "diplomacy")
	return true

static func declare_war(state: Dictionary, target_id: String) -> bool:
	var relation_index := _relation_index(state, target_id)
	if relation_index < 0 or int(state.get("diplomacy_points", 0)) < 3:
		return false
	var relations: Array = state.get("relations", [])
	var relation: Dictionary = relations[relation_index]
	var cb: Dictionary = relation.get("casus_belli", {})
	if cb.is_empty() or int(cb.get("expires_turn", 0)) < int(state.get("turn", 1)):
		return false
	if not DIPLOMACY_SCRIPT.act(state, target_id, "war"):
		return false
	state["diplomacy_points"] = int(state.get("diplomacy_points", 0)) - 3
	relations = state.get("relations", [])
	relation_index = _relation_index(state, target_id)
	if relation_index >= 0:
		relation = relations[relation_index]
		relation["war_reason"] = str(cb.get("reason", "diplomatic dispute"))
		relation["war_goal"] = {"type":str(cb.get("reason", "territorial_claim")), "province_id":str(cb.get("province_id", ""))}
		relation["casus_belli"] = {}
		relations[relation_index] = relation
		state["relations"] = relations
	return true

static func take_loan(state: Dictionary, amount: float) -> bool:
	var loan := clampf(amount, 10.0, 100.0)
	var resources: Dictionary = state.get("resources", {})
	resources["gold"] = float(resources.get("gold", 0.0)) + loan
	state["resources"] = resources
	state["debt"] = maxf(0.0, float(state.get("debt", 0.0))) + loan
	return true

static func repay_debt(state: Dictionary, amount: float) -> bool:
	var debt := maxf(0.0, float(state.get("debt", 0.0)))
	var resources: Dictionary = state.get("resources", {})
	var payment := minf(debt, minf(clampf(amount, 1.0, 100.0), float(resources.get("gold", 0.0))))
	if payment <= 0.0:
		return false
	resources["gold"] = float(resources.get("gold", 0.0)) - payment
	state["resources"] = resources
	state["debt"] = debt - payment
	return true

static func outcome_description(state: Dictionary) -> String:
	var outcome := str(state.get("outcome", ""))
	if outcome == "victory":
		return str(state.get("victory_reason", "Вы выполнили условия победы и закрепили своё положение в мире."))
	if outcome == "defeat":
		return str(state.get("defeat_reason", "Государство больше не может продолжать кампанию."))
	return "Кампания продолжается. Следите за казной, столицей, стабильностью и территориальным влиянием."

static func _relation_index(state: Dictionary, target_id: String) -> int:
	var relations: Array = state.get("relations", [])
	for index in range(relations.size()):
		if typeof(relations[index]) == TYPE_DICTIONARY and str(relations[index].get("id", "")) == target_id:
			return index
	return -1

static func _add_news(state: Dictionary, headline: String, body: String, category: String) -> void:
	var news: Array = state.get("world_news", [])
	news.push_front({"turn":int(state.get("turn", 1)),"year":int(state.get("year", 1936)),"month":int(state.get("month", 1)),"category":category,"headline":headline,"body":body})
	state["world_news"] = news.slice(0, 60)
