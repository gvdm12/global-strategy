extends RefCounted
class_name EventSystem4X

static func process_month(state: Dictionary, data: Dictionary) -> Dictionary:
	var year := int(state.get("year", 1936))
	var month := int(state.get("month", 1))
	var key := "%04d-%02d" % [year, month]
	var fired: Array = state.get("fired_events", [])
	for event_value in data.get("events", []):
		if typeof(event_value) != TYPE_DICTIONARY:
			continue
		var event: Dictionary = event_value
		var event_id := str(event.get("id", ""))
		if fired.has(event_id):
			continue
		if str(event.get("date", "")) == key:
			fired.append(event_id)
			state["fired_events"] = fired
			state["pending_event"] = event.duplicate(true)
			return event
	var random_events: Array = []
	for event_value in data.get("events", []):
		if typeof(event_value) == TYPE_DICTIONARY and bool(event_value.get("random", false)) and not fired.has(str(event_value.get("id", ""))):
			random_events.append(event_value)
	if not random_events.is_empty() and randi() % 100 < 8:
		var chosen: Dictionary = random_events[randi() % random_events.size()]
		fired.append(str(chosen.get("id", "")))
		state["fired_events"] = fired
		state["pending_event"] = chosen.duplicate(true)
		return chosen
	return {}

static func resolve(state: Dictionary, option_index: int) -> bool:
	var event: Dictionary = state.get("pending_event", {})
	if event.is_empty():
		return false
	var options: Array = event.get("options", [])
	if option_index < 0 or option_index >= options.size():
		return false
	var effects: Dictionary = options[option_index].get("effects", {})
	for key in effects.keys():
		if key == "gold" or key == "food" or key == "materials":
			state["resources"][key] = float(state["resources"].get(key, 0.0)) + float(effects[key])
		elif key == "stability":
			state["stability"] = clampi(int(state.get("stability", 0)) + int(effects[key]), -3, 3)
		elif key == "prestige":
			state["prestige"] = int(state.get("prestige", 0)) + int(effects[key])
	state["pending_event"] = {}
	return true
