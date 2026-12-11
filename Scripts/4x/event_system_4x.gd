extends RefCounted
class_name EventSystem4X

static func process_month(state: Dictionary, data: Dictionary) -> Dictionary:
	var year := int(state.get("year", 1936))
	var month := int(state.get("month", 1))
	var key := "%04d-%02d" % [year, month]
	var fired: Array = state.get("fired_events", [])
	var events: Array = data.get("events", [])

	# Dated historical events have priority and always fire on their scenario date.
	for event_value in events:
		if typeof(event_value) != TYPE_DICTIONARY:
			continue
		var event: Dictionary = event_value
		var event_id := str(event.get("id", ""))
		if event_id.is_empty() or fired.has(event_id):
			continue
		if str(event.get("date", "")) == key:
			return _queue_event(state, event, fired)

	# Conditional events are evaluated before random flavour events.
	for event_value in events:
		if typeof(event_value) != TYPE_DICTIONARY:
			continue
		var event: Dictionary = event_value
		var event_id := str(event.get("id", ""))
		if event_id.is_empty() or fired.has(event_id) or not bool(event.get("conditional", false)):
			continue
		if _conditions_match(state, event.get("conditions", {})):
			var chance := clampi(int(event.get("chance", 100)), 0, 100)
			var roll := posmod(absi(hash(event_id + ":" + str(state.get("turn", 1)))), 100)
			if roll < chance:
				return _queue_event(state, event, fired)

	var random_events: Array = []
	for event_value in events:
		if typeof(event_value) == TYPE_DICTIONARY:
			var event: Dictionary = event_value
			if bool(event.get("random", false)) and not fired.has(str(event.get("id", ""))):
				random_events.append(event)
	if not random_events.is_empty():
		var roll := posmod(absi(hash(str(state.get("turn", 1)) + ":random-event")), 100)
		if roll < 8:
			var chosen: Dictionary = random_events[roll % random_events.size()]
			return _queue_event(state, chosen, fired)
	return {}

static func _queue_event(state: Dictionary, event: Dictionary, fired: Array) -> Dictionary:
	var event_id := str(event.get("id", ""))
	if not event_id.is_empty() and not fired.has(event_id):
		fired.append(event_id)
	state["fired_events"] = fired
	var queued := event.duplicate(true)
	queued["triggered_year"] = int(state.get("year", 1936))
	queued["triggered_month"] = int(state.get("month", 1))
	state["pending_event"] = queued
	return queued

static func _conditions_match(state: Dictionary, conditions_value: Variant) -> bool:
	if typeof(conditions_value) != TYPE_DICTIONARY:
		return false
	var conditions: Dictionary = conditions_value
	var resources: Dictionary = state.get("resources", {})
	if conditions.has("min_gold") and float(resources.get("gold", 0.0)) < float(conditions["min_gold"]):
		return false
	if conditions.has("min_food") and float(resources.get("food", 0.0)) < float(conditions["min_food"]):
		return false
	if conditions.has("max_food") and float(resources.get("food", 0.0)) > float(conditions["max_food"]):
		return false
	if conditions.has("min_materials") and float(resources.get("materials", 0.0)) < float(conditions["min_materials"]):
		return false
	if conditions.has("max_materials") and float(resources.get("materials", 0.0)) > float(conditions["max_materials"]):
		return false
	if conditions.has("min_science") and float(state.get("science", 0.0)) < float(conditions["min_science"]):
		return false
	if conditions.has("max_gold") and float(resources.get("gold", 0.0)) > float(conditions["max_gold"]):
		return false
	if conditions.has("min_stability") and int(state.get("stability", 0)) < int(conditions["min_stability"]):
		return false
	if conditions.has("max_stability") and int(state.get("stability", 0)) > int(conditions["max_stability"]):
		return false
	if conditions.has("min_prestige") and int(state.get("prestige", 0)) < int(conditions["min_prestige"]):
		return false
	if conditions.has("min_owned_provinces") and int(state.get("owned_provinces", 0)) < int(conditions["min_owned_provinces"]):
		return false
	if conditions.has("era") and str(state.get("era", "")) != str(conditions["era"]):
		return false
	if conditions.has("at_war"):
		var at_war := false
		for relation_value in state.get("relations", []):
			if typeof(relation_value) == TYPE_DICTIONARY and str(relation_value.get("status", "peace")) == "war":
				at_war = true
				break
		if at_war != bool(conditions["at_war"]):
			return false
	return true

static func resolve(state: Dictionary, option_index: int) -> bool:
	var event: Dictionary = state.get("pending_event", {})
	if event.is_empty():
		return false
	var options: Array = event.get("options", [])
	if option_index < 0 or option_index >= options.size():
		return false
	var option_value = options[option_index]
	if typeof(option_value) != TYPE_DICTIONARY:
		return false
	var effects: Dictionary = option_value.get("effects", {})
	var resources: Dictionary = state.get("resources", {})
	for key in ["gold", "food", "materials", "oil", "coal"]:
		if effects.has(key):
			resources[key] = maxf(0.0, float(resources.get(key, 0.0)) + float(effects[key]))
	state["resources"] = resources
	if effects.has("stability"):
		state["stability"] = clampi(int(state.get("stability", 0)) + int(effects["stability"]), -3, 3)
	if effects.has("prestige"):
		state["prestige"] = int(state.get("prestige", 0)) + int(effects["prestige"])
	if effects.has("science"):
		state["science"] = maxf(0.0, float(state.get("science", 0.0)) + float(effects["science"]))
	if effects.has("population"):
		state["population"] = maxf(0.0, float(state.get("population", 0.0)) + float(effects["population"]))
	var faction_effects: Dictionary = effects.get("factions", {})
	var factions: Dictionary = state.get("factions", {})
	for faction_id in faction_effects.keys():
		factions[faction_id] = clampf(float(factions.get(faction_id, 0.0)) + float(faction_effects[faction_id]), 0.0, 100.0)
	state["factions"] = factions
	if effects.has("relation_trust"):
		var trust_delta := int(effects["relation_trust"])
		var relations: Array = state.get("relations", [])
		for index in range(relations.size()):
			if typeof(relations[index]) == TYPE_DICTIONARY:
				var relation: Dictionary = relations[index]
				relation["trust"] = clampi(int(relation.get("trust", 50)) + trust_delta, 0, 100)
				relations[index] = relation
		state["relations"] = relations
	state["last_event_report"] = str(event.get("name", "Событие")) + ": " + str(option_value.get("text", "Решение принято"))
	state["pending_event"] = {}
	return true
