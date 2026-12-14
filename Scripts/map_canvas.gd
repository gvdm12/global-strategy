extends Control

signal country_selected(country_name: String)
signal regions_loaded(country_name: String, regions: Array)
signal region_selected(region_id: String, region_name: String)
signal empty_space_clicked
signal historical_province_selected(province_id: String, province_name: String)

const PROFILES_PATH := "res://Data/world_country_profiles.json"
const MAP_RENDERER_SCRIPT = preload("res://Scripts/map_renderer.gd")
const LAND_PALETTE: Array[Color] = [
	Color("#9fbd8b"), Color("#c9a477"), Color("#8faec4"), Color("#c58c78"),
	Color("#b7a0c9"), Color("#d0bd78"), Color("#78aaa0"), Color("#c58d9b"),
	Color("#a6b9d1"), Color("#b5a16f"), Color("#7fa58a"), Color("#c49d72"),
	Color("#8da8a0"), Color("#bd8c70"), Color("#a5ad78"), Color("#b99bb1"),
	Color("#8fa6c0"), Color("#c7b08b"), Color("#86a88e"), Color("#c58b83"),
	Color("#9bb6a9"), Color("#d0a76e"), Color("#879db5"), Color("#b2a07c"),
	Color("#91ad78"), Color("#c28c9a"), Color("#7fa7b4"), Color("#c0a184"),
	Color("#9caa85"), Color("#b18ca8"), Color("#d0b77e"), Color("#819e8d")
]

var zoom_level: float = 1.0
const MIN_ZOOM := 1.0
const MAX_ZOOM := 5.0
var map_offset := Vector2.ZERO
var dragging := false
var press_position := Vector2.ZERO
var last_mouse_position := Vector2.ZERO
var country_shapes: Array[Dictionary] = []
var country_spatial_grid: Dictionary = {}
var country_label_data: Array[Dictionary] = []
const MAP_GRID_COLUMNS := 36
const MAP_GRID_ROWS := 18
const MAP_TEXTURE_SIZE := Vector2(2400.0, 1200.0)
var city_points: Array[Dictionary] = []
var capital_points: Array[Dictionary] = []
var map_loaded := false
var map_viewport: SubViewport
var map_texture: ViewportTexture
var selected_country := ""
var map_mode := "political"
var country_metrics: Dictionary = {}
var game_state: Node
var selected_historical_province_id := ""
var initialized_region_countries: Dictionary = {}
var province_indices_by_country: Dictionary = {}
var campaign_province_by_id: Dictionary = {}
var campaign_owner_colors_cache: Dictionary = {}
var label_size_cache: Dictionary = {}
var labels_ready := true
var label_settle_timer: Timer
var debug_overlay_enabled := false
var frame_time_ms := 0.0
var last_signal_handler_ms := 0.0
var draw_call_count := 0


func _number_or(value: Variant, fallback: float = 0.0) -> float:
	var value_type := typeof(value)
	if value_type == TYPE_INT or value_type == TYPE_FLOAT:
		return value
	if value_type == TYPE_STRING:
		var text_value: String = value
		if text_value.is_valid_float():
			return text_value.to_float()
	return fallback

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	game_state = get_node_or_null("/root/GameState")
	WorldMapData.ensure_loaded()
	country_shapes = WorldMapData.country_shapes
	country_spatial_grid = WorldMapData.country_spatial_grid
	country_label_data = WorldMapData.country_label_data
	city_points = WorldMapData.city_points
	capital_points = WorldMapData.capital_points
	map_loaded = WorldMapData.map_loaded
	if not WorldMapData.provinces_loaded:
		push_error("Локальная база провинций не загружена. Проверьте Data/world_provinces.json.")
	_build_country_province_index()
	_load_profile_metrics()
	label_settle_timer = Timer.new()
	label_settle_timer.one_shot = true
	label_settle_timer.wait_time = 0.18
	label_settle_timer.timeout.connect(_on_labels_settled)
	add_child(label_settle_timer)
	if game_state != null and not game_state.ui_dirty.is_connected(_refresh_map_metrics):
		game_state.ui_dirty.connect(_refresh_map_metrics)
	if game_state != null and not game_state.province_owner_changed.is_connected(_refresh_changed_province_shapes):
		game_state.province_owner_changed.connect(_refresh_changed_province_shapes)
	if game_state != null and not game_state.turn_ended.is_connected(_on_turn_ended):
		game_state.turn_ended.connect(_on_turn_ended)
	call_deferred("_create_cached_map")
	call_deferred("_refresh_historical_province_shapes")

