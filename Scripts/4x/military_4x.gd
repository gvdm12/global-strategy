extends RefCounted
class_name Military4X

const ADJACENCY := {
	"P01":["P02","P05"], "P02":["P01","P05"], "P05":["P01","P02","P21"],
	"P06":["P07","P10"], "P07":["P06","P10"], "P10":["P06","P07","P17"],
	"P11":["P12"], "P12":["P11","P15"], "P15":["P12"],
	"P16":["P17","P20"], "P17":["P16","P20","P10"], "P20":["P16","P17"],
	"P21":["P23","P25","P05"], "P23":["P21","P25","P28"], "P25":["P21","P23","P28"],
	"P26":["P28","P30"], "P28":["P26","P30","P23"], "P30":["P26","P28"],
	"P31":["P33","P35"], "P33":["P31","P35"], "P35":["P31","P33"],
	"P36":["P38"], "P38":["P36","P40"], "P40":["P38"]
}

static func initialize_armies(state: Dictionary) -> void:
	var armies: Array = state.get("armies", [])
	if not armies.is_empty():
		return
	var player_id := str(state.get("player_id", ""))
	for nation_value in state.get("provinces", []):
		if typeof(nation_value) != TYPE_DICTIONARY:
			continue
		var province: Dictionary = nation_value
		var owner := str(province.get("owner", ""))
		if owner.is_empty() or not bool(province.get("capital", false)):
			continue
		var count := 2 if owner == player_id else 1
		for unit_index in range(count):
			var army_id := int(state.get("next_army_id", 1))
			var strength := 100.0 if unit_index == 0 else 82.0
			armies.append({"id":army_id,"unit_id":"infantry","name":("1-я армия" if unit_index == 0 else "2-я армия") if owner == player_id else "Армия обороны","owner":owner,"strength":strength,"morale":72 if owner == player_id else 64,"supplied":true,"location":str(province.get("id", "")),"destination":"","movement_progress":0})
			state["next_army_id"] = army_id + 1
	state["armies"] = armies
	state["army_count"] = armies.size()

static func process_month(state: Dictionary, data: Dictionary) -> void:
	_process_manpower_recovery(state)
	_process_war_exhaustion(state)
	var armies: Array = state.get("armies", [])
	var province_index: Dictionary = {}
	for province_value in state.get("provinces", []):
		if typeof(province_value) == TYPE_DICTIONARY:
			province_index[str(province_value.get("id", ""))] = province_value
	var supply_cache: Dictionary = {}
	for army_index in range(armies.size()):
		if typeof(armies[army_index]) != TYPE_DICTIONARY:
			continue
		var army: Dictionary = armies[army_index]
		var army_owner := str(army.get("owner", state.get("player_id", "")))
		if not supply_cache.has(army_owner):
			supply_cache[army_owner] = _supply_reachability(state, army_owner, province_index)
		var supplied_provinces: Dictionary = supply_cache[army_owner]
		var supplied := supplied_provinces.has(str(army.get("location", "")))
		army["supplied"] = supplied
		if not supplied:
			army["strength"] = maxf(0.0, float(army.get("strength", 100.0)) - 7.0)
			army["morale"] = maxi(0, int(army.get("morale", 60)) - 4)
		else:
			army["morale"] = mini(100, int(army.get("morale", 60)) + 1)
		var owner_exhaustion := float(state.get("war_exhaustion", {}).get(army_owner, 0.0))
		if owner_exhaustion >= 40.0:
			army["morale"] = maxi(0, int(army.get("morale", 60)) - int(floor((owner_exhaustion - 30.0) / 35.0)))
		var destination := str(army.get("destination", ""))
		if destination.is_empty() or float(army.get("strength", 0.0)) <= 0.0:
			armies[army_index] = army
			continue
		var current := str(army.get("location", ""))
		if not _are_adjacent(state, current, destination):
			army["destination"] = ""
			armies[army_index] = army
			continue
		army["movement_progress"] = int(army.get("movement_progress", 0)) + 1
		if int(army["movement_progress"]) < 1:
			armies[army_index] = army
			continue
		var target := _find_province(state, destination)
		if target.is_empty():
			army["destination"] = ""
			armies[army_index] = army
			continue
		var target_owner := str(target.get("owner", ""))
		if target_owner != army_owner and str(target.get("occupied_by", "")) != army_owner:
			if not _countries_at_war(state, army_owner, target_owner):
				if _has_military_access(state, army_owner, target_owner):
					army["location"] = destination
					army["destination"] = ""
					army["movement_progress"] = 0
				else:
					army["destination"] = ""
					army["movement_progress"] = 0
			elif int(target.get("fort_level", 0)) > 0:
				if not _has_active_siege(state, destination):
					var sieges: Array = state.get("sieges", [])
					sieges.append({
						"province_id":destination,
						"attacker_id":int(army.get("id", -1)),
						"attacker_owner":army_owner,
						"months":0,
						"duration":2 + int(target.get("fort_level", 0)) * 2,
						"status":"active",
						"garrison":float(target.get("garrison", 70.0))
					})
					state["sieges"] = sieges
					state["last_military_report"] = "Началась осада провинции %s." % str(target.get("name", destination))
				army["destination"] = ""
				army["movement_progress"] = 0
			else:
				_resolve_province_battle(state, army, target, destination, data)
		else:
			army["location"] = destination
			army["destination"] = ""
			army["movement_progress"] = 0
		armies[army_index] = army
	var surviving_armies: Array = []
	for army_value in armies:
		if typeof(army_value) == TYPE_DICTIONARY and float(army_value.get("strength", 0.0)) > 0.0:
			surviving_armies.append(army_value)
	armies = surviving_armies
	state["armies"] = armies
	state["army_count"] = armies.size()
	_process_sieges(state, data)

