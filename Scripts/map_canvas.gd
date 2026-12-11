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
var loaded_region_country_name := ""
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
var region_request: HTTPRequest
var region_request_in_flight := false
var requested_region_country_name := ""
var requested_region_manifest := false
var requested_region_level := "ADM1"
var queued_region_country_name := ""
var region_features: Array = []
var region_borders: Array = []
var province_fill_shapes: Array[Dictionary] = []
var game_state: Node
var historical_province_shapes: Array[Dictionary] = []
var selected_historical_province_id := ""

const HISTORICAL_ISO3 := {"DEU":"DEU","FRA":"FRA","GBR":"GBR","ITA":"ITA","POL":"POL","SOV":"RUS","USA":"USA","JPN":"JPN"}
const HISTORICAL_OWNER_COLORS := {
	"DEU": Color("#a9c5e8"), "FRA": Color("#e8c66f"), "GBR": Color("#d77f76"),
	"ITA": Color("#83bd91"), "POL": Color("#d9a0c2"), "SOV": Color("#d98c62"),
	"USA": Color("#8ab9c5"), "JPN": Color("#c7a2df")
}
const HISTORICAL_PROVINCE_CENTERS := {
	"P01":Vector2(13.4,52.5), "P02":Vector2(11.5,48.8), "P03":Vector2(7.5,50.0), "P04":Vector2(13.3,51.0), "P05":Vector2(21.0,54.5),
	"P06":Vector2(2.35,48.85), "P07":Vector2(0.0,49.0), "P08":Vector2(-3.0,48.0), "P09":Vector2(0.0,44.0), "P10":Vector2(6.0,43.5),
	"P11":Vector2(-0.1,51.5), "P12":Vector2(-4.2,56.0), "P13":Vector2(-3.5,52.5), "P14":Vector2(-1.5,52.5), "P15":Vector2(-2.5,54.5),
	"P16":Vector2(12.5,41.9), "P17":Vector2(9.5,45.5), "P18":Vector2(12.3,45.4), "P19":Vector2(11.0,43.0), "P20":Vector2(14.0,37.5),
	"P21":Vector2(21.0,52.2), "P22":Vector2(16.9,52.4), "P23":Vector2(19.9,50.0), "P24":Vector2(22.6,51.2), "P25":Vector2(18.0,54.0),
	"P26":Vector2(37.6,55.7), "P27":Vector2(30.3,59.9), "P28":Vector2(31.0,49.0), "P29":Vector2(28.0,53.0), "P30":Vector2(44.0,43.0),
	"P31":Vector2(-77.0,38.9), "P32":Vector2(-74.0,40.7), "P33":Vector2(-120.0,37.0), "P34":Vector2(-99.0,31.0), "P35":Vector2(-89.0,40.0),
	"P36":Vector2(139.7,35.7), "P37":Vector2(135.5,34.7), "P38":Vector2(142.5,43.0), "P39":Vector2(130.7,32.5), "P40":Vector2(133.0,34.5)
}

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
	region_request = HTTPRequest.new()
	region_request.timeout = 35.0
	add_child(region_request)
	region_request.request_completed.connect(_on_region_request_completed)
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
		if world_state.is_empty() or not country_metrics.has(map_name):
			continue
		var metrics: Dictionary = country_metrics[map_name]
		metrics["population_raw"] = _number_or(world_state.get("population", metrics.get("population_raw", 0)), 0.0)
		metrics["development"] = _number_or(world_state.get("development", metrics.get("development", 45.0)), 45.0)
		metrics["economy"] = _number_or(world_state.get("economy_index", metrics.get("economy", 45.0)), 45.0)
		country_metrics[map_name] = metrics
	for relation in game_state.relations:
		var relation_map_name := str(relation.get("map_name", ""))
		if country_metrics.has(relation_map_name):
			var relation_metrics: Dictionary = country_metrics[relation_map_name]
			relation_metrics["diplomacy"] = _number_or(relation.get("relation", 50), 50.0)
			country_metrics[relation_map_name] = relation_metrics
	var own_name := str(game_state.country_profile.get("map_name", game_state.country_state.country_name))
	var own_population := _number_or(game_state.country_state.population, 0.0)
	var max_population := maxf(1.0, own_population)
	for metrics_value in country_metrics.values():
		if typeof(metrics_value) == TYPE_DICTIONARY:
			max_population = maxf(max_population, _number_or(metrics_value.get("population_raw", null), 0.0))
	for map_name in country_metrics.keys():
		var metrics: Dictionary = country_metrics[map_name]
		var raw_population := _number_or(metrics.get("population_raw", null), 0.0)
		metrics["population"] = clampf(log(raw_population + 1.0) / log(max_population + 1.0) * 100.0, 0.0, 100.0)
		country_metrics[map_name] = metrics
	var own_metrics: Dictionary = country_metrics.get(own_name, {})
	own_metrics["population_raw"] = own_population
	own_metrics["population"] = clampf(log(own_population + 1.0) / log(max_population + 1.0) * 100.0, 0.0, 100.0)
	own_metrics["development"] = _number_or(game_state.country_state.development, 0.0)
	own_metrics["economy"] = _number_or(game_state.country_state.development, 0.0) * 0.45 + _number_or(game_state.country_state.industry, 0.0) * 0.55
	own_metrics["diplomacy"] = 100.0
	country_metrics[own_name] = own_metrics
	if map_viewport != null and map_viewport.get_child_count() > 0:
		var renderer = map_viewport.get_child(0)
		renderer.set("map_metrics", country_metrics)
		renderer.set("map_mode", map_mode)
		map_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		renderer.queue_redraw()
	_refresh_region_ownership()