func _load_profile_metrics() -> void:
	if not FileAccess.file_exists(PROFILES_PATH):
		return
	var file := FileAccess.open(PROFILES_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var profiles: Array = parsed.get("profiles", [])
	var max_population := 1.0
	for profile in profiles:
		if typeof(profile) == TYPE_DICTIONARY:
			max_population = maxf(max_population, _number_or(profile.get("population", null), 0.0))
	for profile in profiles:
		if typeof(profile) != TYPE_DICTIONARY:
			continue
		var map_name := str(profile.get("map_name", profile.get("name", "")))
		var country_id := str(profile.get("id", ""))
		var gameplay_value = profile.get("gameplay", {})
		var gameplay: Dictionary = gameplay_value if typeof(gameplay_value) == TYPE_DICTIONARY else {}
		var population := _number_or(profile.get("population", null), 0.0)
		var development := _number_or(gameplay.get("development", null), 45.0)
		var industry := _number_or(gameplay.get("industry", null), 40.0)
		var world_state: Dictionary = game_state.world_states.get(country_id, {})
		if not world_state.is_empty():
			population = _number_or(world_state.get("population", population), population)
			development = _number_or(world_state.get("development", development), development)
			industry = _number_or(world_state.get("industry", industry), industry)
		var population_index := 0.0
		if population > 0.0:
			population_index = clampf(log(population + 1.0) / log(max_population + 1.0) * 100.0, 0.0, 100.0)
		country_metrics[map_name] = {
			"population": population_index,
			"population_raw": population,
			"development": development,
			"economy": development * 0.45 + industry * 0.55,
			"diplomacy": 50.0
		}
	_refresh_map_metrics()

func _set_country_metric(metrics: Dictionary, key: String, value: float) -> bool:
	var changed := not metrics.has(key) or not is_equal_approx(float(metrics.get(key, 0.0)), value)
	metrics[key] = value
	return changed

func _refresh_map_metrics() -> void:
	var handler_started_usec := Time.get_ticks_usec()
	if game_state == null or game_state.country_state == null:
		return
	var metrics_changed := false
	for profile in game_state.country_profiles:
		if typeof(profile) != TYPE_DICTIONARY:
			continue
		var country_id := str(profile.get("id", ""))
		var map_name := str(profile.get("map_name", profile.get("name", "")))
		var world_state: Dictionary = game_state.world_states.get(country_id, {})
		if world_state.is_empty():
			continue
		var metrics: Dictionary = country_metrics.get(map_name, {})
		metrics_changed = _set_country_metric(metrics, "population_raw", _number_or(world_state.get("population", metrics.get("population_raw", 0)), 0.0)) or metrics_changed
		metrics_changed = _set_country_metric(metrics, "development", _number_or(world_state.get("development", metrics.get("development", 45.0)), 45.0)) or metrics_changed
		metrics_changed = _set_country_metric(metrics, "economy", _number_or(world_state.get("economy_index", metrics.get("economy", 45.0)), 45.0)) or metrics_changed
		country_metrics[map_name] = metrics
		country_metrics[country_id] = metrics
	for relation in game_state.relations:
		var relation_id := str(relation.get("id", ""))
		var relation_map_name := str(relation.get("map_name", ""))
		var relation_metrics: Dictionary = country_metrics.get(relation_id, country_metrics.get(relation_map_name, {}))
		if not relation_metrics.is_empty():
			metrics_changed = _set_country_metric(relation_metrics, "diplomacy", _number_or(relation.get("relation", relation.get("trust", 50)), 50.0)) or metrics_changed
			country_metrics[relation_id] = relation_metrics
			if not relation_map_name.is_empty():
				country_metrics[relation_map_name] = relation_metrics
	var own_name := str(game_state.country_profile.get("map_name", game_state.country_state.country_name))
	var own_id := str(game_state.country_state.country_id)
	var own_population := _number_or(game_state.country_state.population, 0.0)
	var max_population := maxf(1.0, own_population)
	for metrics_value in country_metrics.values():
		if typeof(metrics_value) == TYPE_DICTIONARY:
			max_population = maxf(max_population, _number_or(metrics_value.get("population_raw", null), 0.0))
	for metric_key in country_metrics.keys():
		var metrics: Dictionary = country_metrics[metric_key]
		var raw_population := _number_or(metrics.get("population_raw", null), 0.0)
		metrics_changed = _set_country_metric(metrics, "population", clampf(log(raw_population + 1.0) / log(max_population + 1.0) * 100.0, 0.0, 100.0)) or metrics_changed
		country_metrics[metric_key] = metrics
	var own_metrics: Dictionary = country_metrics.get(own_name, {})
	metrics_changed = _set_country_metric(own_metrics, "population_raw", own_population) or metrics_changed
	metrics_changed = _set_country_metric(own_metrics, "population", clampf(log(own_population + 1.0) / log(max_population + 1.0) * 100.0, 0.0, 100.0)) or metrics_changed
	metrics_changed = _set_country_metric(own_metrics, "development", _number_or(game_state.country_state.development, 0.0)) or metrics_changed
	metrics_changed = _set_country_metric(own_metrics, "economy", _number_or(game_state.country_state.development, 0.0) * 0.45 + _number_or(game_state.country_state.industry, 0.0) * 0.55) or metrics_changed
	metrics_changed = _set_country_metric(own_metrics, "diplomacy", 100.0) or metrics_changed
	country_metrics[own_name] = own_metrics
	country_metrics[own_id] = own_metrics
	if metrics_changed and map_viewport != null and map_viewport.get_child_count() > 0 and map_mode != "political" and map_mode != "ownership":
		var renderer = map_viewport.get_child(0)
		renderer.call("refresh_map_metrics", country_metrics)
		map_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	# Province-state updates are driven only by the narrow ownership signal.
	last_signal_handler_ms = float(Time.get_ticks_usec() - handler_started_usec) / 1000.0

func set_map_mode(mode: String) -> void:
	map_mode = mode
	if map_viewport != null and map_viewport.get_child_count() > 0:
		var renderer = map_viewport.get_child(0)
		renderer.call("set_map_mode", map_mode)
		if map_mode != "political" and map_mode != "ownership":
			renderer.call("refresh_map_metrics", country_metrics)
		if map_mode == "war":
			_refresh_historical_province_shapes()
		map_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()

func _create_cached_map() -> void:
	if not map_loaded:
		queue_redraw()
		return
	if map_viewport != null and is_instance_valid(map_viewport):
		queue_redraw()
		return
	var map_size := _get_map_size()
	var shapes_for_renderer: Array[Dictionary] = []
	var provinces_for_renderer: Array[Dictionary] = []
	if WorldMapData.province_id_map_loaded:
		# The ID texture supplies all province fills and borders; avoid triangulating 3,500 polygons.
		provinces_for_renderer = WorldMapData.provinces
	else:
		shapes_for_renderer = WorldMapData.get_render_shapes(map_size)
		provinces_for_renderer = WorldMapData.get_province_render_shapes(map_size)
	map_viewport = SubViewport.new()
	# Render only the visible screen area. The ID texture is sampled at display
	# resolution, so zooming to 5x never upscales a pre-rendered 2400x1200 map.
	map_viewport.size = Vector2i(maxi(1, roundi(size.x)), maxi(1, roundi(size.y)))
	map_viewport.transparent_bg = true
	map_viewport.disable_3d = true
	map_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(map_viewport)
	var renderer := Node2D.new()
	renderer.set_script(MAP_RENDERER_SCRIPT)
	renderer.set("map_size", map_size)
	renderer.set("render_shapes", shapes_for_renderer)
	renderer.set("province_shapes", provinces_for_renderer)
	renderer.set("province_states", _build_initial_campaign_province_states())
	renderer.set("owner_colors", _campaign_owner_colors())
	renderer.set("map_metrics", country_metrics)
	renderer.set("map_mode", map_mode)
	map_viewport.add_child(renderer)
	map_texture = map_viewport.get_texture()
	_update_map_renderer_transform()
	_refresh_historical_province_shapes()
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#183343"))
	if map_texture == null:
		draw_string(ThemeDB.fallback_font, Vector2(30, 60), "Загрузка карты стран...", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("#f0e8d2"))
		return

	var map_size := _get_map_size()
	var base_scale := _get_base_map_scale()
	var map_scale := base_scale * zoom_level
	var transformed_size := map_size * map_scale
	var transform_origin := (size - transformed_size) * 0.5 + map_offset
	draw_texture_rect(map_texture, Rect2(Vector2.ZERO, size), false)

	draw_set_transform(transform_origin, 0.0, Vector2.ONE * map_scale)
	_draw_historical_province_overlay(map_size, map_scale)
	if selected_country != "":
		var selected_shape = _get_country_shape(selected_country)
		if not selected_shape.is_empty():
			var selected_points := PackedVector2Array()
			for p in selected_shape["points"]:
				selected_points.append(Vector2(
					(p.x + 180.0) / 360.0 * map_size.x,
					(90.0 - p.y) / 180.0 * map_size.y
				))
			selected_points.append(selected_points[0])
			draw_polyline(selected_points, Color("#fff0b0"), 2.8 / map_scale, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	_draw_place_labels(map_size, transform_origin)
	_draw_army_markers(map_size, transform_origin)
	_draw_minimap(map_size, transform_origin, map_scale)
	draw_call_count = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	if debug_overlay_enabled:
		_draw_performance_overlay()



func _campaign_owner_colors(changed_ids: Array = []) -> Dictionary:
	if campaign_owner_colors_cache.is_empty():
		campaign_owner_colors_cache = WorldMapData.country_color_by_iso2.duplicate()
	if Historical4X.initialized:
		if changed_ids.is_empty():
			for province_value in Historical4X.state.get("provinces", []):
				if typeof(province_value) == TYPE_DICTIONARY:
					_ensure_campaign_owner_color(str(province_value.get("owner", "")))
		else:
			for province_id_value in changed_ids:
				var province: Dictionary = campaign_province_by_id.get(str(province_id_value), {})
				_ensure_campaign_owner_color(str(province.get("owner", "")))
	return campaign_owner_colors_cache

func _build_initial_campaign_province_states() -> Dictionary:
	var states: Dictionary = {}
	if not Historical4X.initialized:
		return states
	_rebuild_campaign_province_index()
	var countries_at_war: Dictionary = {}
	var player_id := str(Historical4X.state.get("player_id", ""))
	for relation_value in Historical4X.state.get("relations", []):
		if typeof(relation_value) == TYPE_DICTIONARY and str(relation_value.get("status", "")) == "war":
			countries_at_war[str(relation_value.get("id", ""))] = true
	if not countries_at_war.is_empty():
		countries_at_war[player_id] = true
	for province_id_value in campaign_province_by_id.keys():
		var province_id := str(province_id_value)
		var province: Dictionary = campaign_province_by_id[province_id]
		states[province_id] = {
			"owner": str(province.get("owner", "")),
			"owner_unknown": bool(province.get("owner_unknown", false)),
			"occupied_by": str(province.get("occupied_by", "")),
			"under_siege": bool(province.get("under_siege", false)),
			"development": float(province.get("development", 45.0)),
			"at_war": countries_at_war.has(str(province.get("owner", "")))
		}
	return states

func _ensure_campaign_owner_color(owner_id: String) -> void:
	if owner_id.is_empty():
		return
	var hue := float(posmod(owner_id.hash(), 360)) / 360.0
	var fallback: Color = campaign_owner_colors_cache.get(owner_id, Color.from_hsv(hue, 0.38, 0.84))
	var scenario_id := str(Historical4X.state.get("scenario_id", "")) if Historical4X.initialized else ""
	campaign_owner_colors_cache[owner_id] = ScenarioNames.country_color(owner_id, fallback, scenario_id)

func _refresh_historical_province_shapes(changed_ids: Array = []) -> void:
	if map_viewport == null or map_viewport.get_child_count() == 0 or not Historical4X.initialized:
		queue_redraw()
		return
	if campaign_province_by_id.is_empty():
		_rebuild_campaign_province_index()
	var countries_at_war: Dictionary = {}
	var player_id := str(Historical4X.state.get("player_id", ""))
	for relation_value in Historical4X.state.get("relations", []):
		if typeof(relation_value) == TYPE_DICTIONARY and str(relation_value.get("status", "")) == "war":
			countries_at_war[str(relation_value.get("id", ""))] = true
	if not countries_at_war.is_empty():
		countries_at_war[player_id] = true
	var province_ids: Array = changed_ids
	if province_ids.is_empty():
		province_ids = campaign_province_by_id.keys()
	var renderer = map_viewport.get_child(0)
	var states: Dictionary = renderer.get("province_states")
	var dirty_ids: Array[String] = []
	for province_id_value in province_ids:
		var province_id := str(province_id_value)
		var province_value = campaign_province_by_id.get(province_id, null)
		if typeof(province_value) != TYPE_DICTIONARY:
			continue
		var province: Dictionary = province_value
		var next_state := {
			"owner": str(province.get("owner", "")),
			"owner_unknown": bool(province.get("owner_unknown", false)),
			"occupied_by": str(province.get("occupied_by", "")),
			"under_siege": bool(province.get("under_siege", false)),
			"development": float(province.get("development", 45.0)),
			"at_war": countries_at_war.has(str(province.get("owner", "")))
		}
		var old_state: Dictionary = states.get(province_id, {})
		if not changed_ids.is_empty() or old_state != next_state:
			states[province_id] = next_state
			dirty_ids.append(province_id)
	if dirty_ids.is_empty():
		return
	renderer.set("province_states", states)
	renderer.set("owner_colors", _campaign_owner_colors(dirty_ids))
	renderer.set("map_metrics", country_metrics)
	renderer.call("update_province_overlays", states, dirty_ids)
	map_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()

func _rebuild_campaign_province_index() -> void:
	campaign_province_by_id.clear()
	for province_value in Historical4X.state.get("provinces", []):
		if typeof(province_value) == TYPE_DICTIONARY:
			var province: Dictionary = province_value
			campaign_province_by_id[str(province.get("id", ""))] = province

func _on_turn_ended() -> void:
	# War overlays also depend on siege/occupation flags, not only ownership.
	if map_mode == "war":
		_refresh_historical_province_shapes()
	queue_redraw()

func _refresh_changed_province_shapes(province_ids: Array) -> void:
	var started := Time.get_ticks_usec()
	_refresh_historical_province_shapes(province_ids)
	last_signal_handler_ms = float(Time.get_ticks_usec() - started) / 1000.0

func _draw_historical_province_overlay(map_size: Vector2, map_scale: float) -> void:
	if selected_historical_province_id.is_empty():
		return
	var province := WorldMapData.get_province_by_id(selected_historical_province_id)
	if province.is_empty():
		return
	var points: PackedVector2Array = province.get("points", PackedVector2Array())
	if points.size() < 3 or WorldMapData.province_id_map_loaded:
		# The ID shader already renders the selected province without CPU polygon work.
		return
	var screen_points := PackedVector2Array()
	for point in points:
		screen_points.append(Vector2((point.x + 180.0) / 360.0 * map_size.x, (90.0 - point.y) / 180.0 * map_size.y))
	draw_colored_polygon(screen_points, Color("#f3d37e", 0.18))
	var border := screen_points.duplicate()
	border.append(border[0])
	draw_polyline(border, Color("#18252d", 0.98), 4.2 / maxf(0.5, map_scale), true)
	draw_polyline(border, Color("#fff0ad", 1.0), 2.0 / maxf(0.5, map_scale), true)

func _draw_army_markers(map_size: Vector2, transform_origin: Vector2) -> void:
	if not Historical4X.initialized:
		return
	var font: Font = ThemeDB.fallback_font
	var stacks: Dictionary = {}
	for army_value in Historical4X.state.get("armies", []):
		if typeof(army_value) != TYPE_DICTIONARY:
			continue
		var army: Dictionary = army_value
		var location := str(army.get("location", ""))
		if location.is_empty():
			continue
		if not stacks.has(location):
			stacks[location] = {"owner": str(army.get("owner", "")), "troops": 0.0, "count": 0}
		var stack: Dictionary = stacks[location]
		stack["troops"] = float(stack.get("troops", 0.0)) + _number_or(army.get("troops", army.get("soldiers", army.get("strength", 0))), 0.0)
		stack["count"] = int(stack.get("count", 0)) + 1
		stacks[location] = stack
		var destination := str(army.get("destination", ""))
		if not destination.is_empty():
			var target := WorldMapData.get_province_by_id(destination)
			var source := WorldMapData.get_province_by_id(location)
			if not target.is_empty() and not source.is_empty():
				var source_center: Vector2 = source.get("center_point", Vector2.ZERO)
				var target_center: Vector2 = target.get("center_point", Vector2.ZERO)
				var source_point := _geographic_to_screen(source_center.x, source_center.y, map_size, transform_origin)
				var target_point := _geographic_to_screen(target_center.x, target_center.y, map_size, transform_origin)
				if _point_is_visible(source_point) or _point_is_visible(target_point):
					draw_line(source_point, target_point, Color("#26343c", 0.75), 2.0, true)
					draw_line(source_point, target_point, Color("#f1dfad", 0.92), 1.0, true)
	for province_id_value in stacks.keys():
		var province := WorldMapData.get_province_by_id(str(province_id_value))
		if province.is_empty():
			continue
		var center: Vector2 = province.get("center_point", Vector2.ZERO)
		var point := _geographic_to_screen(center.x, center.y, map_size, transform_origin)
		if not _point_is_visible(point):
			continue
		var stack: Dictionary = stacks[province_id_value]
		var owner_id := str(stack.get("owner", ""))
		var flag_text := ScenarioNames.flag_emoji(owner_id)
		var marker := Rect2(point + Vector2(-10, -9), Vector2(20, 17))
		draw_rect(marker.grow(1.5), Color("#202b30", 0.96))
		draw_rect(marker, Color("#e8e1cf", 0.94))
		draw_string(font, point + Vector2(-9, 3), flag_text, HORIZONTAL_ALIGNMENT_LEFT, 20.0, 12, Color("#202b30"))
		var troops := int(roundi(float(stack.get("troops", 0.0))))
		var count_text := str(troops) if troops > 0 else str(stack.get("count", 1))
		var label_size := font.get_string_size(count_text, HORIZONTAL_ALIGNMENT_CENTER, -1, 9)
		draw_rect(Rect2(point + Vector2(-label_size.x * 0.5 - 3, 8), Vector2(label_size.x + 6, 12)), Color("#202b30", 0.94))
		draw_string(font, point + Vector2(-label_size.x * 0.5, 17), count_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#fff5d8"))

func _draw_minimap(map_size: Vector2, transform_origin: Vector2, map_scale: float) -> void:
	if country_shapes.is_empty() or size.x < 420.0 or size.y < 300.0:
		return
	var mini_size := Vector2(190.0, 96.0)
	var mini_rect := Rect2(Vector2(size.x - mini_size.x - 18.0, 18.0), mini_size)
	draw_rect(mini_rect.grow(5.0), Color("#18262d", 0.94))
	draw_rect(mini_rect, Color("#527f9a"))
	for country in country_shapes:
		var points: PackedVector2Array = country.get("points", PackedVector2Array())
		if points.size() < 3:
			continue
		var mini_points := PackedVector2Array()
		for geo_point in points:
			mini_points.append(mini_rect.position + Vector2(
				(geo_point.x + 180.0) / 360.0 * mini_size.x,
				(90.0 - geo_point.y) / 180.0 * mini_size.y
			))
		var outline := mini_points.duplicate()
		outline.append(mini_points[0])
		draw_polyline(outline, country.get("color", Color("#aeb9c4")), 0.65, true)
	var visible_left := clampf((0.0 - transform_origin.x) / (map_size.x * map_scale), 0.0, 1.0)
	var visible_top := clampf((0.0 - transform_origin.y) / (map_size.y * map_scale), 0.0, 1.0)
	var visible_right := clampf((size.x - transform_origin.x) / (map_size.x * map_scale), 0.0, 1.0)
	var visible_bottom := clampf((size.y - transform_origin.y) / (map_size.y * map_scale), 0.0, 1.0)
	var view_rect := Rect2(
		mini_rect.position + Vector2(visible_left, visible_top) * mini_size,
		Vector2(maxf(2.0, visible_right - visible_left), maxf(2.0, visible_bottom - visible_top)) * mini_size
	)
	draw_rect(view_rect, Color("#fff2bd", 0.95), false, 1.5)
	draw_rect(mini_rect, Color("#d6d0b9", 0.9), false, 1.0)

func _draw_province_names(map_size: Vector2, transform_origin: Vector2, font: Font, occupied_labels: Dictionary) -> void:
	if not labels_ready or zoom_level < 3.7:
		return
	var drawn_province_ids: Dictionary = {}
	for province in WorldMapData.province_label_data:
		var province_id := str(province.get("id", ""))
		if province_id.is_empty() or drawn_province_ids.has(province_id):
			continue
		drawn_province_ids[province_id] = true
		var width := _number_or(province.get("width", 0.0)) / 360.0 * map_size.x * _get_base_map_scale() * zoom_level
		var height := _number_or(province.get("height", 0.0)) / 180.0 * map_size.y * _get_base_map_scale() * zoom_level
		if width < 24.0 or height < 7.0:
			continue
		var point := _geographic_to_screen(_number_or(province.get("longitude", 0.0)), _number_or(province.get("latitude", 0.0)), map_size, transform_origin)
		if not _point_is_visible(point):
			continue
		var fallback_name := str(province.get("name", "unknown"))
		var label := ScenarioNames.province_name(province_id, fallback_name)
		if label.is_empty():
			label = fallback_name
		var font_size := 7 if zoom_level < 4.0 else 8
		var label_size := _cached_label_size(font, label, font_size)
		if label_size.x > minf(110.0, width * 0.9):
			continue
		var label_rect := Rect2(point - Vector2(label_size.x * 0.5, 6.0), Vector2(label_size.x + 6.0, 14.0))
		if not _label_is_free(label_rect, occupied_labels):
			continue
		draw_string(font, point + Vector2(-label_size.x * 0.5, 0.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("#fff1d2", 0.94))

func _draw_place_labels(map_size: Vector2, transform_origin: Vector2) -> void:
	if dragging or not labels_ready:
		return
	var font: Font = ThemeDB.fallback_font
	var occupied_labels: Dictionary = {}
	var capital_screen_points: Array[Vector2] = []
	var historical_scenario := Historical4X.initialized and str(Historical4X.state.get("scenario_id", "")) in ["world_1914", "world_1936"]

	if zoom_level >= 1.0 and not historical_scenario:
		for capital in capital_points:
			var point := _geographic_to_screen(
				_number_or(capital.get("longitude", null), 0.0),
				_number_or(capital.get("latitude", null), 0.0),
				map_size,
				transform_origin
			)
			if not _point_is_visible(point):
				continue
			capital_screen_points.append(point)
			draw_circle(point, 2.7, Color("#fff0bd"))
			draw_circle(point, 4.2, Color("#514b3c", 0.8), false, 1.0)
			if zoom_level >= 1.8:
				var label := str(capital["name"])
				var label_size := _cached_label_size(font, label, 10)
				var label_rect := Rect2(point + Vector2(6, -12), Vector2(label_size.x + 8, 14))
				if _label_is_free(label_rect, occupied_labels):
					draw_string(font, point + Vector2(6, -3), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#fff4d8"))

	if zoom_level >= 1.0 and historical_scenario:
		_draw_historical_capital_labels(map_size, transform_origin, font, occupied_labels, capital_screen_points)

	_draw_cached_country_names(map_size, transform_origin, font, occupied_labels)
	_draw_province_names(map_size, transform_origin, font, occupied_labels)

	var minimum_city_population := 15000000
	if zoom_level >= 3.6:
		minimum_city_population = 8000000
	if zoom_level >= 4.3:
		minimum_city_population = 3500000
	if zoom_level >= 4.8:
		minimum_city_population = 1500000

	if zoom_level >= 2.35 and not historical_scenario:
		for city in city_points:
			if roundi(_number_or(city.get("population", null), 0.0)) < minimum_city_population:
				continue
			var point := _geographic_to_screen(
				_number_or(city.get("longitude", null), 0.0),
				_number_or(city.get("latitude", null), 0.0),
				map_size,
				transform_origin
			)
			if not _point_is_visible(point):
				continue
			var too_close_to_capital := false
			for capital_point in capital_screen_points:
				if point.distance_to(capital_point) < 13.0:
					too_close_to_capital = true
					break
			if too_close_to_capital:
				continue
			draw_circle(point, 1.8, Color("#d9e1d8"))
			var label := str(city["name"])
			var label_size := _cached_label_size(font, label, 10)
			var label_rect := Rect2(point + Vector2(5, -12), Vector2(label_size.x + 8, 15))
			if _label_is_free(label_rect, occupied_labels):
				draw_string(font, point + Vector2(5, -2), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#e7eadf"))

func _historical_1936_country_name(map_name: String) -> String:
	return ScenarioNames.country_name_for_map(map_name, map_name)

func _draw_historical_capital_labels(map_size: Vector2, transform_origin: Vector2, font: Font, occupied_labels: Dictionary, capital_screen_points: Array[Vector2]) -> void:
	for province_value in Historical4X.state.get("provinces", []):
		if typeof(province_value) != TYPE_DICTIONARY:
			continue
		var campaign_province: Dictionary = province_value
		if not bool(campaign_province.get("capital", false)):
			continue
		var province_id := str(campaign_province.get("id", ""))
		var map_province := WorldMapData.get_province_by_id(province_id)
		if map_province.is_empty():
			continue
		var center: Vector2 = map_province.get("center_point", Vector2.ZERO)
		var point := _geographic_to_screen(center.x, center.y, map_size, transform_origin)
		if not _point_is_visible(point):
			continue
		capital_screen_points.append(point)
		draw_circle(point, 2.7, Color("#fff0bd"))
		draw_circle(point, 4.2, Color("#514b3c", 0.8), false, 1.0)
		var label := str(campaign_province.get("capital_city", "unknown"))
		if label.is_empty():
			label = "unknown"
		var label_size := _cached_label_size(font, label, 10)
		var label_rect := Rect2(point + Vector2(6, -12), Vector2(label_size.x + 8, 14))
		if _label_is_free(label_rect, occupied_labels):
			draw_string(font, point + Vector2(6, -3), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#fff4d8"))

func _draw_cached_country_names(map_size: Vector2, transform_origin: Vector2, font: Font, occupied_labels: Dictionary) -> void:
	if zoom_level < 1.05:
		return
	var base_scale := _get_base_map_scale()
	for country in country_label_data:
		var polygon_width := _number_or(country["width"], 0.0) / 360.0 * map_size.x * base_scale * zoom_level
		var polygon_height := _number_or(country["height"], 0.0) / 180.0 * map_size.y * base_scale * zoom_level
		if polygon_width < 38.0 or polygon_height < 7.0:
			continue
		var position := _geographic_to_screen(_number_or(country["longitude"], 0.0), _number_or(country["latitude"], 0.0), map_size, transform_origin)
		if not _point_is_visible(position):
			continue
		var base_size := 9 if zoom_level < 1.8 else (11 if zoom_level < 2.8 else (13 if zoom_level < 4.0 else 15))
		var country_name := str(country["name"])
		if Historical4X.initialized:
			country_name = ScenarioNames.country_name_for_map(country_name, country_name)
		var label := country_name.to_upper()
		var max_text_width := maxf(8.0, polygon_width * 0.82)
		var estimated_size := _cached_label_size(font, label, base_size)
		var font_size := base_size
		if estimated_size.x > max_text_width:
			font_size = maxi(7, roundi(base_size * 1.0 * max_text_width / estimated_size.x))
		var label_size := _cached_label_size(font, label, font_size)
		# Long north-south territories use their dominant axis; compact labels stay horizontal.
		var label_angle := PI * 0.5 if _number_or(country.get("height", 0.0)) > _number_or(country.get("width", 0.0)) * 1.45 else 0.0
		var collision_size := Vector2(label_size.y + 5.0, label_size.x + 5.0) if not is_zero_approx(label_angle) else Vector2(label_size.x + 5.0, 17.0)
		var label_rect := Rect2(position - collision_size * 0.5, collision_size)
		if not _label_is_free(label_rect, occupied_labels):
			continue
		draw_set_transform(position, label_angle, Vector2.ONE)
		draw_string(font, Vector2(-label_size.x * 0.5 + 1.0, 1.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("#fff1d2", 0.85))
		draw_string(font, Vector2(-label_size.x * 0.5, 0.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("#293238"))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _geographic_to_screen(longitude: float, latitude: float, map_size: Vector2, transform_origin: Vector2) -> Vector2:
	var local_point := Vector2(
		(longitude + 180.0) / 360.0 * map_size.x,
		(90.0 - latitude) / 180.0 * map_size.y
	)
	return transform_origin + local_point * _get_base_map_scale() * zoom_level

func _point_is_visible(point: Vector2) -> bool:
	return point.x >= -30.0 and point.y >= -30.0 and point.x <= size.x + 30.0 and point.y <= size.y + 30.0

func _label_is_free(candidate: Rect2, occupied: Dictionary) -> bool:
	const CELL_SIZE := 72.0
	var min_x := floori(candidate.position.x / CELL_SIZE)
	var max_x := floori(candidate.end.x / CELL_SIZE)
	var min_y := floori(candidate.position.y / CELL_SIZE)
	var max_y := floori(candidate.end.y / CELL_SIZE)
	for cell_y in range(min_y, max_y + 1):
		for cell_x in range(min_x, max_x + 1):
			var key := "%d:%d" % [cell_x, cell_y]
			var bucket: Array = occupied.get(key, [])
			for existing_value in bucket:
				if candidate.intersects(existing_value):
					return false
	for cell_y in range(min_y, max_y + 1):
		for cell_x in range(min_x, max_x + 1):
			var key := "%d:%d" % [cell_x, cell_y]
			if not occupied.has(key):
				occupied[key] = []
			occupied[key].append(candidate)
	return true

func _get_country_shape(country_name: String) -> Dictionary:
	for country in country_shapes:
		if country["name"] == country_name:
			return country
	return {}

func _get_map_size() -> Vector2:
	return MAP_TEXTURE_SIZE

func _get_base_map_scale() -> float:
	return minf(maxf(1.0, size.x) / MAP_TEXTURE_SIZE.x, maxf(1.0, size.y) / MAP_TEXTURE_SIZE.y)

func _clamp_map_offset() -> void:
	# At the minimum zoom the map fills the viewport. At higher zoom,
	# panning is limited so at least one map edge always covers each viewport edge.
	var overflow := (zoom_level - 1.0) * MAP_TEXTURE_SIZE * _get_base_map_scale() * 0.5
	map_offset.x = clampf(map_offset.x, -overflow.x, overflow.x)
	map_offset.y = clampf(map_offset.y, -overflow.y, overflow.y)

func _update_map_renderer_transform() -> void:
	if map_viewport == null or map_viewport.get_child_count() == 0:
		return
	var viewport_size := Vector2i(maxi(1, roundi(size.x)), maxi(1, roundi(size.y)))
	if map_viewport.size != viewport_size:
		map_viewport.size = viewport_size
	var map_scale := _get_base_map_scale() * zoom_level
	var origin := (size - MAP_TEXTURE_SIZE * map_scale) * 0.5 + map_offset
	var renderer := map_viewport.get_child(0) as Node2D
	renderer.position = origin
	renderer.scale = Vector2.ONE * map_scale
	renderer.call("set_zoom_level", zoom_level)
	map_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func zoom_in() -> void:
	zoom_level = minf(zoom_level * 1.25, MAX_ZOOM)
	_clamp_map_offset()
	_update_map_renderer_transform()
	_schedule_label_layout()
	queue_redraw()

func zoom_out() -> void:
	zoom_level = maxf(zoom_level / 1.25, MIN_ZOOM)
	_clamp_map_offset()
	_update_map_renderer_transform()
	_schedule_label_layout()
	queue_redraw()

func reset_view() -> void:
	zoom_level = 1.0
	map_offset = Vector2.ZERO
	_update_map_renderer_transform()
	_schedule_label_layout()
	queue_redraw()

func _build_country_province_index() -> void:
	province_indices_by_country.clear()
	for province_index in range(WorldMapData.provinces.size()):
		var province: Dictionary = WorldMapData.provinces[province_index]
		var country_name := str(province.get("country_name", ""))
		if country_name.is_empty():
			continue
		if not province_indices_by_country.has(country_name):
			province_indices_by_country[country_name] = []
		province_indices_by_country[country_name].append(province_index)

func _emit_local_regions(country_name: String) -> void:
	if country_name.is_empty() or initialized_region_countries.has(country_name):
		return
	var local_regions: Array = []
	for province_index in province_indices_by_country.get(country_name, []):
		if province_index < 0 or province_index >= WorldMapData.provinces.size():
			continue
		var province: Dictionary = WorldMapData.provinces[province_index]
		local_regions.append({
			"id": str(province.get("id", "")),
			"map_country": country_name,
			"name": ScenarioNames.province_name(str(province.get("id", "")), str(province.get("name", "Провинция")), str(Historical4X.state.get("scenario_id", ""))),
			"type": "Стратегическая провинция",
			"area_km2": _number_or(province.get("area_km2", 0.0)),
			"polygons": [province.get("points", PackedVector2Array())],
			"label_position": province.get("center_point", Vector2.ZERO)
		})
	if not local_regions.is_empty():
		initialized_region_countries[country_name] = true
		regions_loaded.emit(country_name, local_regions)

func _select_country_at(mouse_position: Vector2) -> void:
	var map_size := _get_map_size()
	var map_scale := _get_base_map_scale() * zoom_level
	var transform_origin := (size - map_size * map_scale) * 0.5 + map_offset
	var local_point := (mouse_position - transform_origin) / map_scale
	if local_point.x < 0.0 or local_point.y < 0.0 or local_point.x >= map_size.x or local_point.y >= map_size.y:
		empty_space_clicked.emit()
		return
	var map_uv := local_point / map_size
	var geographic_point := Vector2(local_point.x / map_size.x * 360.0 - 180.0, 90.0 - local_point.y / map_size.y * 180.0)
	var province_id := WorldMapData.get_province_id_at_map_uv(map_uv)
	var province := WorldMapData.get_province_by_id(province_id) if not province_id.is_empty() else {}
	# The ID map is authoritative: a zero pixel is sea/unmapped land, not a reason
	# to fall back to polygon searches on every click.
	if province.is_empty() and not WorldMapData.province_id_map_loaded:
		province = WorldMapData.get_province_at(geographic_point)
	if not province.is_empty():
		selected_historical_province_id = str(province.get("id", ""))
		selected_country = str(province.get("country_name", ""))
		if map_viewport != null and map_viewport.get_child_count() > 0:
			map_viewport.get_child(0).call("set_selected_province_id", selected_historical_province_id)
		map_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		_emit_local_regions(selected_country)
		country_selected.emit(selected_country)
		historical_province_selected.emit(selected_historical_province_id, ScenarioNames.province_name(selected_historical_province_id, str(province.get("name", "Провинция"))))
		queue_redraw()
		return
	if WorldMapData.province_id_map_loaded:
		empty_space_clicked.emit()
		return
	var grid_column := clampi(floori((geographic_point.x + 180.0) / 360.0 * MAP_GRID_COLUMNS), 0, MAP_GRID_COLUMNS - 1)
	var grid_row := clampi(floori((90.0 - geographic_point.y) / 180.0 * MAP_GRID_ROWS), 0, MAP_GRID_ROWS - 1)
	var candidates: Array = country_spatial_grid.get("%d:%d" % [grid_column, grid_row], [])
	for shape_index in candidates:
		if shape_index < 0 or shape_index >= country_shapes.size():
			continue
		var country: Dictionary = country_shapes[shape_index]
		var bounds: Rect2 = country.get("bounds", Rect2())
		if not bounds.has_point(geographic_point):
			continue
		if Geometry2D.is_point_in_polygon(geographic_point, country.get("points", PackedVector2Array())):
			selected_country = str(country.get("name", ""))
			_emit_local_regions(selected_country)
			country_selected.emit(selected_country)
			queue_redraw()
			return
	empty_space_clicked.emit()

func _update_hovered_province(mouse_position: Vector2) -> void:
	if map_viewport == null or map_viewport.get_child_count() == 0:
		return
	var map_size := _get_map_size()
	var map_scale := _get_base_map_scale() * zoom_level
	var transform_origin := (size - map_size * map_scale) * 0.5 + map_offset
	var local_point := (mouse_position - transform_origin) / map_scale
	var province_id := ""
	if local_point.x >= 0.0 and local_point.y >= 0.0 and local_point.x < map_size.x and local_point.y < map_size.y:
		province_id = WorldMapData.get_province_id_at_map_uv(local_point / map_size)
		if province_id.is_empty() and not WorldMapData.province_id_map_loaded:
			var geographic_point := Vector2(local_point.x / map_size.x * 360.0 - 180.0, 90.0 - local_point.y / map_size.y * 180.0)
			province_id = str(WorldMapData.get_province_at(geographic_point).get("id", ""))
	map_viewport.get_child(0).call("set_hovered_province_id", province_id)

func _schedule_label_layout() -> void:
	labels_ready = false
	if label_settle_timer != null:
		label_settle_timer.start(0.18)

func _on_labels_settled() -> void:
	labels_ready = true
	queue_redraw()

func _cached_label_size(font: Font, label: String, font_size: int) -> Vector2:
	var key := "%d:%s" % [font_size, label]
	if not label_size_cache.has(key):
		label_size_cache[key] = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	return label_size_cache[key]

func _draw_performance_overlay() -> void:
	var font: Font = ThemeDB.fallback_font
	var panel := Rect2(Vector2(12, 12), Vector2(270, 88))
	draw_rect(panel, Color("#101a20", 0.9))
	draw_rect(panel, Color("#d6c18d", 0.9), false, 1.0)
	var lines := [
		"PERF  •  F3 скрыть",
		"Кадр: %.2f мс  |  FPS: %d" % [frame_time_ms, Engine.get_frames_per_second()],
		"Обработчик сигнала: %.2f мс" % last_signal_handler_ms,
		"Draw calls: %d" % draw_call_count
	]
	for index in range(lines.size()):
		draw_string(font, Vector2(22, 32 + index * 18), lines[index], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#f0e8d2"))

func _process(delta: float) -> void:
	if debug_overlay_enabled:
		frame_time_ms = delta * 1000.0
		queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		debug_overlay_enabled = not debug_overlay_enabled
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				dragging = true
				press_position = event.position
				last_mouse_position = event.position
			else:
				if dragging and press_position.distance_to(event.position) < 6.0:
					_select_country_at(event.position)
				dragging = false
				_schedule_label_layout()
				queue_redraw()
			accept_event()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_in()
			accept_event()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_out()
			accept_event()
	elif event is InputEventMouseMotion:
		if dragging:
			map_offset += event.position - last_mouse_position
			last_mouse_position = event.position
			_clamp_map_offset()
			_update_map_renderer_transform()
			_schedule_label_layout()
			queue_redraw()
			accept_event()
		else:
			_update_hovered_province(event.position)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready():
		# Resize the screen-space render target; the high-resolution ID map remains unchanged.
		_clamp_map_offset()
		_update_map_renderer_transform()
		queue_redraw()