static func _resolve_province_battle(state: Dictionary, army: Dictionary, target: Dictionary, destination: String, data: Dictionary) -> void:
	var unit := _find_unit(data, str(army.get("unit_id", "infantry")))
	var technology_modifiers: Dictionary = state.get("technology_modifiers", {})
	var law_modifiers: Dictionary = state.get("law_modifiers", {})
	var player_id := str(state.get("player_id", ""))
	var player_military_quality := float(law_modifiers.get("military_quality", 0.0))
	var attacker_quality := player_military_quality if str(army.get("owner", "")) == player_id else 0.0
	var defender_quality := player_military_quality if str(target.get("owner", "")) == player_id else 0.0
	var attacker := {
		"attack":float(unit.get("attack", 12.0)) * (1.0 + float(technology_modifiers.get("military_attack", 0.0)) + attacker_quality),
		"strength":float(army.get("strength", 100.0)),
		"morale":float(army.get("morale", 60)),
		"terrain":str(target.get("terrain", "plains"))
	}
	var terrain := str(target.get("terrain", target.get("terrain_type", "plains"))).to_lower()
	var terrain_defense := 1.0
	match terrain:
		"mountain", "mountains": terrain_defense = 1.55
		"hills": terrain_defense = 1.22
		"forest", "woods": terrain_defense = 1.18
		"urban", "city": terrain_defense = 1.28
		"marsh", "swamp": terrain_defense = 1.15
		"river": terrain_defense = 1.2
	var defending_armies: Array[int] = []
	var enemy_army_strength := 0.0
	var enemy_morale_weight := 0.0
	var enemy_defense_weight := 0.0
	var army_roster: Array = state.get("armies", [])
	var defender_owner := str(target.get("owner", ""))
	for defender_index in range(army_roster.size()):
		if typeof(army_roster[defender_index]) != TYPE_DICTIONARY:
			continue
		var defending_army: Dictionary = army_roster[defender_index]
		if str(defending_army.get("owner", "")) == defender_owner and str(defending_army.get("location", "")) == destination:
			defending_armies.append(defender_index)
			var stack_strength := maxf(0.0, float(defending_army.get("strength", 0.0)))
			enemy_army_strength += stack_strength
			enemy_morale_weight += stack_strength * clampf(float(defending_army.get("morale", 60.0)), 0.0, 100.0)
			var defending_unit := _find_unit(data, str(defending_army.get("unit_id", "infantry")))
			enemy_defense_weight += stack_strength * float(defending_unit.get("defense", 10.0))
	var garrison_strength := maxf(0.0, float(target.get("garrison", 70.0)))
	var total_defender_strength := garrison_strength + enemy_army_strength
	var defender_morale := float(target.get("garrison_morale", 65.0))
	if enemy_army_strength > 0.0:
		defender_morale = (defender_morale * garrison_strength + enemy_morale_weight) / maxf(1.0, total_defender_strength)
	var base_defense := 10.0 + float(target.get("fort_level", 0)) * 4.0
	if enemy_army_strength > 0.0:
		base_defense = (base_defense * garrison_strength + (enemy_defense_weight / enemy_army_strength) * enemy_army_strength) / maxf(1.0, total_defender_strength)
	var defender := {
		"defense":base_defense * terrain_defense * (1.0 + float(technology_modifiers.get("military_defense", 0.0)) + defender_quality),
		"strength":total_defender_strength,
		"morale":defender_morale,
		"terrain":terrain,
		"fort_level":int(target.get("fort_level", 0))
	}
	var battle := resolve_battle(attacker, defender)
	var attacker_losses := float(battle.get("attacker_losses", 0.1))
	var defender_losses := float(battle.get("defender_losses", 0.2))
	var attacker_won := str(battle.get("winner", "defender")) == "attacker"
	_record_battle_result(state, army, target, destination, attacker_won, attacker_losses, defender_losses, float(army.get("strength", 0.0)), total_defender_strength)
	army["strength"] = maxf(0.0, float(army.get("strength", 100.0)) * (1.0 - attacker_losses))
	army["morale"] = maxi(0, int(army.get("morale", 60)) - (8 if not attacker_won else 3))
	target["garrison"] = maxf(0.0, garrison_strength * (1.0 - defender_losses))
	target["garrison_morale"] = maxi(0, int(target.get("garrison_morale", 65)) - (10 if attacker_won else 3))
	for defender_index in defending_armies:
		var defending_army: Dictionary = army_roster[defender_index]
		defending_army["strength"] = maxf(0.0, float(defending_army.get("strength", 0.0)) * (1.0 - defender_losses))
		defending_army["morale"] = maxi(0, int(defending_army.get("morale", 60)) - (10 if attacker_won else 3))
		if attacker_won:
			var retreat_to := _nearest_owned_neighbor(state, destination, defender_owner)
			if not retreat_to.is_empty():
				defending_army["location"] = retreat_to
				defending_army["destination"] = ""
				defending_army["movement_progress"] = 0
			else:
				defending_army["strength"] = 0.0
		army_roster[defender_index] = defending_army
	state["armies"] = army_roster
	if str(battle.get("winner", "defender")) == "attacker":
		var army_owner := str(army.get("owner", state.get("player_id", "")))
		target["occupied_by"] = army_owner
		target["garrison"] = 0.0
		army["location"] = destination
		army["destination"] = ""
		_record_war_result(state, army_owner, str(target.get("owner", "")), 10.0, 3.0)
		if army_owner == str(state.get("player_id", "")):
			state["prestige"] = int(state.get("prestige", 0)) + 3
			state["last_military_report"] = "Захвачена провинция: %s." % str(target.get("name", destination))
		else:
			state["last_military_report"] = "Противник захватил провинцию: %s." % str(target.get("name", destination))
	else:
		_record_war_result(state, str(target.get("owner", "")), str(army.get("owner", "")), 4.0, 2.0)
		army["destination"] = ""
		state["last_military_report"] = "Атака на провинцию %s отбита." % str(target.get("name", destination))
	army["movement_progress"] = 0
	_write_province(state, target)