func _refresh_region_ownership() -> void:
	if game_state == null or game_state.country_state == null or map_viewport == null or map_viewport.get_child_count() == 0:
		return
	var own_id := str(game_state.country_state.country_id)
	var fills: Array[Dictionary] = province_fill_shapes.duplicate(true)
	var map_size := _get_map_size()
	for feature_value in region_features:
		if typeof(feature_value) != TYPE_DICTIONARY:
			continue
		var feature: Dictionary = feature_value
		var region_id := str(feature.get("id", ""))
		var state_value = game_state.region_states.get(region_id, {})
		if typeof(state_value) != TYPE_DICTIONARY:
			continue
		var owner_id := str(state_value.get("owner_id", own_id))
		var original_owner_id := str(state_value.get("province_of", state_value.get("original_owner_id", owner_id)))
		if owner_id == original_owner_id:
			continue
		var hue := posmod(hash(owner_id), 360) * 1.0 / 360.0
		var owner_color := Color.from_hsv(hue, 0.48, 0.92, 0.42)
		for polygon_value in feature.get("polygons", []):
			if not polygon_value is PackedVector2Array:
				continue
			var screen_points := PackedVector2Array()
			for point in polygon_value:
				screen_points.append(Vector2(
					(point.x + 180.0) / 360.0 * map_size.x,
					(90.0 - point.y) / 180.0 * map_size.y
				))
			var indices := Geometry2D.triangulate_polygon(screen_points)
			var triangles: Array[PackedVector2Array] = []
			for index in range(0, indices.size(), 3):
				if index + 2 >= indices.size():
					break
				triangles.append(PackedVector2Array([screen_points[indices[index]], screen_points[indices[index + 1]], screen_points[indices[index + 2]]]))
			if not triangles.is_empty():
				fills.append({"id":region_id,"triangles": triangles, "color": owner_color})
	var renderer = map_viewport.get_child(0)
	renderer.set("region_shapes", fills)
	map_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	renderer.queue_redraw()

func set_map_mode(mode: String) -> void:
	map_mode = mode
	if map_viewport != null and map_viewport.get_child_count() > 0:
		var renderer = map_viewport.get_child(0)
		renderer.set("map_mode", map_mode)
		renderer.set("map_metrics", country_metrics)
		map_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		renderer.queue_redraw()

func _load_admin_regions(country_name: String) -> void:
	if country_name.is_empty():
		return
	# Avoid reparsing large GeoJSON files on repeated clicks and viewport resizes.
	if loaded_region_country_name == country_name and not region_features.is_empty():
		return
	if region_request_in_flight and requested_region_country_name == country_name:
		return
	var iso3 := str(country_iso3_by_map_name.get(country_name, ""))
	if iso3.length() != 3:
		_apply_fallback_admin_region(country_name)
		return
	region_borders.clear()
	region_features.clear()
	province_fill_shapes.clear()
	if map_viewport != null and map_viewport.get_child_count() > 0:
		var renderer = map_viewport.get_child(0)
		renderer.set("region_borders", region_borders)
		renderer.set("region_shapes", [])
		renderer.set("selected_region_id", "")
		map_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		renderer.queue_redraw()
	if region_request_in_flight:
		queued_region_country_name = country_name
		return
	for level in ["ADM1", "ADM2"]:
		var cache_path := "user://admin_regions/%s_%s.geojson" % [iso3, level]
		if FileAccess.file_exists(cache_path):
			_apply_admin_regions(country_name, FileAccess.get_file_as_string(cache_path))
			return
	requested_region_country_name = country_name
	requested_region_manifest = true
	region_request_in_flight = true
	var manifest_url := "https://raw.githubusercontent.com/andresgmg/World-GeoJSON/main/data/earth/%s/manifest.json" % iso3
	var request_error := region_request.request(manifest_url)
	if request_error != OK:
		region_request_in_flight = false
		requested_region_manifest = false
		push_warning("Не удалось запросить список административных уровней: " + country_name)
		_apply_fallback_admin_region(country_name)

