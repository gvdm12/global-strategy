extends RefCounted
class_name TurnManager4X

const SOCIAL_SCRIPT = preload("res://Scripts/4x/social_4x.gd")

static func advance(state: Dictionary, data: Dictionary) -> void:
	Politics4X.process_month(state, data)
	Economy4X.process_month(state, data)
	SOCIAL_SCRIPT.process_month(state, data)
	Research4X.process_month(state, data)
	Diplomacy4X.process_month(state, data)
	Military4X.process_month(state, data)
	AI4X.process_month(state, data)
	EventSystem4X.process_month(state, data)
	state["turn"] = int(state.get("turn", 1)) + 1
	state["month"] = int(state.get("month", 1)) + 1
	if int(state["month"]) > 12:
		state["month"] = 1
		state["year"] = int(state.get("year", 1936)) + 1