static func _record_battle_result(state: Dictionary, attacker: Dictionary, defender: Dictionary, province_id: String, attacker_won: bool, attacker_losses: float, defender_losses: float, attacker_strength: float, defender_strength: float) -> void:
	var player_id := str(state.get("player_id", ""))
	var attacker_id := str(attacker.get("owner", ""))
	var defender_id := str(defender.get("owner", ""))
	var attacker_casualties := roundi(maxf(0.0, attacker_strength) * clampf(attacker_losses, 0.0, 1.0))
	var defender_casualties := roundi(maxf(0.0, defender_strength) * clampf(defender_losses, 0.0, 1.0))
	var winner_id := attacker_id if attacker_won else defender_id
	var history: Array = state.get("battle_history", [])
	history.push_front({
		"turn":int(state.get("turn", 1)),
		"province_id":province_id,
		"province_name":ScenarioNames.province_name(province_id, str(defender.get("name", province_id)), str(state.get("scenario_id", ""))),
		"attacker_id":attacker_id,
		"defender_id":defender_id,
		"winner_id":winner_id,
		"attacker_won":attacker_won,
		"attacker_casualties":attacker_casualties,
		"defender_casualties":defender_casualties,
		"attacker_losses":attacker_losses,
		"defender_losses":defender_losses
	})
	state["battle_history"] = history.slice(0, 200)
	var stats_value = state.get("statistics", {})
	var stats: Dictionary = stats_value if typeof(stats_value) == TYPE_DICTIONARY else {}
	if attacker_id == player_id:
		stats["battles_won" if attacker_won else "battles_lost"] = int(stats.get("battles_won" if attacker_won else "battles_lost", 0)) + 1
		stats["casualties_suffered"] = int(stats.get("casualties_suffered", 0)) + attacker_casualties
		stats["casualties_inflicted"] = int(stats.get("casualties_inflicted", 0)) + defender_casualties
	elif defender_id == player_id:
		stats["battles_won" if not attacker_won else "battles_lost"] = int(stats.get("battles_won" if not attacker_won else "battles_lost", 0)) + 1
		stats["casualties_suffered"] = int(stats.get("casualties_suffered", 0)) + defender_casualties
		stats["casualties_inflicted"] = int(stats.get("casualties_inflicted", 0)) + attacker_casualties
	state["statistics"] = stats
	state["last_battle"] = history[0]