func _on_region_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	region_request_in_flight = false
	var iso3 := str(country_iso3_by_map_name.get(requested_region_country_name, ""))
	if result == HTTPRequest.RESULT_SUCCESS and response_code == 200 and iso3.length() == 3:
		var content := body.get_string_from_utf8()
		if requested_region_manifest:
			requested_region_manifest = false
			var manifest = JSON.parse_string(content)
			var datasets: Array = manifest.get("datasets", []) if typeof(manifest) == TYPE_DICTIONARY else []
			var selected_dataset: Dictionary = {}
			for preferred_level in ["ADM1", "ADM2"]:
				for dataset_value in datasets:
					if typeof(dataset_value) == TYPE_DICTIONARY and str(dataset_value.get("level", "")) == preferred_level:
						selected_dataset = dataset_value
						requested_region_level = preferred_level
						break
				if not selected_dataset.is_empty():
					break
			if not selected_dataset.is_empty():
				var data_path := str(selected_dataset.get("preview", selected_dataset.get("path", "")))
				if not data_path.is_empty():
					var data_url := "https://raw.githubusercontent.com/andresgmg/World-GeoJSON/main/" + data_path
					region_request_in_flight = true
					var request_error := region_request.request(data_url)
					if request_error == OK:
						return
					region_request_in_flight = false
			push_warning("Для %s в источнике нет опубликованного ADM1/ADM2. Используется единая территория." % requested_region_country_name)
			_apply_fallback_admin_region(requested_region_country_name)
		else:
			var directory := DirAccess.open("user://")
			if directory != null:
				directory.make_dir_recursive("admin_regions")
			var cache_path := "user://admin_regions/%s_%s.geojson" % [iso3, requested_region_level]
			var file := FileAccess.open(cache_path, FileAccess.WRITE)
			if file != null:
				file.store_string(content)
			_apply_admin_regions(requested_region_country_name, content)
	else:
		requested_region_manifest = false
		push_warning("Не удалось загрузить административные регионы: %s (HTTP %d)" % [requested_region_country_name, response_code])
		_apply_fallback_admin_region(requested_region_country_name)
	var next_country := queued_region_country_name
	queued_region_country_name = ""
	if not next_country.is_empty() and next_country != requested_region_country_name:
		_load_admin_regions(next_country)

