extends RefCounted
class_name Research4X

static func process_month(state: Dictionary, data: Dictionary) -> void:
	var active := str(state.get("active_technology", ""))
	if active.is_empty():
		return
	var tech := _find_by_id(data.get("technologies", []), active)
	if tech.is_empty():
		state["active_technology"] = ""
		return
	var province_count := _owned_province_count(state)
	var law_modifiers: Dictionary = state.get("law_modifiers", {})
	var monthly_points := maxf(1.0, float(state.get("science", 4.0)) + float(province_count) * 0.15 + float(law_modifiers.get("science", 0.0)))
	var cost := float(tech.get("cost", 100.0))
	var progress := float(state.get("research_progress", 0.0)) + monthly_points
	state["research_progress"] = progress
	if progress >= cost:
		var completed: Array = state.get("completed_technologies", [])
		if not completed.has(active):
			completed.append(active)
		state["completed_technologies"] = completed
		state["research_progress"] = 0.0
		state["active_technology"] = ""
		state["last_unlock"] = str(tech.get("name", active))
		var unlock := str(tech.get("unlock", ""))
		if unlock == "science":
			state["science"] = float(state.get("science", 4.0)) + 1.0

static func start_research(state: Dictionary, technology_id: String, data: Dictionary) -> bool:
	var tech := _find_by_id(data.get("technologies", []), technology_id)
	if tech.is_empty() or state.get("completed_technologies", []).has(technology_id):
		return false
	state["active_technology"] = technology_id
	state["research_progress"] = 0.0
	return true

static func _owned_province_count(state: Dictionary) -> int:
	var count := 0
	for province in state.get("provinces", []):
		if str(province.get("owner", "")) == str(state.get("player_id", "")):
			count += 1
	return count

static func _find_by_id(items: Array, target: String) -> Dictionary:
	for item in items:
		if typeof(item) == TYPE_DICTIONARY and str(item.get("id", "")) == target:
			return item
	return {}