static func _nearest_owned_neighbor(state: Dictionary, province_id: String, owner_id: String) -> String:
	var province := _find_province(state, province_id)
	if province.is_empty():
		return ""
	for neighbor_value in province.get("neighbors", []):
		var neighbor := _find_province(state, str(neighbor_value))
		if not neighbor.is_empty() and str(neighbor.get("owner", "")) == owner_id and str(neighbor.get("occupied_by", "")) in ["", owner_id]:
			return str(neighbor.get("id", ""))
	return ""

static func _record_war_result(state: Dictionary, attacker_owner: String, defender_owner: String, score_gain: float, exhaustion_gain: float) -> void:
	var relations: Array = state.get("relations", [])
	for index in range(relations.size()):
		if typeof(relations[index]) != TYPE_DICTIONARY:
			continue
		var relation: Dictionary = relations[index]
		if str(relation.get("id", "")) == defender_owner and attacker_owner == str(state.get("player_id", "")):
			relation["war_score"] = float(relation.get("war_score", 0.0)) + score_gain
			relations[index] = relation
		elif str(relation.get("id", "")) == attacker_owner and defender_owner == str(state.get("player_id", "")):
			relation["war_score"] = float(relation.get("war_score", 0.0)) - score_gain
			relations[index] = relation
	state["relations"] = relations
	var exhaustion: Dictionary = state.get("war_exhaustion", {})
	exhaustion[attacker_owner] = clampf(float(exhaustion.get(attacker_owner, 0.0)) + exhaustion_gain, 0.0, 100.0)
	exhaustion[defender_owner] = clampf(float(exhaustion.get(defender_owner, 0.0)) + exhaustion_gain * 1.15, 0.0, 100.0)
	state["war_exhaustion"] = exhaustion

static func _process_sieges(state: Dictionary, data: Dictionary) -> void:
	var sieges: Array = state.get("sieges", [])
	var armies: Array = state.get("armies", [])
	var remaining: Array = []
	for siege_value in sieges:
		if typeof(siege_value) != TYPE_DICTIONARY:
			continue
		var siege: Dictionary = siege_value
		if str(siege.get("status", "active")) != "active":
			continue
		var province_id := str(siege.get("province_id", ""))
		var attacker_id := int(siege.get("attacker_id", -1))
		var attacker_index := -1
		for index in range(armies.size()):
			if typeof(armies[index]) == TYPE_DICTIONARY and int(armies[index].get("id", -1)) == attacker_id:
				attacker_index = index
				break
		var target := _find_province(state, province_id)
		if attacker_index < 0 or target.is_empty():
			continue
		var army: Dictionary = armies[attacker_index]
		var attacker_owner := str(siege.get("attacker_owner", army.get("owner", "")))
		if str(target.get("owner", "")) == attacker_owner or not _countries_at_war(state, attacker_owner, str(target.get("owner", ""))):
			continue
		siege["months"] = int(siege.get("months", 0)) + 1
		var siege_power := maxf(4.0, float(army.get("strength", 0.0)) * 0.10)
		siege["garrison"] = maxf(0.0, float(siege.get("garrison", target.get("garrison", 70.0))) - siege_power)
		target["garrison"] = float(siege["garrison"])
		_write_province(state, target)
		if float(siege["garrison"]) <= 0.0 or int(siege["months"]) >= int(siege.get("duration", 4)):
			target["fort_level"] = maxi(0, int(target.get("fort_level", 0)) - 1)
			target["garrison"] = maxf(0.0, float(siege["garrison"]))
			target["garrison_morale"] = 35
			_write_province(state, target)
			_resolve_province_battle(state, army, target, province_id, data)
			armies = state.get("armies", armies)
			if attacker_index < armies.size() and typeof(armies[attacker_index]) == TYPE_DICTIONARY:
				army = armies[attacker_index]
			armies[attacker_index] = army
		else:
			remaining.append(siege)
	state["armies"] = armies
	state["sieges"] = remaining


