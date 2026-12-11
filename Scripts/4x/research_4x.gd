extends RefCounted
class_name Research4X

static func process_month(state: Dictionary, data: Dictionary) -> void:
	var active := str(state.get("active_technology", ""))
	if active.is_empty():
		return
	var tech := _find_by_id(data.get("technologies", []), active)
	if tech.is_empty() or not is_available(state, active, data):
		state["active_technology"] = ""
		state["research_progress"] = 0.0
		return
	var province_count := _owned_province_count(state)
	var law_modifiers: Dictionary = state.get("law_modifiers", {})
	var tech_modifiers: Dictionary = state.get("technology_modifiers", {})
	var monthly_points := maxf(1.0, float(state.get("science", 4.0)) + float(province_count) * 0.15 + float(law_modifiers.get("science", 0.0)) + float(tech_modifiers.get("science", 0.0)))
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
		_apply_technology(state, tech)

static func start_research(state: Dictionary, technology_id: String, data: Dictionary) -> bool:
	var tech := _find_by_id(data.get("technologies", []), technology_id)
	if tech.is_empty() or not is_available(state, technology_id, data):
		return false
	state["active_technology"] = technology_id
	state["research_progress"] = 0.0
	return true

static func is_available(state: Dictionary, technology_id: String, data: Dictionary) -> bool:
	var tech := _find_by_id(data.get("technologies", []), technology_id)
	if tech.is_empty() or state.get("completed_technologies", []).has(technology_id):
		return false
	var level := _technology_level(technology_id)
	if level <= 1:
		return true
	var prerequisite := str(tech.get("branch", "")) + "_" + str(level - 1)
	return state.get("completed_technologies", []).has(prerequisite)

static func _technology_level(technology_id: String) -> int:
	var parts := technology_id.split("_")
	if parts.size() < 2:
		return 1
	var parsed := str(parts[parts.size() - 1]).to_int()
	return maxi(1, parsed)

static func _apply_technology(state: Dictionary, tech: Dictionary) -> void:
	var branch := str(tech.get("branch", "administration"))
	var modifiers: Dictionary = state.get("technology_modifiers", {})
	match branch:
		"military":
			modifiers["military_attack"] = float(modifiers.get("military_attack", 0.0)) + 0.025
			modifiers["military_defense"] = float(modifiers.get("military_defense", 0.0)) + 0.02
		"economy":
			modifiers["production"] = float(modifiers.get("production", 0.0)) + 0.035
			modifiers["industry"] = float(modifiers.get("industry", 0.0)) + 0.5
		"administration":
			modifiers["science"] = float(modifiers.get("science", 0.0)) + 0.35
			modifiers["tax_efficiency"] = float(modifiers.get("tax_efficiency", 0.0)) + 0.015
	state["technology_modifiers"] = modifiers
	var branch_count := int(state.get("technology_branch_count", {}).get(branch, 0)) + 1
	var branch_counts: Dictionary = state.get("technology_branch_count", {})
	branch_counts[branch] = branch_count
	state["technology_branch_count"] = branch_counts
	if branch == "economy":
		state["resources"]["gold"] = float(state["resources"].get("gold", 0.0)) + 3.0
	elif branch == "military":
		state["prestige"] = int(state.get("prestige", 0)) + 1
	elif branch == "administration":
		state["government_trust"] = mini(100, int(state.get("government_trust", 50)) + 1)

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
