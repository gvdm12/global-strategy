extends Node

func _ready() -> void:
	call_deferred("_run")

func _fail(message: String) -> void:
	push_error("HEADLESS CAMPAIGN TEST FAILED: " + message)
	get_tree().quit(1)

func _run() -> void:
	var game_state = get_node("/root/GameState")
	var historical = get_node("/root/Historical4X")
	print("TEST: start scenario")
	var profile := {
		"id": "DEU",
		"name": "Germany",
		"map_name": "Germany",
		"capital": "Berlin",
		"population": 83000000,
		"area_km2": 357000,
		"economy": {"gdp_usd": 400000000000.0, "gdp_year": 1936},
		"gameplay": {"development": 65, "industry": 70, "stability": 60}
	}
	game_state.start_new_game(profile, [])
	if not historical.initialized:
		_fail("Scenario campaign did not initialize")
		return
	if game_state.campaign_state.is_empty():
		_fail("Canonical campaign state is empty")
		return
	if game_state.campaign_state.get("provinces", []).is_empty():
		_fail("Scenario provinces did not load")
		return

	print("TEST: advance 12 monthly turns")
	var initial_turn := int(game_state.campaign_state.get("turn", 0))
	for _index in range(12):
		game_state.advance_turn()
	if int(game_state.campaign_state.get("turn", 0)) != initial_turn + 12:
		_fail("12 strategic turns did not advance")
		return
	if int(game_state.current_day) != 1:
		_fail("Strategic clock must not simulate individual days")
		return

	print("TEST: save and reload")
	if not game_state.save_game():
		_fail("Save failed")
		return
	var saved_turn := int(game_state.campaign_state.get("turn", 0))
	# Mutate without emitting state_changed, so autosave cannot overwrite the checkpoint.
	game_state.campaign_state["turn"] = saved_turn + 1
	game_state.current_turn = saved_turn + 1
	if not game_state.load_game():
		_fail("Load failed")
		return
	if int(game_state.campaign_state.get("turn", 0)) != saved_turn:
		_fail("Save/load did not restore the turn")
		return
	if game_state.campaign_state != historical.state:
		_fail("GameState and Historical4X do not share the canonical state")
		return

	print("HEADLESS CAMPAIGN TESTS: PASS")
	get_tree().quit(0)