static func _process_manpower_recovery(state: Dictionary) -> void:
	var player_id := str(state.get("player_id", ""))
	var owned := 0
	var population := 0.0
	for province_value in state.get("provinces", []):
		if typeof(province_value) != TYPE_DICTIONARY:
			continue
		var province: Dictionary = province_value
		if str(province.get("owner", "")) == player_id and str(province.get("occupied_by", "")) in ["", player_id]:
			owned += 1
			population += maxf(0.0, float(province.get("population", 0.0)))
	var capacity := maxf(10.0, population * 8.0 + float(owned) * 2.0)
	var recovery := 0.5 + float(owned) * 0.12
	state["manpower_capacity"] = capacity
	state["manpower"] = minf(capacity, float(state.get("manpower", capacity * 0.45)) + recovery)

static func _process_war_exhaustion(state: Dictionary) -> void:
	var exhaustion: Dictionary = state.get("war_exhaustion", {})
	var player_id := str(state.get("player_id", ""))
	var at_war: Dictionary = {}
	for relation_value in state.get("relations", []):
		if typeof(relation_value) != TYPE_DICTIONARY:
			continue
		var relation: Dictionary = relation_value
		if str(relation.get("status", "peace")) == "war":
			at_war[player_id] = true
			at_war[str(relation.get("id", ""))] = true
	for pair_value in state.get("ai_diplomacy", []):
		if typeof(pair_value) != TYPE_DICTIONARY:
			continue
		var pair: Dictionary = pair_value
		if str(pair.get("status", "peace")) == "war":
			at_war[str(pair.get("a", ""))] = true
			at_war[str(pair.get("b", ""))] = true
	for owner_value in exhaustion.keys():
		var owner := str(owner_value)
		exhaustion[owner] = clampf(float(exhaustion[owner]) + (0.65 if at_war.has(owner) else -0.35), 0.0, 100.0)
	for owner in at_war.keys():
		if not exhaustion.has(owner):
			exhaustion[owner] = 0.65
	state["war_exhaustion"] = exhaustion

static func _has_active_siege(state: Dictionary, province_id: String) -> bool:
	for siege_value in state.get("sieges", []):
		if typeof(siege_value) == TYPE_DICTIONARY and str(siege_value.get("province_id", "")) == province_id and str(siege_value.get("status", "active")) == "active":
			return true
	return false

static func _find_unit(data: Dictionary, unit_id: String) -> Dictionary:
	for unit_value in data.get("units", []):
		if typeof(unit_value) == TYPE_DICTIONARY and str(unit_value.get("id", "")) == unit_id:
			return unit_value
	return {"attack":12.0,"defense":10.0}

static func _supply_reachability(state: Dictionary, owner: String, provinces: Dictionary) -> Dictionary:
	var capital_id := ""
	for province_value in provinces.values():
		if str(province_value.get("owner", "")) == owner and bool(province_value.get("capital", false)):
			capital_id = str(province_value.get("id", ""))
			break
	if capital_id.is_empty():
		return {}
	var reachable: Dictionary = {capital_id:true}
	var queue: Array[String] = [capital_id]
	while not queue.is_empty():
		var current: String = queue.pop_front()
		var current_province: Dictionary = provinces.get(current, {})
		for neighbor_value in current_province.get("neighbors", []):
			var neighbor_id := str(neighbor_value)
			if reachable.has(neighbor_id) or not provinces.has(neighbor_id):
				continue
			var neighbor: Dictionary = provinces[neighbor_id]
			if str(neighbor.get("owner", "")) != owner and str(neighbor.get("occupied_by", "")) != owner:
				continue
			reachable[neighbor_id] = true
			queue.append(neighbor_id)
	return reachable

