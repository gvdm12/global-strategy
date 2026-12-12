extends Node

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var game_state = get_node("/root/GameState")
	var historical = get_node("/root/Historical4X")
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
	assert(historical.initialized, "Scenario campaign did not initialize")
	assert(not game_state.campaign_state.is_empty(), "Canonical campaign state is empty")
	assert(game_state.campaign_state.get("provinces", []).size() > 0, "Scenario provinces did not load")

	var initial_turn := int(game_state.campaign_state.get("turn", 0))
	for _index in range(12):
		game_state.advance_turn()
	assert(int(game_state.campaign_state.get("turn", 0)) == initial_turn + 12, "12 strategic turns did not advance")
	assert(int(game_state.current_day) == 1, "Strategic clock must not simulate individual days")

	assert(game_state.save_game(), "Save failed")
	var saved_turn := int(game_state.campaign_state.get("turn", 0))
	game_state.advance_turn()
	assert(game_state.load_game(), "Load failed")
	assert(int(game_state.campaign_state.get("turn", 0)) == saved_turn, "Save/load did not restore the turn")
	assert(game_state.campaign_state == historical.state, "GameState and Historical4X do not share the canonical state")

	print("HEADLESS CAMPAIGN TESTS: PASS")
	get_tree().quit(0)
