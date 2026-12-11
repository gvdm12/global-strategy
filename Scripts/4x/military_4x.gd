extends RefCounted
class_name Military4X

static func process_month(state: Dictionary, _data: Dictionary) -> void:
	var armies: Array = state.get("armies", [])
	for army_value in armies:
		if typeof(army_value) != TYPE_DICTIONARY:
			continue
		var army: Dictionary = army_value
		if not bool(army.get("supplied", true)):
			army["strength"] = maxf(0.0, float(army.get("strength", 100.0)) * 0.9)
	state["armies"] = armies

static func recruit(state: Dictionary, unit: Dictionary) -> bool:
	var cost := float(unit.get("cost", 20.0))
	var materials := float(unit.get("materials", 5.0))
	if float(state.get("resources", {}).get("gold", 0.0)) < cost or float(state["resources"].get("materials", 0.0)) < materials:
		return false
	state["resources"]["gold"] = float(state["resources"]["gold"]) - cost
	state["resources"]["materials"] = float(state["resources"]["materials"]) - materials
	var armies: Array = state.get("armies", [])
	armies.append({"id": int(state.get("next_army_id", 1)), "unit_id": str(unit.get("id", "")), "name": str(unit.get("name", "Отряд")), "strength": 100.0, "morale": 70, "supplied": true, "location": str(state.get("capital", ""))})
	state["next_army_id"] = int(state.get("next_army_id", 1)) + 1
	state["armies"] = armies
	state["army_count"] = int(state.get("army_count", 0)) + 1
	return true

static func resolve_battle(attacker: Dictionary, defender: Dictionary) -> Dictionary:
	var attack_power := float(attacker.get("attack", 10.0)) * float(attacker.get("strength", 100.0)) * (1.0 + float(attacker.get("morale", 50)) / 100.0)
	var defense_power := float(defender.get("defense", 10.0)) * float(defender.get("strength", 100.0)) * (1.0 + float(defender.get("morale", 50)) / 100.0)
	var winner := "attacker" if attack_power >= defense_power else "defender"
	var ratio := minf(1.0, minf(attack_power, defense_power) / maxf(1.0, maxf(attack_power, defense_power)))
	return {"winner": winner, "attacker_losses": 0.08 + ratio * 0.22, "defender_losses": 0.08 + ratio * 0.22}
