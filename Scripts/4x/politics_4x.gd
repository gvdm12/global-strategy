extends RefCounted
class_name Politics4X

static func process_month(state: Dictionary, _data: Dictionary) -> void:
	var support: Dictionary = state.get("factions", {"nobility": 35, "merchants": 30, "people": 35})
	var total := 0.0
	for key in support.keys():
		support[key] = clampf(float(support[key]), 0.0, 100.0)
		total += float(support[key])
	if total > 0.0:
		for key in support.keys():
			support[key] = roundf(float(support[key]) * 100.0 / total)
	state["factions"] = support
	var laws: Array = state.get("active_laws", [])
	var stability := int(state.get("stability", 0))
	if laws.has("public_works"):
		stability = mini(3, stability + 1)
	if laws.has("censorship"):
		support["people"] = maxf(0.0, float(support["people"]) - 1.0)
	state["stability"] = clampi(stability, -3, 3)

static func toggle_law(state: Dictionary, law_id: String, data: Dictionary) -> bool:
	var law: Dictionary = {}
	for item in data.get("laws", []):
		if str(item.get("id", "")) == law_id:
			law = item
			break
	if law.is_empty():
		return false
	var active: Array = state.get("active_laws", [])
	if active.has(law_id):
		active.erase(law_id)
	else:
		var cost := float(law.get("cost", 0.0))
		if float(state.get("resources", {}).get("gold", 0.0)) < cost:
			return false
		state["resources"]["gold"] = float(state["resources"]["gold"]) - cost
		active.append(law_id)
	state["active_laws"] = active
	return true
