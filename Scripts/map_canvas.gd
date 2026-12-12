extends Control

signal country_selected(country_name: String)
signal regions_loaded(country_name: String, regions: Array)
signal region_selected(region_id: String, region_name: String)
signal empty_space_clicked
signal historical_province_selected(province_id: String, province_name: String)

const DATA_PATH := "res://Data/world_countries.txt"
const CITIES_PATH := "res://Data/world_cities.json"
const CAPITALS_PATH := "res://Data/current_capitals.json"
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
var capital_lookup: Dictionary = {}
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
var country_iso3_by_map_name: Dictionary = {}
var country_area_by_map_name: Dictionary = {}
var game_state: Node
var selected_historical_province_id := ""
var initialized_region_countries: Dictionary = {}


func _number_or(value: Variant, fallback: float) -> float:
	var value_type := typeof(value)
	if value_type == TYPE_INT or value_type == TYPE_FLOAT:
		return value
	if value_type == TYPE_STRING:
		var text_value: String = value
		if text_value.is_valid_float():
			return text_value.to_float()
	return fallback

func _simplify_map_polyline(points: PackedVector2Array, tolerance: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	if points.is_empty():
		return result
	result.append(points[0])
	var last_kept: Vector2 = points[0]
	for index in range(1, points.size() - 1):
		var point: Vector2 = points[index]
		if last_kept.distance_to(point) >= tolerance:
			result.append(point)
			last_kept = point
	if points.size() > 1 and not result[result.size() - 1].is_equal_approx(points[points.size() - 1]):
		result.append(points[points.size() - 1])
	return result

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	game_state = get_node_or_null("/root/GameState")
	WorldMapData.ensure_loaded()
	country_shapes = WorldMapData.country_shapes
	country_spatial_grid = WorldMapData.country_spatial_grid
	country_label_data = WorldMapData.country_label_data
	city_points = WorldMapData.city_points
	capital_points = WorldMapData.capital_points
	capital_lookup = WorldMapData.capital_lookup
	country_iso3_by_map_name = WorldMapData.country_iso3_by_map_name
	country_area_by_map_name = WorldMapData.country_area_by_map_name
	map_loaded = WorldMapData.map_loaded
	if not WorldMapData.provinces_loaded:
		push_error("Локальная база провинций не загружена. Проверьте Data/world_provinces.json.")
	_load_profile_metrics()
	if game_state != null and not game_state.state_changed.is_connected(_refresh_map_metrics):
		game_state.state_changed.connect(_refresh_map_metrics)
	if not Historical4X.campaign_changed.is_connected(_refresh_historical_province_shapes):
		Historical4X.campaign_changed.connect(_refresh_historical_province_shapes)
	call_deferred("_create_cached_map")
	call_deferred("_refresh_historical_province_shapes")

func _load_country_data() -> void:
	if not FileAccess.file_exists(DATA_PATH):
		push_error("Не найден файл границ стран: " + DATA_PATH)
		return
	var file := FileAccess.open(DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("Не удалось открыть файл границ стран.")
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("features"):
		push_error("Файл карты имеет неверный формат.")
		return

	for feature in parsed["features"]:
		var country_name := str(feature.get("n", ""))
		var geometry_type := str(feature.get("t", ""))
		var coordinates = feature.get("c", [])
		var polygons: Array = []
		if geometry_type == "Polygon":
			polygons.append(coordinates)
		elif geometry_type == "MultiPolygon":
			polygons = coordinates
		else:
			continue

		var country_color: Color = LAND_PALETTE[posmod(country_name.hash(), LAND_PALETTE.size())]
		for polygon in polygons:
			if polygon.is_empty():
				continue
			var ring = polygon[0]
			if ring.size() < 3:
				continue
			var points := PackedVector2Array()
			for coordinate in ring:
				if coordinate.size() >= 2:
					points.append(Vector2(coordinate[0], coordinate[1]))
			if points.size() > 3 and points[0].is_equal_approx(points[points.size() - 1]):
				points.remove_at(points.size() - 1)
			if points.size() >= 3:
				var min_x := points[0].x
				var max_x := points[0].x
				var min_y := points[0].y
				var max_y := points[0].y
				for point in points:
					min_x = minf(min_x, point.x)
					max_x = maxf(max_x, point.x)
					min_y = minf(min_y, point.y)
					max_y = maxf(max_y, point.y)
				var bounds := Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x, max_y - min_y))
				var render_points := _simplify_map_polyline(points, 0.055)
				if render_points.size() < 3:
					render_points = points
				country_shapes.append({
					"name": country_name,
					"points": points,
					"render_points": render_points,
					"bounds": bounds,
					"color": country_color
				})
	_build_country_spatial_grid()
	_build_country_label_cache()
	map_loaded = not country_shapes.is_empty()

