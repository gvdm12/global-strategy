extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _inside(rect: Rect2, viewport_size: Vector2i) -> bool:
	return rect.position.x >= -1.0 and rect.position.y >= -1.0 and rect.end.x <= float(viewport_size.x) + 1.0 and rect.end.y <= float(viewport_size.y) + 1.0

func _run() -> void:
	var world_map_data = root.get_node("WorldMapData")
	var game_state = root.get_node("GameState")
	var historical = root.get_node("Historical4X")
	world_map_data.ensure_loaded()
	game_state.pending_scenario_id = "world_1936"
	historical._load_data()
	var profile := {
		"id": "DE", "iso3": "DEU", "name": "Germany", "map_name": "Germany",
		"capital": "Berlin", "population": 83000000, "area_km2": 357000,
		"gameplay": {"development": 65, "industry": 70, "stability": 60}
	}
	game_state.start_new_game(profile, world_map_data.country_profiles)
	if not historical.initialized:
		push_error("UI layout test could not initialize the 1936 campaign.")
		quit(1)
		return

	var test_viewport := SubViewport.new()
	test_viewport.disable_3d = true
	test_viewport.size = Vector2i(1280, 720)
	root.add_child(test_viewport)
	var screen := load("res://GameScreen.tscn").instantiate() as Control
	test_viewport.add_child(screen)
	await process_frame
	screen.call("_show_page", "Историческая 4X")
	screen.call("_ensure_map_context_panel")
	var context := screen.get("map_context_panel") as Control
	var navigation := screen.get_node("NavigationPanel") as Control
	var page_panel := screen.get_node("PagePanel") as Control
	navigation.show()
	page_panel.show()
	context.show()

	for resolution in [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		test_viewport.size = resolution
		await process_frame
		screen.call("_position_map_context_panel")
		for node_name in ["TopStatusBar", "NavigationPanel", "PagePanel", "BottomNavigationPanel", "AdvanceTurnButton", "MapModesPanel", "EventNotificationPanel", "ZoomPanel", "MapContextPanel"]:
			var node: Control = context if node_name == "MapContextPanel" else screen.get_node_or_null(node_name) as Control
			if node == null or not _inside(node.get_global_rect(), resolution):
				print("UI DEBUG %s rect=%s viewport=%s" % [node_name, str(node.get_global_rect()) if node != null else "null", str(resolution)])
				push_error("UI element %s is outside viewport %s" % [node_name, resolution])
				quit(1)
				return
		if context.get_global_rect().intersects(page_panel.get_global_rect()) or context.get_global_rect().intersects(navigation.get_global_rect()):
			push_error("Map context popup overlaps navigation or page panel at %s" % resolution)
			quit(1)
			return
		var page_rect := page_panel.get_global_rect()
		for child in page_panel.find_children("*", "Control", true, false):
			var child_control := child as Control
			if child_control == null or not child_control.visible or child_control.size.x <= 0.0:
				continue
			var ancestor := child_control.get_parent()
			var belongs_to_popup := false
			while ancestor != null and ancestor != page_panel:
				if ancestor is PopupMenu or ancestor is PopupPanel or ancestor is Window:
					belongs_to_popup = true
					break
				ancestor = ancestor.get_parent()
			if belongs_to_popup:
				continue
			var child_rect := child_control.get_global_rect()
			if child_rect.position.x < page_rect.position.x - 1.0 or child_rect.end.x > page_rect.end.x + 1.0:
				push_error("Historical 4X page child %s exceeds panel width at %s" % [child_control.name, resolution])
				quit(1)
				return
		var bottom_nav := screen.get_node("BottomNavigationPanel") as Control
		var advance := screen.get_node("AdvanceTurnButton") as Control
		if bottom_nav.get_global_rect().intersects(advance.get_global_rect()):
			push_error("Bottom navigation overlaps the next-turn button at %s" % resolution)
			quit(1)
			return
		for label_name in ["top_stats", "income_stats", "diplomacy_stats", "stability_stats", "prestige_stats", "date_label"]:
			var stat_label := screen.get(label_name) as Label
			if stat_label == null or stat_label.tooltip_text.is_empty():
				push_error("Top bar statistic %s has no tooltip" % label_name)
				quit(1)
				return
		print("UI LAYOUT PASS: %dx%d" % [resolution.x, resolution.y])

	var outcome_state: Dictionary = historical.state
	outcome_state["outcome"] = "victory"
	outcome_state["victory_reason"] = "Headless layout test"
	screen.call("_refresh_current_page")
	await process_frame
	var outcome_panel := screen.get_node_or_null("CampaignOutcomePanel") as Control
	var advance_button := screen.get_node("AdvanceTurnButton") as Button
	if outcome_panel == null or not _inside(outcome_panel.get_global_rect(), test_viewport.size):
		push_error("Campaign outcome screen is outside the viewport")
		quit(1)
		return
	if not advance_button.disabled:
		push_error("Next-turn button remained enabled after campaign victory")
		quit(1)
		return
	outcome_state["outcome"] = ""
	screen.call("_refresh_current_page")
	await process_frame
	if outcome_panel.visible or advance_button.disabled:
		push_error("Campaign outcome screen did not reset after outcome cleared")
		quit(1)
		return
	var peace_campaign: Dictionary = root.get_node("Historical4X").get("state")
	var peace_player_id := str(peace_campaign.get("player_id", ""))
	var peace_target_id := ""
	var occupied_for_offer := false
	for relation_value in peace_campaign.get("relations", []):
		if typeof(relation_value) != TYPE_DICTIONARY:
			continue
		var candidate_id := str(relation_value.get("id", ""))
		if candidate_id.is_empty() or candidate_id == peace_player_id:
			continue
		for province_value in peace_campaign.get("provinces", []):
			if typeof(province_value) == TYPE_DICTIONARY and str(province_value.get("owner", "")) == candidate_id:
				peace_target_id = candidate_id
				relation_value["status"] = "war"
				relation_value["peace_offer"] = {}
				province_value["occupied_by"] = peace_player_id
				occupied_for_offer = true
				break
		if occupied_for_offer:
			break
	if peace_target_id.is_empty() or not occupied_for_offer:
		push_error("Peace offer UI test could not prepare an occupied foreign province")
		quit(1)
		return
	screen.call("_offer_4x_peace", peace_target_id)
	await process_frame
	var peace_panel := screen.get_node_or_null("PeaceOfferPanel") as Control
	if peace_panel == null or not _inside(peace_panel.get_global_rect(), test_viewport.size):
		push_error("Peace offer panel is outside the viewport")
		quit(1)
		return
	var peace_checks: Array = screen.get("peace_offer_checks")
	if peace_checks.is_empty():
		push_error("Peace offer panel did not list occupied provinces")
		quit(1)
		return
	peace_checks[0].button_pressed = true
	screen.call("_refresh_peace_offer_controls")
	if (screen.get("peace_offer_send") as Button).disabled:
		push_error("Selecting an occupied province did not enable the annexation offer")
		quit(1)
		return
	peace_campaign["diplomacy_points"] = 0
	screen.call("_refresh_peace_offer_controls")
	if not (screen.get("peace_offer_send") as Button).disabled:
		push_error("Peace offer remained enabled without the required diplomacy points")
		quit(1)
		return
	peace_campaign["diplomacy_points"] = 10
	screen.call("_refresh_peace_offer_controls")
	peace_panel.hide()
	print("UI responsive layout, outcome screen and peace selection: PASS")
	quit(0)
