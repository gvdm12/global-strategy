extends RefCounted
class_name AI4X

static func process_month(state: Dictionary, _data: Dictionary) -> void:
	var relations: Array = state.get("relations", [])
	for relation_value in relations:
		if typeof(relation_value) != TYPE_DICTIONARY:
			continue
		var relation: Dictionary = relation_value
		if str(relation.get("status", "peace")) == "war":
			continue
		var personality := str(relation.get("personality", "cautious"))
		var trust := int(relation.get("trust", 50))
		var player_power := float(state.get("military_power", 50.0))
		var target_power := float(relation.get("power", 50.0))
		var success := clampf(target_power / maxf(1.0, player_power), 0.1, 1.5)
		var risk := 0.0 if personality == "trader" else (20.0 if personality == "aggressor" else 35.0)
		var difficulty := str(state.get("difficulty", "normal"))
		var difficulty_factor := 0.8 if difficulty == "easy" else (1.25 if difficulty == "hard" else 1.0)
		var goal_score := float(relation.get("benefit", 20.0)) * success * difficulty_factor - risk
		if personality == "aggressor" and goal_score > 45.0 and trust < 25:
			relation["status"] = "war"
		elif personality == "trader" and trust >= 55:
			relation["trade"] = true
	state["relations"] = relations