static func _has_supply(state: Dictionary, army: Dictionary) -> bool:
	var owner := str(army.get("owner", state.get("player_id", "")))
	var start := str(army.get("location", ""))
	var provinces: Dictionary = {}
	var capital_id := ""
	for province_value in state.get("provinces", []):
		if typeof(province_value) != TYPE_DICTIONARY:
			continue
		var province: Dictionary = province_value
		var province_id := str(province.get("id", ""))
		provinces[province_id] = province
		if str(province.get("owner", "")) == owner and bool(province.get("capital", false)):
			capital_id = province_id
	if capital_id.is_empty() or not provinces.has(start):
		return false
	if str(provinces[start].get("owner", "")) != owner and str(provinces[start].get("occupied_by", "")) != owner:
		return false
	var queue: Array[String] = [start]
	var visited: Dictionary = {start:true}
	while not queue.is_empty():
		var current: String = queue.pop_front()
		if current == capital_id:
			return true
		for neighbor in provinces[current].get("neighbors", []):
			if visited.has(neighbor) or not provinces.has(neighbor):
				continue
			if str(provinces[neighbor].get("owner", "")) != owner and str(provinces[neighbor].get("occupied_by", "")) != owner:
				continue
			visited[neighbor] = true
			queue.append(str(neighbor))
	return false

static func order_move(state: Dictionary, army_id: int, destination_id: String) -> bool:
	var army_list: Array = state.get("armies", [])
	for army_value in army_list:
		if typeof(army_value) != TYPE_DICTIONARY:
			continue
		var army: Dictionary = army_value
		if int(army.get("id", -1)) != army_id or str(army.get("owner", state.get("player_id", ""))) != str(state.get("player_id", "")):
			continue
		var current := str(army.get("location", ""))
		if current == destination_id or not _are_adjacent(state, current, destination_id):
			return false
		var target := _find_province(state, destination_id)
		if target.is_empty():
			return false
		var target_owner := str(target.get("owner", ""))
		if target_owner != str(state.get("player_id", "")) and str(target.get("occupied_by", "")) != str(state.get("player_id", "")) and not _countries_at_war(state, str(state.get("player_id", "")), target_owner) and not _has_military_access(state, str(state.get("player_id", "")), target_owner):
			return false
		army["destination"] = destination_id
		army["movement_progress"] = 0
		state["armies"] = army_list
		return true
	return false

static func _has_military_access(state: Dictionary, mover_id: String, territory_owner: String) -> bool:
	for relation_value in state.get("relations", []):
		if typeof(relation_value) != TYPE_DICTIONARY:
			continue
		var relation: Dictionary = relation_value
		if str(relation.get("id", "")) == territory_owner and mover_id == str(state.get("player_id", "")):
			return bool(relation.get("military_access", false))
		if str(relation.get("id", "")) == mover_id and territory_owner == str(state.get("player_id", "")):
			return bool(relation.get("military_access", false))
	return false

static func _are_adjacent(state: Dictionary, first: String, second: String) -> bool:
	var province := _find_province(state, first)
	if province.is_empty():
		return false
	var neighbors: Array = province.get("neighbors", [])
	return neighbors.has(second)

static func _find_province(state: Dictionary, province_id: String) -> Dictionary:
	for province_value in state.get("provinces", []):
		if typeof(province_value) == TYPE_DICTIONARY and str(province_value.get("id", "")) == province_id:
			return province_value
	return {}

static func _write_province(state: Dictionary, updated: Dictionary) -> void:
	var provinces: Array = state.get("provinces", [])
	for index in range(provinces.size()):
		if str(provinces[index].get("id", "")) == str(updated.get("id", "")):
			provinces[index] = updated
			break
	state["provinces"] = provinces