func _apply_admin_regions(country_name: String, json_text: String) -> void:
	var iso3 := str(country_iso3_by_map_name.get(country_name, ""))
	var parsed = JSON.parse_string(json_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		_apply_fallback_admin_region(country_name)
		return
	var features_value = parsed.get("features", [])
	if typeof(features_value) != TYPE_ARRAY:
		_apply_fallback_admin_region(country_name)
		return
	region_features.clear()
	region_borders.clear()
	province_fill_shapes.clear()
	var map_size := _get_map_size()
	for feature_value in features_value:
		if typeof(feature_value) != TYPE_DICTIONARY:
			continue
		var feature: Dictionary = feature_value
		var properties_value = feature.get("properties", {})
		var properties: Dictionary = properties_value if typeof(properties_value) == TYPE_DICTIONARY else {}
		var geometry_value = feature.get("geometry", {})
		var geometry: Dictionary = geometry_value if typeof(geometry_value) == TYPE_DICTIONARY else {}
		var geometry_type := str(geometry.get("type", ""))
		var coordinates_value = geometry.get("coordinates", [])
		if typeof(coordinates_value) != TYPE_ARRAY:
			continue
		var polygons: Array = []
		if geometry_type == "Polygon":
			polygons.append(coordinates_value)
		elif geometry_type == "MultiPolygon":
			polygons = coordinates_value
		else:
			continue
		var geo_polygons: Array[PackedVector2Array] = []
		for polygon_value in polygons:
			if typeof(polygon_value) != TYPE_ARRAY or polygon_value.is_empty():
				continue
			var outer_ring = polygon_value[0]
			if typeof(outer_ring) != TYPE_ARRAY or outer_ring.size() < 3:
				continue
			var geo_points := PackedVector2Array()
			var screen_border := PackedVector2Array()
			for coordinate in outer_ring:
				if typeof(coordinate) != TYPE_ARRAY or coordinate.size() < 2:
					continue
				var longitude := _number_or(coordinate[0], 0.0)
				var latitude := _number_or(coordinate[1], 0.0)
				geo_points.append(Vector2(longitude, latitude))
				screen_border.append(Vector2(
					(longitude + 180.0) / 360.0 * map_size.x,
					(90.0 - latitude) / 180.0 * map_size.y
				))
			if geo_points.size() < 3:
				continue
			if not screen_border[0].is_equal_approx(screen_border[screen_border.size() - 1]):
				screen_border.append(screen_border[0])
			geo_polygons.append(geo_points)
			region_borders.append(screen_border)
		if geo_polygons.is_empty():
			continue
		var source_region_id := str(properties.get("shapeISO", feature.get("id", "")))
		var region_id := iso3 + "::" + source_region_id if not source_region_id.is_empty() else iso3 + "::" + str(properties.get("shapeName", "Регион"))
		var region_name := str(properties.get("shapeName", "Регион"))
		var region_area := _estimate_polygons_area_km2(geo_polygons)
		var polygon_bounds: Array[Rect2] = []
		for geo_polygon in geo_polygons:
			var min_x := geo_polygon[0].x
			var max_x := geo_polygon[0].x
			var min_y := geo_polygon[0].y
			var max_y := geo_polygon[0].y
			for point in geo_polygon:
				min_x = minf(min_x, point.x)
				max_x = maxf(max_x, point.x)
				min_y = minf(min_y, point.y)
				max_y = maxf(max_y, point.y)
			polygon_bounds.append(Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x, max_y - min_y)))
		var label_position := Vector2.ZERO
		if not geo_polygons.is_empty() and geo_polygons[0].size() >= 3:
			for label_point in geo_polygons[0]:
				label_position += label_point
			label_position /= geo_polygons[0].size() * 1.0
		region_features.append({
			"id": region_id if not region_id.is_empty() else region_name,
			"map_country": country_name,
			"name": region_name,
			"type": str(properties.get("shapeType", "Административный регион")),
			"polygons": geo_polygons,
			"polygon_bounds": polygon_bounds,
			"label_position": label_position,
			"area_km2": region_area
		})
	_build_province_fill_shapes()
	if map_viewport != null and map_viewport.get_child_count() > 0:
		var renderer = map_viewport.get_child(0)
		renderer.set("region_borders", region_borders)
		renderer.set("region_shapes", province_fill_shapes)
		map_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		renderer.queue_redraw()
	if region_features.is_empty():
		_apply_fallback_admin_region(country_name)
		return
	loaded_region_country_name = country_name
	regions_loaded.emit(country_name, region_features)
	queue_redraw()


func _build_province_fill_shapes() -> void:
	province_fill_shapes.clear()
	var map_size := _get_map_size()
	for index in range(region_features.size()):
		var feature: Dictionary = region_features[index]
		for polygon_value in feature.get("polygons", []):
			if not polygon_value is PackedVector2Array or polygon_value.size() < 3:
				continue
			var screen_points := PackedVector2Array()
			for point in polygon_value:
				screen_points.append(Vector2(
					(point.x + 180.0) / 360.0 * map_size.x,
					(90.0 - point.y) / 180.0 * map_size.y
				))
			var indices := Geometry2D.triangulate_polygon(screen_points)
			var triangles: Array[PackedVector2Array] = []
			for triangle_index in range(0, indices.size(), 3):
				if triangle_index + 2 >= indices.size():
					break
				triangles.append(PackedVector2Array([
					screen_points[indices[triangle_index]],
					screen_points[indices[triangle_index + 1]],
					screen_points[indices[triangle_index + 2]]
				]))
			if triangles.is_empty():
				continue
			var tint := Color("#e8d8b5", 0.055 if index % 2 == 0 else 0.095)
			province_fill_shapes.append({
				"id":str(feature.get("id", "")),
				"triangles":triangles,
				"color":tint
			})

