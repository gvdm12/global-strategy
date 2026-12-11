extends RefCounted
class_name Military4X

const ADJACENCY := {
	"P01":["P02","P04"], "P02":["P01","P03"], "P03":["P02","P04","P05","P07"],
	"P04":["P01","P03","P05","P22"], "P05":["P03","P04","P22"],
	"P06":["P07","P10"], "P07":["P06","P08","P09","P03"], "P08":["P07","P09"],
	"P09":["P07","P08","P10"], "P10":["P06","P09","P17"],
	"P11":["P12"], "P12":["P11","P13"], "P13":["P12","P14"], "P14":["P13","P15"], "P15":["P14"],
	"P16":["P17","P19"], "P17":["P16","P18","P19","P10"], "P18":["P17","P19"], "P19":["P16","P17","P18","P20"], "P20":["P19"],
	"P21":["P22","P23"], "P22":["P21","P23","P24","P25","P04","P05"], "P23":["P21","P22","P24"],
	"P24":["P22","P23","P25","P29"], "P25":["P22","P24","P29"],
	"P26":["P27","P29"], "P27":["P26","P28","P29"], "P28":["P27","P29","P30"], "P29":["P26","P27","P28","P30","P24","P25"], "P30":["P28","P29"],
	"P31":["P32","P35"], "P32":["P31","P33","P34","P35"], "P33":["P32","P34"], "P34":["P32","P33","P35"], "P35":["P31","P32","P34"],
	"P36":["P37","P38"], "P37":["P36","P38","P39"], "P38":["P36","P37","P40"], "P39":["P37","P40"], "P40":["P38","P39"]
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

static func process_month(state: Dictionary, _data: Dictionary) -> void:
	var armies: Array = state.get("armies", [])
	for army_value in armies:
		if typeof(army_value) != TYPE_DICTIONARY:
			continue
		var army: Dictionary = army_value
		if not bool(army.get("supplied", true)):
			army["strength"] = maxf(0.0, float(army.get("strength", 100.0)) * 0.9)
		var destination := str(army.get("destination", ""))
		if destination.is_empty() or float(army.get("strength", 0.0)) <= 0.0:
			continue
		var army_owner := str(army.get("owner", state.get("player_id", "")))
		var current := str(army.get("location", ""))
		if not _are_adjacent(current, destination):
			army["destination"] = ""
			continue
		army["movement_progress"] = int(army.get("movement_progress", 0)) + 1
		if int(army["movement_progress"]) < 1:
			continue
		var target := _find_province(state, destination)
		if target.is_empty():
			army["destination"] = ""
			continue
		var owner := str(target.get("owner", ""))
		if owner != army_owner:
			if not _countries_at_war(state, army_owner, owner):
				army["destination"] = ""
				army["movement_progress"] = 0
				continue
			var defense := {"defense":10.0 + float(target.get("fort_level", 0)) * 5.0,"strength":float(target.get("garrison", 70.0)),"morale":65}
			var attack := {"attack":12.0,"strength":float(army.get("strength", 100.0)),"morale":float(army.get("morale", 60))}
			var battle := resolve_battle(attack, defense)
			army["strength"] = maxf(0.0, float(army["strength"]) * (1.0 - float(battle.get("attacker_losses", 0.1))))
			if str(battle.get("winner", "defender")) == "attacker":
				target["owner"] = army_owner
				target["garrison"] = maxf(20.0, float(target.get("garrison", 70.0)) * (1.0 - float(battle.get("defender_losses", 0.2))))
				army["location"] = destination
				army["destination"] = ""
				if army_owner == str(state.get("player_id", "")):
					state["prestige"] = int(state.get("prestige", 0)) + 3
					state["last_military_report"] = "Захвачена провинция: %s." % str(target.get("name", destination))
				else:
					state["last_military_report"] = "Противник захватил провинцию: %s." % str(target.get("name", destination))
			else:
				army["destination"] = ""
				state["last_military_report"] = "Атака на провинцию %s отбита." % str(target.get("name", destination))
			_write_province(state, target)
		else:
			army["location"] = destination
			army["destination"] = ""
		army["movement_progress"] = 0
	state["armies"] = armies
	var sieges: Array = state.get("sieges", [])
	for siege_value in sieges:
		if typeof(siege_value) != TYPE_DICTIONARY:
			continue
		var siege: Dictionary = siege_value
		siege["months"] = int(siege.get("months", 0)) + 1
		if int(siege["months"]) >= int(siege.get("duration", 4)):
			siege["status"] = "completed"
	state["sieges"] = sieges

static func order_move(state: Dictionary, army_id: int, destination_id: String) -> bool:
	var army_list: Array = state.get("armies", [])
	for army_value in army_list:
		if typeof(army_value) != TYPE_DICTIONARY:
			continue
		var army: Dictionary = army_value
		if int(army.get("id", -1)) != army_id or str(army.get("owner", state.get("player_id", ""))) != str(state.get("player_id", "")):
			continue
		var current := str(army.get("location", ""))
		if current == destination_id or not _are_adjacent(current, destination_id):
			return false
		var target := _find_province(state, destination_id)
		if target.is_empty():
			return false
		var target_owner := str(target.get("owner", ""))
		if target_owner != str(state.get("player_id", "")) and not _countries_at_war(state, str(state.get("player_id", "")), target_owner):
			return false
		army["destination"] = destination_id
		army["movement_progress"] = 0
		state["armies"] = army_list
		return true
	return false

static func _are_adjacent(first: String, second: String) -> bool:
	return ADJACENCY.get(first, []).has(second)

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
	var sieges: Array = state.get("sieges", [])
	for siege in sieges:
		if str(siege.get("province_id", "")) == province_id and str(siege.get("status", "active")) == "active":
			return false
	sieges.append({"province_id": province_id, "months": 0, "duration": 3 + (absi(hash(province_id)) % 4), "status": "active", "garrison": 100.0})
	state["sieges"] = sieges
	return true

static func recruit(state: Dictionary, unit: Dictionary) -> bool:
	var cost := float(unit.get("cost", 20.0))
	var materials := float(unit.get("materials", 5.0))
	var resources: Dictionary = state.get("resources", {})
	if float(resources.get("gold", 0.0)) < cost or float(resources.get("materials", 0.0)) < materials:
		return false
	resources["gold"] = float(resources.get("gold", 0.0)) - cost
	resources["materials"] = float(resources.get("materials", 0.0)) - materials
	state["resources"] = resources
	var capital_id := ""
	for province_value in state.get("provinces", []):
		if typeof(province_value) == TYPE_DICTIONARY:
			var province: Dictionary = province_value
			if str(province.get("owner", "")) == str(state.get("player_id", "")) and bool(province.get("capital", false)):
				capital_id = str(province.get("id", ""))
				break
	if capital_id.is_empty():
		return false
	var armies: Array = state.get("armies", [])
	armies.append({"id":int(state.get("next_army_id", 1)),"unit_id":str(unit.get("id", "")),"name":str(unit.get("name", "Отряд")),"owner":str(state.get("player_id", "")),"strength":100.0,"morale":70,"supplied":true,"location":capital_id,"destination":"","movement_progress":0})
	state["next_army_id"] = int(state.get("next_army_id", 1)) + 1
	state["armies"] = armies
	state["army_count"] = armies.size()
	return true

static func resolve_battle(attacker: Dictionary, defender: Dictionary) -> Dictionary:
	var attack_power := float(attacker.get("attack", 10.0)) * float(attacker.get("strength", 100.0)) * (1.0 + float(attacker.get("morale", 50)) / 100.0)
	var defense_power := float(defender.get("defense", 10.0)) * float(defender.get("strength", 100.0)) * (1.0 + float(defender.get("morale", 50)) / 100.0)
	var winner := "attacker" if attack_power >= defense_power else "defender"
	var ratio := minf(1.0, minf(attack_power, defense_power) / maxf(1.0, maxf(attack_power, defense_power)))
	var minor_losses := 0.05 + ratio * 0.12
	var major_losses := 0.16 + ratio * 0.30
	return {"winner": winner, "attacker_losses": major_losses if winner == "defender" else minor_losses, "defender_losses": major_losses if winner == "attacker" else minor_losses}