static func _countries_at_war(state: Dictionary, first_id: String, second_id: String) -> bool:
	for relation_value in state.get("relations", []):
		if typeof(relation_value) == TYPE_DICTIONARY:
			var relation: Dictionary = relation_value
			var relation_id := str(relation.get("id", ""))
			var joined_target := str(relation.get("joined_war_target", ""))
			if (relation_id == first_id and joined_target == second_id) or (relation_id == second_id and joined_target == first_id):
				return true
	for pair_value in state.get("ai_diplomacy", []):
		if typeof(pair_value) == TYPE_DICTIONARY:
			var pair: Dictionary = pair_value
			if str(pair.get("status", "peace")) == "war" and ((str(pair.get("a", "")) == first_id and str(pair.get("b", "")) == second_id) or (str(pair.get("a", "")) == second_id and str(pair.get("b", "")) == first_id)):
				return true
	var player_id := str(state.get("player_id", ""))
	var other_id := second_id if first_id == player_id else first_id
	if first_id != player_id and second_id != player_id:
		return false
	for relation_value in state.get("relations", []):
		if typeof(relation_value) == TYPE_DICTIONARY:
			var relation: Dictionary = relation_value
			if str(relation.get("id", "")) == other_id:
				return str(relation.get("status", "peace")) == "war"
	return false

static func start_siege(state: Dictionary, province_id: String) -> bool:
	if _has_active_siege(state, province_id):
		return false
	var target := _find_province(state, province_id)
	if target.is_empty():
		return false
	var player_id := str(state.get("player_id", ""))
	var target_owner := str(target.get("owner", ""))
	if target_owner == player_id or not _countries_at_war(state, player_id, target_owner):
		return false
	for army_value in state.get("armies", []):
		if typeof(army_value) != TYPE_DICTIONARY:
			continue
		var army: Dictionary = army_value
		if str(army.get("owner", player_id)) != player_id or not _are_adjacent(state, str(army.get("location", "")), province_id):
			continue
		var sieges: Array = state.get("sieges", [])
		sieges.append({
			"province_id":province_id,
			"attacker_id":int(army.get("id", -1)),
			"attacker_owner":player_id,
			"months":0,
			"duration":2 + int(target.get("fort_level", 0)) * 2,
			"status":"active",
			"garrison":float(target.get("garrison", 70.0))
		})
		state["sieges"] = sieges
		return true
	return false

static func recruit(state: Dictionary, unit: Dictionary, province_id: String = "") -> bool:
	var player_id := str(state.get("player_id", ""))
	var chosen_id := province_id
	if chosen_id.is_empty():
		for province_value in state.get("provinces", []):
			if typeof(province_value) == TYPE_DICTIONARY and str(province_value.get("owner", "")) == player_id and bool(province_value.get("capital", false)):
				chosen_id = str(province_value.get("id", ""))
				break
	var province := _find_province(state, chosen_id)
	if province.is_empty() or str(province.get("owner", "")) != player_id or bool(province.get("occupied_by", "") != ""):
		return false
	var cost := float(unit.get("cost", 20.0))
	var materials := float(unit.get("materials", 5.0))
	var manpower_cost := float(unit.get("manpower", unit.get("manpower_cost", 2.0)))
	var resources: Dictionary = state.get("resources", {})
	var manpower := float(state.get("manpower", 100.0))
	if float(resources.get("gold", 0.0)) < cost or float(resources.get("materials", 0.0)) < materials or manpower < manpower_cost:
		return false
	resources["gold"] = float(resources.get("gold", 0.0)) - cost
	resources["materials"] = float(resources.get("materials", 0.0)) - materials
	state["resources"] = resources
	state["manpower"] = manpower - manpower_cost
	var armies: Array = state.get("armies", [])
	armies.append({"id":int(state.get("next_army_id", 1)),"unit_id":str(unit.get("id", "")),"name":str(unit.get("name", "Отряд")),"owner":player_id,"strength":100.0,"morale":70,"supplied":true,"location":chosen_id,"destination":"","movement_progress":0})
	state["next_army_id"] = int(state.get("next_army_id", 1)) + 1
	state["armies"] = armies
	state["army_count"] = armies.size()
	return true

static func neighbor_ids(state: Dictionary, province_id: String) -> Array:
	var province := _find_province(state, province_id)
	return province.get("neighbors", []).duplicate() if not province.is_empty() else []