func _build_country_spatial_grid() -> void:
	country_spatial_grid.clear()
	for shape_index in range(country_shapes.size()):
		var bounds: Rect2 = country_shapes[shape_index].get("bounds", Rect2())
		var min_column := clampi(floori((bounds.position.x + 180.0) / 360.0 * MAP_GRID_COLUMNS), 0, MAP_GRID_COLUMNS - 1)
		var max_column := clampi(floori((bounds.end.x + 180.0) / 360.0 * MAP_GRID_COLUMNS), 0, MAP_GRID_COLUMNS - 1)
		var min_row := clampi(floori((90.0 - bounds.end.y) / 180.0 * MAP_GRID_ROWS), 0, MAP_GRID_ROWS - 1)
		var max_row := clampi(floori((90.0 - bounds.position.y) / 180.0 * MAP_GRID_ROWS), 0, MAP_GRID_ROWS - 1)
		for row in range(min_row, max_row + 1):
			for column in range(min_column, max_column + 1):
				var key := "%d:%d" % [column, row]
				if not country_spatial_grid.has(key):
					country_spatial_grid[key] = []
				country_spatial_grid[key].append(shape_index)

func _build_country_label_cache() -> void:
	country_label_data.clear()
	var largest: Dictionary = {}
	for shape in country_shapes:
		var country_name := str(shape.get("name", ""))
		var bounds: Rect2 = shape.get("bounds", Rect2())
		var area := bounds.size.x * bounds.size.y
		if not largest.has(country_name) or area > _number_or(largest[country_name].get("area", 0.0), 0.0):
			largest[country_name] = {"area": area, "bounds": bounds}
	for country_name in largest.keys():
		var bounds: Rect2 = largest[country_name]["bounds"]
		country_label_data.append({
			"name": str(country_name),
			"longitude": bounds.position.x + bounds.size.x * 0.5,
			"latitude": bounds.position.y + bounds.size.y * 0.5,
			"width": bounds.size.x,
			"height": bounds.size.y
		})