func _estimate_polygons_area_km2(polygons: Array[PackedVector2Array]) -> float:
	var total_area := 0.0
	for polygon in polygons:
		if polygon.size() < 3:
			continue
		var twice_area := 0.0
		for index in range(polygon.size()):
			var first := polygon[index]
			var second := polygon[(index + 1) % polygon.size()]
			var first_x := first.x * 111.32 * cos(deg_to_rad(first.y))
			var second_x := second.x * 111.32 * cos(deg_to_rad(second.y))
			var first_y := first.y * 110.574
			var second_y := second.y * 110.574
			twice_area += first_x * second_y - second_x * first_y
		total_area += absf(twice_area) * 0.5
	return total_area

func _apply_fallback_admin_region(country_name: String) -> void:
	region_features.clear()
	region_borders.clear()
	var map_size := _get_map_size()
	var polygons: Array[PackedVector2Array] = []
	for country in country_shapes:
		if str(country.get("name", "")) != country_name:
			continue
		var points: PackedVector2Array = country.get("points", PackedVector2Array())
		if points.size() < 3:
			continue
		polygons.append(points)
		var border := PackedVector2Array()
		for point in points:
			border.append(Vector2(
				(point.x + 180.0) / 360.0 * map_size.x,
				(90.0 - point.y) / 180.0 * map_size.y
			))
		border.append(border[0])
		region_borders.append(border)
	if not polygons.is_empty():
		var iso3 := str(country_iso3_by_map_name.get(country_name, ""))
		region_features.append({
			"id": iso3 + "::CORE",
			"map_country": country_name,
			"name": "Единая провинция",
			"type": "Игровая территория",
			"polygons": polygons,
			"polygon_bounds": [],
			"area_km2": _number_or(country_area_by_map_name.get(country_name, 0.0), 0.0)
		})
	_build_province_fill_shapes()
	if map_viewport != null and map_viewport.get_child_count() > 0:
		var renderer = map_viewport.get_child(0)
		renderer.set("region_borders", region_borders)
		renderer.set("region_shapes", province_fill_shapes)
		map_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		renderer.queue_redraw()
	loaded_region_country_name = country_name
	regions_loaded.emit(country_name, region_features)
	queue_redraw()

func _create_cached_map() -> void:
	if not map_loaded:
		queue_redraw()
		return
	if map_viewport != null and is_instance_valid(map_viewport):
		queue_redraw()
		return
	var map_size := _get_map_size()
	var shapes_for_renderer: Array[Dictionary] = WorldMapData.get_render_shapes(map_size)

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
	renderer.set("map_metrics", country_metrics)
	renderer.set("map_mode", map_mode)
	map_viewport.add_child(renderer)
	map_texture = map_viewport.get_texture()
	queue_redraw()
	if not selected_country.is_empty() and game_state != null and game_state.country_state != null:
		var own_name := str(game_state.country_profile.get("map_name", game_state.country_state.country_name))
		if selected_country == own_name:
			_load_admin_regions(selected_country)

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
	historical_province_shapes.clear()
	if not Historical4X.initialized:
		queue_redraw()
		return
	var scenario_provinces: Array = Historical4X.state.get("provinces", [])
	var by_owner: Dictionary = {}
	for province_value in scenario_provinces:
		if typeof(province_value) != TYPE_DICTIONARY:
			continue
		var province: Dictionary = province_value
		var original_owner := str(province.get("province_of", province.get("owner", "")))
		if not by_owner.has(original_owner):
			by_owner[original_owner] = []
		by_owner[original_owner].append(province)
	for owner_id in by_owner.keys():
		var iso3 := str(HISTORICAL_ISO3.get(str(owner_id), ""))
		if iso3.is_empty():
			continue
		var map_country := ""
		for map_name in country_iso3_by_map_name.keys():
			if str(country_iso3_by_map_name[map_name]) == iso3:
				map_country = str(map_name)
				break
		if map_country.is_empty():
			continue
		var country_polygons: Array[PackedVector2Array] = []
		var country_bounds := Rect2()
		var has_bounds := false
		for country_shape in country_shapes:
			if str(country_shape.get("name", "")) != map_country:
				continue
			var points: PackedVector2Array = country_shape.get("points", PackedVector2Array())
			if points.size() < 3:
				continue
			country_polygons.append(points)
			var bounds: Rect2 = country_shape.get("bounds", Rect2())
			if not has_bounds:
				country_bounds = bounds
				has_bounds = true
			else:
				country_bounds = country_bounds.merge(bounds)
		if country_polygons.is_empty() or not has_bounds:
			continue
		var country_provinces: Array = by_owner[owner_id]
		for province_value in country_provinces:
			var province: Dictionary = province_value
			var province_id := str(province.get("id", ""))
			if not HISTORICAL_PROVINCE_CENTERS.has(province_id):
				continue
			var center: Vector2 = HISTORICAL_PROVINCE_CENTERS[province_id]
			var cell := PackedVector2Array([
				Vector2(country_bounds.position.x - 2.0, country_bounds.position.y - 2.0),
				Vector2(country_bounds.end.x + 2.0, country_bounds.position.y - 2.0),
				Vector2(country_bounds.end.x + 2.0, country_bounds.end.y + 2.0),
				Vector2(country_bounds.position.x - 2.0, country_bounds.end.y + 2.0)
			])
			for other_value in country_provinces:
				var other: Dictionary = other_value
				var other_id := str(other.get("id", ""))
				if other_id == province_id or not HISTORICAL_PROVINCE_CENTERS.has(other_id):
					continue
				var other_center: Vector2 = HISTORICAL_PROVINCE_CENTERS[other_id]
				var normal := other_center - center
				var midpoint := (center + other_center) * 0.5
				cell = _clip_polygon_to_half_plane(cell, midpoint, normal)
				if cell.size() < 3:
					break
			if cell.size() < 3:
				continue
			var clipped_polygons: Array[PackedVector2Array] = []
			for country_polygon in country_polygons:
				var intersections := Geometry2D.intersect_polygons(country_polygon, cell)
				for intersection in intersections:
					if intersection.size() >= 3:
						clipped_polygons.append(intersection)
			if not clipped_polygons.is_empty():
				historical_province_shapes.append({
					"id":province_id,
					"name":str(province.get("name", province_id)),
					"owner":str(province.get("owner", "")),
					"map_country":map_country,
					"polygons":clipped_polygons
				})
	queue_redraw()