static func merge_armies(state: Dictionary, first_id: int, second_id: int) -> bool:
	if first_id == second_id:
		return false
	var armies: Array = state.get("armies", [])
	var first_index := -1
	var second_index := -1
	for index in range(armies.size()):
		if typeof(armies[index]) != TYPE_DICTIONARY:
			continue
		var army: Dictionary = armies[index]
		if str(army.get("owner", "")) != str(state.get("player_id", "")):
			continue
		if int(army.get("id", -1)) == first_id:
			first_index = index
		elif int(army.get("id", -1)) == second_id:
			second_index = index
	if first_index < 0 or second_index < 0:
		return false
	var first: Dictionary = armies[first_index]
	var second: Dictionary = armies[second_index]
	if str(first.get("location", "")) != str(second.get("location", "")) or not str(first.get("destination", "")).is_empty() or not str(second.get("destination", "")).is_empty():
		return false
	var first_strength := float(first.get("strength", 0.0))
	var second_strength := float(second.get("strength", 0.0))
	var combined_strength := first_strength + second_strength
	first["strength"] = minf(200.0, combined_strength)
	first["morale"] = roundi((float(first.get("morale", 50)) * first_strength + float(second.get("morale", 50)) * second_strength) / maxf(1.0, combined_strength))
	first["name"] = str(first.get("name", "Армия")) + " • объединённая"
	armies[first_index] = first
	armies.remove_at(second_index)
	state["armies"] = armies
	state["army_count"] = armies.size()
	return true

static func split_army(state: Dictionary, army_id: int, split_ratio: float = 0.5) -> bool:
	var armies: Array = state.get("armies", [])
	var player_id := str(state.get("player_id", ""))
	for index in range(armies.size()):
		if typeof(armies[index]) != TYPE_DICTIONARY:
			continue
		var army: Dictionary = armies[index]
		if int(army.get("id", -1)) != army_id or str(army.get("owner", player_id)) != player_id:
			continue
		if not str(army.get("destination", "")).is_empty():
			return false
		var strength := float(army.get("strength", 0.0))
		if strength < 20.0:
			return false
		var ratio := clampf(split_ratio, 0.2, 0.8)
		var split_strength := clampf(strength * ratio, 1.0, strength - 1.0)
		var new_army: Dictionary = army.duplicate()
		new_army["id"] = int(state.get("next_army_id", 1))
		new_army["strength"] = split_strength
		new_army["name"] = str(army.get("name", "Армия")) + " • отделение"
		army["strength"] = strength - split_strength
		army["name"] = str(army.get("name", "Армия")) + " • основной отряд"
		armies[index] = army
		armies.append(new_army)
		state["next_army_id"] = int(state.get("next_army_id", 1)) + 1
		state["armies"] = armies
		state["army_count"] = armies.size()
		return true
	return false

static func disband(state: Dictionary, army_id: int) -> bool:
	var armies: Array = state.get("armies", [])
	for index in range(armies.size() - 1, -1, -1):
		if typeof(armies[index]) != TYPE_DICTIONARY:
			continue
		var army: Dictionary = armies[index]
		if int(army.get("id", -1)) != army_id or str(army.get("owner", state.get("player_id", ""))) != str(state.get("player_id", "")):
			continue
		armies.remove_at(index)
		state["armies"] = armies
		state["army_count"] = armies.size()
		return true
	return false

static func resolve_battle(attacker: Dictionary, defender: Dictionary) -> Dictionary:
	var attack_morale := clampf(float(attacker.get("morale", 50)), 0.0, 100.0)
	var defense_morale := clampf(float(defender.get("morale", 50)), 0.0, 100.0)
	var attack_power := float(attacker.get("attack", 10.0)) * float(attacker.get("strength", 100.0)) * (0.5 + attack_morale / 100.0)
	var defense_power := float(defender.get("defense", 10.0)) * float(defender.get("strength", 100.0)) * (0.5 + defense_morale / 100.0)
	defense_power *= 1.0 + float(defender.get("fort_level", 0)) * 0.08
	var winner := "attacker" if attack_power >= defense_power else "defender"
	var ratio := minf(1.0, minf(attack_power, defense_power) / maxf(1.0, maxf(attack_power, defense_power)))
	var minor_losses := 0.05 + ratio * 0.12
	var major_losses := 0.16 + ratio * 0.30
	return {"winner": winner, "attacker_losses": major_losses if winner == "defender" else minor_losses, "defender_losses": major_losses if winner == "attacker" else minor_losses}