func _load_city_data() -> void:
	if not FileAccess.file_exists(CITIES_PATH):
		push_warning("Не найден файл городов: " + CITIES_PATH)
		return
	var file := FileAccess.open(CITIES_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("places"):
		return
	for place in parsed["places"]:
		if typeof(place) != TYPE_DICTIONARY:
			continue
		city_points.append({
			"name": str(place.get("n", "")),
			"country": str(place.get("c", "")),
			"longitude": _number_or(place.get("x", null), 0.0),
			"latitude": _number_or(place.get("y", null), 0.0),
			"capital": false,
			"population": roundi(_number_or(place.get("p", null), 0.0))
		})

func _load_capital_data() -> void:
	if not FileAccess.file_exists(CAPITALS_PATH):
		push_warning("Не найден файл актуальных столиц: " + CAPITALS_PATH)
		return
	var file := FileAccess.open(CAPITALS_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("capitals"):
		return
	for place in parsed["capitals"]:
		if typeof(place) != TYPE_DICTIONARY:
			continue
		var capital := {
			"country": str(place.get("country", "")),
			"name": str(place.get("name", "")),
			"role": str(place.get("role", "capital")),
			"longitude": place.get("x", 0.0),
			"latitude": place.get("y", 0.0)
		}
		capital_points.append(capital)
		capital_lookup[str(capital["country"])] = capital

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
		country_iso3_by_map_name[map_name] = str(profile.get("iso3", ""))
		country_area_by_map_name[map_name] = _number_or(profile.get("area_km2", 0), 0.0)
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

func _refresh_map_metrics() -> void:
	if game_state == null or game_state.country_state == null:
		return
	for profile in game_state.country_profiles:
		if typeof(profile) != TYPE_DICTIONARY:
			continue
		var country_id := str(profile.get("id", ""))
		var map_name := str(profile.get("map_name", profile.get("name", "")))
		var world_state: Dictionary = game_state.world_states.get(country_id, {})
		if world_state.is_empty():
			continue
		var metrics: Dictionary = country_metrics.get(map_name, {})
		metrics["population_raw"] = _number_or(world_state.get("population", metrics.get("population_raw", 0)), 0.0)
		metrics["development"] = _number_or(world_state.get("development", metrics.get("development", 45.0)), 45.0)
		metrics["economy"] = _number_or(world_state.get("economy_index", metrics.get("economy", 45.0)), 45.0)
		country_metrics[map_name] = metrics
		country_metrics[country_id] = metrics
	for relation in game_state.relations:
		var relation_id := str(relation.get("id", ""))
		var relation_map_name := str(relation.get("map_name", ""))
		var relation_metrics: Dictionary = country_metrics.get(relation_id, country_metrics.get(relation_map_name, {}))
		if not relation_metrics.is_empty():
			relation_metrics["diplomacy"] = _number_or(relation.get("relation", relation.get("trust", 50)), 50.0)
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
		metrics["population"] = clampf(log(raw_population + 1.0) / log(max_population + 1.0) * 100.0, 0.0, 100.0)
		country_metrics[metric_key] = metrics
	var own_metrics: Dictionary = country_metrics.get(own_name, {})
	own_metrics["population_raw"] = own_population
	own_metrics["population"] = clampf(log(own_population + 1.0) / log(max_population + 1.0) * 100.0, 0.0, 100.0)
	own_metrics["development"] = _number_or(game_state.country_state.development, 0.0)
	own_metrics["economy"] = _number_or(game_state.country_state.development, 0.0) * 0.45 + _number_or(game_state.country_state.industry, 0.0) * 0.55
	own_metrics["diplomacy"] = 100.0
	country_metrics[own_name] = own_metrics
	country_metrics[own_id] = own_metrics
	if map_viewport != null and map_viewport.get_child_count() > 0:
		var renderer = map_viewport.get_child(0)
		renderer.set("map_metrics", country_metrics)
		renderer.set("map_mode", map_mode)
		map_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		renderer.queue_redraw()
	_refresh_historical_province_shapes()

func set_map_mode(mode: String) -> void:
	map_mode = mode
	if map_viewport != null and map_viewport.get_child_count() > 0:
		var renderer = map_viewport.get_child(0)
		renderer.set("map_mode", map_mode)
		renderer.set("map_metrics", country_metrics)
		map_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		renderer.queue_redraw()

func _create_cached_map() -> void:
	if not map_loaded:
		queue_redraw()
		return
	if map_viewport != null and is_instance_valid(map_viewport):
		queue_redraw()
		return
	var map_size := _get_map_size()
	var shapes_for_renderer: Array[Dictionary] = WorldMapData.get_render_shapes(map_size)
	var provinces_for_renderer: Array[Dictionary] = WorldMapData.get_province_render_shapes(map_size)
	map_viewport = SubViewport.new()
	map_viewport.size = Vector2i(roundi(map_size.x), roundi(map_size.y))
	map_viewport.transparent_bg = false
	map_viewport.disable_3d = true
	map_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(map_viewport)
	var renderer := Node2D.new()
	renderer.set_script(MAP_RENDERER_SCRIPT)
	renderer.set("map_size", map_size)
	renderer.set("render_shapes", shapes_for_renderer)
	renderer.set("province_shapes", provinces_for_renderer)
	renderer.set("owner_colors", WorldMapData.country_color_by_iso2)
	renderer.set("map_metrics", country_metrics)
	renderer.set("map_mode", map_mode)
	map_viewport.add_child(renderer)
	map_texture = map_viewport.get_texture()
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
	draw_texture_rect(map_texture, Rect2(transform_origin, transformed_size), false)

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



func _refresh_historical_province_shapes() -> void:
	if map_viewport == null or map_viewport.get_child_count() == 0:
		queue_redraw()
		return
	var states: Dictionary = {}
	if Historical4X.initialized:
		var countries_at_war: Dictionary = {}
		for relation_value in Historical4X.state.get("relations", []):
			if typeof(relation_value) == TYPE_DICTIONARY:
				var relation: Dictionary = relation_value
				if str(relation.get("status", "")) == "war":
					countries_at_war[str(relation.get("id", ""))] = true
		for province_value in Historical4X.state.get("provinces", []):
			if typeof(province_value) == TYPE_DICTIONARY:
				var province: Dictionary = province_value
				var province_state: Dictionary = province.duplicate(true)
				province_state["at_war"] = countries_at_war.has(str(province.get("owner", "")))
				states[str(province.get("id", ""))] = province_state
	var renderer = map_viewport.get_child(0)
	renderer.set("province_states", states)
	renderer.set("owner_colors", WorldMapData.country_color_by_iso2)
	renderer.set("map_metrics", country_metrics)
	renderer.set("map_mode", map_mode)
	map_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	renderer.queue_redraw()
	queue_redraw()

func _draw_historical_province_overlay(map_size: Vector2, map_scale: float) -> void:
	if selected_historical_province_id.is_empty():
		return
	var province := WorldMapData.get_province_by_id(selected_historical_province_id)
	if province.is_empty():
		return
	var points: PackedVector2Array = province.get("points", PackedVector2Array())
	if points.size() < 3:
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
	var player_id := str(Historical4X.state.get("player_id", ""))
	for army_value in Historical4X.state.get("armies", []):
		if typeof(army_value) != TYPE_DICTIONARY:
			continue
		var army: Dictionary = army_value
		var location := str(army.get("location", ""))
		var province := WorldMapData.get_province_by_id(location)
		if province.is_empty():
			continue
		var center: Vector2 = province.get("center_point", Vector2.ZERO)
		var point := _geographic_to_screen(center.x, center.y, map_size, transform_origin)
		if not _point_is_visible(point):
			continue
		var marker_color := Color("#e1b85f") if str(army.get("owner", "")) == player_id else Color("#d87568")
		draw_circle(point, 8.0, Color("#172a31"))
		draw_circle(point, 5.2, marker_color)
		draw_string(font, point + Vector2(8, -6), "A" + str(army.get("id", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#fff1d2"))
		var destination := str(army.get("destination", ""))
		if not destination.is_empty():
			var target := WorldMapData.get_province_by_id(destination)
			if not target.is_empty():
				var target_center: Vector2 = target.get("center_point", Vector2.ZERO)
				var target_point := _geographic_to_screen(target_center.x, target_center.y, map_size, transform_origin)
				if _point_is_visible(target_point):
					draw_line(point, target_point, Color("#f1c96e", 0.85), 1.8, true)

func _draw_province_names(map_size: Vector2, transform_origin: Vector2, font: Font, occupied_labels: Dictionary) -> void:
	if zoom_level < 3.0:
		return
	for province in WorldMapData.province_label_data:
		var width := _number_or(province.get("width", 0.0)) / 360.0 * map_size.x * _get_base_map_scale() * zoom_level
		var height := _number_or(province.get("height", 0.0)) / 180.0 * map_size.y * _get_base_map_scale() * zoom_level
		if width < 24.0 or height < 7.0:
			continue
		var point := _geographic_to_screen(_number_or(province.get("longitude", 0.0)), _number_or(province.get("latitude", 0.0)), map_size, transform_origin)
		if not _point_is_visible(point):
			continue
		var label := str(province.get("name", ""))
		if label.is_empty():
			continue
		var font_size := 7 if zoom_level < 4.0 else 8
		var label_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
		if label_size.x > minf(110.0, width * 0.9):
			continue
		var label_rect := Rect2(point - Vector2(label_size.x * 0.5, 6.0), Vector2(label_size.x + 6.0, 14.0))
		if not _label_is_free(label_rect, occupied_labels):
			continue
		draw_string(font, point + Vector2(-label_size.x * 0.5, 0.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("#fff1d2", 0.94))

func _draw_place_labels(map_size: Vector2, transform_origin: Vector2) -> void:
	var font: Font = ThemeDB.fallback_font
	var occupied_labels: Dictionary = {}
	var capital_screen_points: Array[Vector2] = []

	if zoom_level >= 1.8:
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
				var label_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
				var label_rect := Rect2(point + Vector2(6, -12), Vector2(label_size.x + 8, 14))
				if _label_is_free(label_rect, occupied_labels):
					draw_string(font, point + Vector2(6, -3), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#fff4d8"))

	_draw_cached_country_names(map_size, transform_origin, font, occupied_labels)
	_draw_province_names(map_size, transform_origin, font, occupied_labels)

	var minimum_city_population := 15000000
	if zoom_level >= 3.6:
		minimum_city_population = 8000000
	if zoom_level >= 4.3:
		minimum_city_population = 3500000
	if zoom_level >= 4.8:
		minimum_city_population = 1500000

	if zoom_level >= 2.8:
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
			var label_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
			var label_rect := Rect2(point + Vector2(5, -12), Vector2(label_size.x + 8, 15))
			if _label_is_free(label_rect, occupied_labels):
				draw_string(font, point + Vector2(5, -2), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#e7eadf"))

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
		var label := str(country["name"]).to_upper()
		var max_text_width := maxf(8.0, polygon_width * 0.82)
		var estimated_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, base_size)
		var font_size := base_size
		if estimated_size.x > max_text_width:
			font_size = maxi(7, roundi(base_size * 1.0 * max_text_width / estimated_size.x))
		var label_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
		var label_rect := Rect2(position - Vector2(label_size.x * 0.5, 8.0), Vector2(label_size.x + 5.0, 17.0))
		if not _label_is_free(label_rect, occupied_labels):
			continue
		draw_string(font, position + Vector2(-label_size.x * 0.5 + 1.0, 1.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("#fff1d2", 0.85))
		draw_string(font, position + Vector2(-label_size.x * 0.5, 0.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("#293238"))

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

func zoom_in() -> void:
	zoom_level = minf(zoom_level * 1.25, MAX_ZOOM)
	_clamp_map_offset()
	queue_redraw()

func zoom_out() -> void:
	zoom_level = maxf(zoom_level / 1.25, MIN_ZOOM)
	_clamp_map_offset()
	queue_redraw()

func reset_view() -> void:
	zoom_level = 1.0
	map_offset = Vector2.ZERO
	queue_redraw()

func _emit_local_regions(country_name: String) -> void:
	if country_name.is_empty() or initialized_region_countries.has(country_name):
		return
	var local_regions: Array = []
	for province in WorldMapData.provinces:
		if str(province.get("country_name", "")) != country_name:
			continue
		local_regions.append({
			"id": str(province.get("id", "")),
			"map_country": country_name,
			"name": str(province.get("name", "Провинция")),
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
	if local_point.x < 0.0 or local_point.y < 0.0 or local_point.x > map_size.x or local_point.y > map_size.y:
		empty_space_clicked.emit()
		return
	var geographic_point := Vector2(local_point.x / map_size.x * 360.0 - 180.0, 90.0 - local_point.y / map_size.y * 180.0)
	var province := WorldMapData.get_province_at(geographic_point)
	if not province.is_empty():
		selected_historical_province_id = str(province.get("id", ""))
		selected_country = str(province.get("country_name", ""))
		_emit_local_regions(selected_country)
		historical_province_selected.emit(selected_historical_province_id, str(province.get("name", "Провинция")))
		queue_redraw()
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
			accept_event()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_in()
			accept_event()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_out()
			accept_event()
	elif event is InputEventMouseMotion and dragging:
		map_offset += event.position - last_mouse_position
		last_mouse_position = event.position
		_clamp_map_offset()
		queue_redraw()
		accept_event()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready():
		# Keep the already triangulated world atlas; only its display transform changes.
		_clamp_map_offset()
		queue_redraw()
