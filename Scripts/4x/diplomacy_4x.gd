extends RefCounted
class_name Diplomacy4X

static func process_month(state: Dictionary, data: Dictionary) -> void:
	var relations: Array = state.get("relations", [])
	for relation_value in relations:
		if typeof(relation_value) != TYPE_DICTIONARY:
			continue
		var relation: Dictionary = relation_value
		relation["trust"] = clampi(int(relation.get("trust", 50)) + 1, 0, 100)
	state["relations"] = relations

static func act(state: Dictionary, target_id: String, action: String) -> bool:
	var relations: Array = state.get("relations", [])
	for relation_value in relations:
		if typeof(relation_value) != TYPE_DICTIONARY:
			continue
		var relation: Dictionary = relation_value
		if str(relation.get("id", "")) != target_id:
			continue
		match action:
			"alliance":
				if int(relation.get("trust", 0)) < 60 or str(relation.get("status", "peace")) != "peace":
					return false
				relation["status"] = "alliance"
			"war":
				relation["status"] = "war"
				relation["trust"] = maxi(0, int(relation.get("trust", 50)) - 25)
			"peace":
				relation["status"] = "peace"
				relation["trust"] = maxi(0, int(relation.get("trust", 50)) - 5)
			"trade":
				relation["trade"] = true
			_:
				return false
		state["relations"] = relations
		return true
	return false