func _clip_polygon_to_half_plane(polygon: PackedVector2Array, midpoint: Vector2, normal: Vector2) -> PackedVector2Array:
	var output := PackedVector2Array()
	if polygon.size() < 3:
		return output
	for index in range(polygon.size()):
		var current: Vector2 = polygon[index]
		var following: Vector2 = polygon[(index + 1) % polygon.size()]
		var current_distance := (current - midpoint).dot(normal)
		var following_distance := (following - midpoint).dot(normal)
		var current_inside := current_distance <= 0.0001
		var following_inside := following_distance <= 0.0001
		if current_inside:
			output.append(current)
		if current_inside != following_inside:
			var denominator := current_distance - following_distance
			if absf(denominator) > 0.000001:
				var weight := current_distance / denominator
				output.append(current.lerp(following, weight))
	return output

func _draw_historical_province_overlay(map_size: Vector2, map_scale: float) -> void:
	if historical_province_shapes.is_empty():
		return
	var player_id := str(Historical4X.state.get("player_id", ""))
	for feature in historical_province_shapes:
		var owner := str(feature.get("owner", ""))
		var fill: Color = HISTORICAL_OWNER_COLORS.get(owner, Color("#aeb9c4"))
		if owner == player_id:
			fill = fill.lightened(0.10)
		fill.a = 0.88
		var outline := Color("#26333b", 0.98)
		if str(feature.get("id", "")) == selected_historical_province_id:
			outline = Color("#fff0ad", 1.0)
		for polygon_value in feature.get("polygons", []):
			if not polygon_value is PackedVector2Array or polygon_value.size() < 3:
				continue
			var screen_points := PackedVector2Array()
			for point in polygon_value:
				screen_points.append(Vector2((point.x + 180.0) / 360.0 * map_size.x, (90.0 - point.y) / 180.0 * map_size.y))
			draw_colored_polygon(screen_points, fill)
			var border := screen_points.duplicate()
			border.append(border[0])
			draw_polyline(border, outline, 2.2 / maxf(0.5, map_scale), true)
			draw_polyline(border, Color("#f4ead2", 0.92), 0.85 / maxf(0.5, map_scale), true)
		if zoom_level >= 2.65:
			var province_id := str(feature.get("id", ""))
			if HISTORICAL_PROVINCE_CENTERS.has(province_id):
				var center: Vector2 = HISTORICAL_PROVINCE_CENTERS[province_id]
				var label_point := Vector2((center.x + 180.0) / 360.0 * map_size.x, (90.0 - center.y) / 180.0 * map_size.y)
				var label_text := str(feature.get("name", province_id))
				var font_size := 8.0 / maxf(0.75, map_scale)
				var label_size := ThemeDB.fallback_font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_CENTER, -1, roundi(font_size))
				draw_string(ThemeDB.fallback_font, label_point - Vector2(label_size.x * 0.5, -3.0 / maxf(0.5, map_scale)), label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(font_size), Color("#fff1d2"))
	var armies: Array = Historical4X.state.get("armies", [])
	for army_value in armies:
		if typeof(army_value) != TYPE_DICTIONARY:
			continue
		var army: Dictionary = army_value
		var province_id := str(army.get("location", ""))
		if not HISTORICAL_PROVINCE_CENTERS.has(province_id):
			continue
		var center: Vector2 = HISTORICAL_PROVINCE_CENTERS[province_id]
		var point := Vector2((center.x + 180.0) / 360.0 * map_size.x, (90.0 - center.y) / 180.0 * map_size.y)
		var marker_color := Color("#f0c66f") if str(army.get("owner", "")) == player_id else Color("#d87568")
		draw_circle(point, 5.0 / maxf(0.5, map_scale), Color("#172a31"))
		draw_circle(point, 3.2 / maxf(0.5, map_scale), marker_color)
		draw_string(ThemeDB.fallback_font, point + Vector2(6.0 / maxf(0.5, map_scale), -4.0 / maxf(0.5, map_scale)), "A" + str(army.get("id", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(9.0 / maxf(0.5, map_scale)), Color("#fff1d2"))

func _draw_army_markers(map_size: Vector2, transform_origin: Vector2) -> void:
	if game_state == null or game_state.country_state == null:
		return
	var own_map_name := str(game_state.country_profile.get("map_name", game_state.country_state.country_name))
	var font: Font = ThemeDB.fallback_font
	for world_state_value in game_state.world_states.values():
		if typeof(world_state_value) != TYPE_DICTIONARY:
			continue
		var foreign_state: Dictionary = world_state_value
		var foreign_map_name := str(foreign_state.get("map_name", ""))
		if foreign_map_name.is_empty() or foreign_map_name == own_map_name:
			continue
		var strength := roundi(_number_or(foreign_state.get("army_size", 1000), 1000.0))
		var capital_position := Vector2.INF
		var capital: Dictionary = capital_lookup.get(foreign_map_name, {})
		if not capital.is_empty():
			capital_position = Vector2(
				_number_or(capital.get("longitude", null), 0.0),
				_number_or(capital.get("latitude", null), 0.0)
			)
		if capital_position == Vector2.INF:
			continue
		var screen_position := _geographic_to_screen(capital_position.x, capital_position.y, map_size, transform_origin)
		if not _point_is_visible(screen_position):
			continue
		draw_circle(screen_position, 5.5, Color("#162a36"), true)
		draw_circle(screen_position, 3.5, Color("#76a8c4"), true)
		var strength_label := "%dk" % maxi(1, roundi(strength * 1.0 / 1000.0))
		draw_string(font, screen_position + Vector2(7, -5), strength_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#dcecf4"))
	for army in game_state.armies:
		var location := str(army.get("location", ""))
		var destination := str(army.get("destination", ""))
		var origin_geo := _find_campaign_city(location, own_map_name)
		if origin_geo == Vector2.INF:
			continue
		var origin := _geographic_to_screen(origin_geo.x, origin_geo.y, map_size, transform_origin)
		if not _point_is_visible(origin):
			continue
		if not destination.is_empty():
			var destination_geo := _find_campaign_city(destination, own_map_name)
			if destination_geo != Vector2.INF:
				var destination_point := _geographic_to_screen(destination_geo.x, destination_geo.y, map_size, transform_origin)
				if _point_is_visible(destination_point):
					draw_line(origin, destination_point, Color("#f1c96e", 0.9), 2.0, true)
					draw_circle(destination_point, 5.0, Color("#263b48"), true)
					draw_circle(destination_point, 3.0, Color("#f1c96e"), true)
		draw_circle(origin, 8.0, Color("#172a31"), true)
		draw_circle(origin, 6.0, Color("#e1b85f"), true)
		draw_circle(origin, 3.0, Color("#253e4a"), true)
		var unit_label := "А" + str(army.get("id", ""))
		draw_string(font, origin + Vector2(9, -7), unit_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#fff1c8"))

func _find_campaign_city(city_name: String, country_name: String) -> Vector2:
	for city in city_points:
		if str(city.get("name", "")) == city_name and str(city.get("country", "")) == country_name:
			return Vector2(
				_number_or(city.get("longitude", null), 0.0),
				_number_or(city.get("latitude", null), 0.0)
			)
	for capital in capital_points:
		if str(capital.get("name", "")) == city_name and str(capital.get("country", "")) == country_name:
			return Vector2(
				_number_or(capital.get("longitude", null), 0.0),
				_number_or(capital.get("latitude", null), 0.0)
			)
	return Vector2.INF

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
	_draw_region_names(map_size, transform_origin, font, occupied_labels)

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

func _draw_region_names(map_size: Vector2, transform_origin: Vector2, font: Font, occupied_labels: Dictionary) -> void:
	if zoom_level < 2.8 or region_features.is_empty():
		return
	for feature_value in region_features:
		if typeof(feature_value) != TYPE_DICTIONARY:
			continue
		var feature: Dictionary = feature_value
		var polygons_value = feature.get("polygons", [])
		if typeof(polygons_value) != TYPE_ARRAY or polygons_value.is_empty():
			continue
		var polygon: PackedVector2Array = polygons_value[0]
		if polygon.size() < 3:
			continue
		var center: Vector2 = feature.get("label_position", Vector2.ZERO)
		if center == Vector2.ZERO:
			continue
		var screen_point := _geographic_to_screen(center.x, center.y, map_size, transform_origin)
		if not _point_is_visible(screen_point):
			continue
		var label := str(feature.get("name", ""))
		var label_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, 8)
		if label_size.x > 105.0:
			continue
		var label_rect := Rect2(screen_point - Vector2(label_size.x * 0.5, 6.0), Vector2(label_size.x + 10.0, 16.0))
		if not _label_is_free(label_rect, occupied_labels):
			continue
		draw_string(font, screen_point + Vector2(-label_size.x * 0.5, 0.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#fff4df", 0.96))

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

func _select_country_at(mouse_position: Vector2) -> void:
	var map_size := _get_map_size()
	var map_scale := _get_base_map_scale() * zoom_level
	var transform_origin := (size - map_size * map_scale) * 0.5 + map_offset
	var local_point := (mouse_position - transform_origin) / map_scale
	if local_point.x < 0.0 or local_point.y < 0.0 or local_point.x > map_size.x or local_point.y > map_size.y:
		empty_space_clicked.emit()
		return
	var geographic_point := Vector2(
		local_point.x / map_size.x * 360.0 - 180.0,
		90.0 - local_point.y / map_size.y * 180.0
	)
	for province_value in historical_province_shapes:
		var province_feature: Dictionary = province_value
		for polygon_value in province_feature.get("polygons", []):
			if polygon_value is PackedVector2Array and Geometry2D.is_point_in_polygon(geographic_point, polygon_value):
				selected_historical_province_id = str(province_feature.get("id", ""))
				historical_province_selected.emit(selected_historical_province_id, str(province_feature.get("name", "Провинция")))
				queue_redraw()
				return
	if not region_features.is_empty():
		for region_value in region_features:
			if typeof(region_value) != TYPE_DICTIONARY:
				continue
			var region: Dictionary = region_value
			if str(region.get("map_country", "")) != selected_country:
				continue
			var polygons_value = region.get("polygons", [])
			var bounds_value: Array = region.get("polygon_bounds", [])
			if typeof(polygons_value) != TYPE_ARRAY:
				continue
			for polygon_index in range(polygons_value.size()):
				var polygon_value = polygons_value[polygon_index]
				if not polygon_value is PackedVector2Array:
					continue
				if polygon_index < bounds_value.size() and not bounds_value[polygon_index].has_point(geographic_point):
					continue
				if Geometry2D.is_point_in_polygon(geographic_point, polygon_value):
					var selected_id := str(region.get("id", ""))
					region_selected.emit(selected_id, str(region.get("name", "Регион")))
					if map_viewport != null and map_viewport.get_child_count() > 0:
						var renderer = map_viewport.get_child(0)
						renderer.set("selected_region_id", selected_id)
						map_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
						renderer.queue_redraw()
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
		var polygon: PackedVector2Array = country["points"]
		if Geometry2D.is_point_in_polygon(geographic_point, polygon):
			var clicked_country := str(country["name"])
			var selection_changed := clicked_country != selected_country
			selected_country = clicked_country
			# Always emit: clicking the already-selected country must reopen its
			# inspector after the player dismissed it by clicking the ocean.
			country_selected.emit(selected_country)
			# Provinces are loaded only once for the campaign's own country.
			if selection_changed or loaded_region_country_name != clicked_country:
				_load_admin_regions(clicked_country)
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
