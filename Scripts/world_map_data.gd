extends Node

const DATA_PATH := "res://Data/world_countries.txt"
const CITIES_PATH := "res://Data/world_cities.json"
const CAPITALS_PATH := "res://Data/current_capitals.json"
const PROFILES_PATH := "res://Data/world_country_profiles.json"
const LAND_PALETTE: Array[Color] = [
	Color("#8fbf72"), Color("#d6a35c"), Color("#78a9cf"), Color("#d47b6d"),
	Color("#b08acb"), Color("#d7c36a"), Color("#64ad9b"), Color("#d28ba5"),
	Color("#9bb7df"), Color("#b5a16b"), Color("#75a77b"), Color("#c58c5d"),
	Color("#6ea8b0"), Color("#c97882"), Color("#a3b96f"), Color("#a68ac0"),
	Color("#7e9fc9"), Color("#d0ae7d"), Color("#6fa58b"), Color("#c47e63"),
	Color("#9ebfae"), Color("#d4a64e"), Color("#7d91bd"), Color("#b59a72"),
	Color("#82b35e"), Color("#ca7e9a"), Color("#5d9bb8"), Color("#c49a81"),
	Color("#a1b77f"), Color("#a77db1"), Color("#dfbd63"), Color("#679c80"),
	Color("#d18f55"), Color("#779bc0"), Color("#bd7770"), Color("#8da95d"),
	Color("#a88bc7"), Color("#d4b28d"), Color("#5fa99e"), Color("#d18aa9"),
	Color("#8daed6"), Color("#b89b58"), Color("#82a879"), Color("#c47e75"),
	Color("#9c86bd"), Color("#d0b85e"), Color("#6e9db0"), Color("#c68d65")
]
const GRID_COLUMNS := 36
const GRID_ROWS := 18

var loaded := false
var map_loaded := false
var country_shapes: Array[Dictionary] = []
var country_spatial_grid: Dictionary = {}
var country_label_data: Array[Dictionary] = []
var city_points: Array[Dictionary] = []
var capital_points: Array[Dictionary] = []
var capital_lookup: Dictionary = {}
var country_iso3_by_map_name: Dictionary = {}
var country_area_by_map_name: Dictionary = {}
var render_shapes_cache: Array[Dictionary] = []
var render_cache_size := Vector2.ZERO
var country_color_by_name: Dictionary = {}

func _number_or(value: Variant, fallback: float = 0.0) -> float:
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

func ensure_loaded() -> void:
	if loaded:
		return
	_load_country_shapes()
	_load_cities()
	_load_capitals()
	_load_profile_index()
	loaded = true

func _get_country_color(country_name: String) -> Color:
	if country_color_by_name.has(country_name):
		return country_color_by_name[country_name]
	var color_index := country_color_by_name.size()
	var country_color: Color = LAND_PALETTE[posmod(color_index, LAND_PALETTE.size())]
	country_color_by_name[country_name] = country_color
	return country_color

func _load_country_shapes() -> void:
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
	for feature_value in parsed["features"]:
		if typeof(feature_value) != TYPE_DICTIONARY:
			continue
		var feature: Dictionary = feature_value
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
		var country_color: Color = _get_country_color(country_name)
		for polygon in polygons:
			if typeof(polygon) != TYPE_ARRAY or polygon.is_empty():
				continue
			var ring = polygon[0]
			if typeof(ring) != TYPE_ARRAY or ring.size() < 3:
				continue
			var points := PackedVector2Array()
			for coordinate in ring:
				if typeof(coordinate) == TYPE_ARRAY and coordinate.size() >= 2:
					points.append(Vector2(_number_or(coordinate[0]), _number_or(coordinate[1])))
			if points.size() > 3 and points[0].is_equal_approx(points[points.size() - 1]):
				points.remove_at(points.size() - 1)
			if points.size() < 3:
				continue
			var min_x := points[0].x
			var max_x := points[0].x
			var min_y := points[0].y
			var max_y := points[0].y
			for point in points:
				min_x = minf(min_x, point.x)
				max_x = maxf(max_x, point.x)
				min_y = minf(min_y, point.y)
				max_y = maxf(max_y, point.y)
			var render_points := _simplify_map_polyline(points, 0.055)
			if render_points.size() < 3:
				render_points = points
			country_shapes.append({
				"name": country_name,
				"points": points,
				"render_points": render_points,
				"bounds": Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x, max_y - min_y)),
				"color": country_color
			})
	_build_spatial_grid()
	_build_country_labels()
	map_loaded = not country_shapes.is_empty()

func _build_spatial_grid() -> void:
	for shape_index in range(country_shapes.size()):
		var bounds: Rect2 = country_shapes[shape_index].get("bounds", Rect2())
		var min_column := clampi(floori((bounds.position.x + 180.0) / 360.0 * GRID_COLUMNS), 0, GRID_COLUMNS - 1)
		var max_column := clampi(floori((bounds.end.x + 180.0) / 360.0 * GRID_COLUMNS), 0, GRID_COLUMNS - 1)
		var min_row := clampi(floori((90.0 - bounds.end.y) / 180.0 * GRID_ROWS), 0, GRID_ROWS - 1)
		var max_row := clampi(floori((90.0 - bounds.position.y) / 180.0 * GRID_ROWS), 0, GRID_ROWS - 1)
		for row in range(min_row, max_row + 1):
			for column in range(min_column, max_column + 1):
				var key := "%d:%d" % [column, row]
				if not country_spatial_grid.has(key):
					country_spatial_grid[key] = []
				country_spatial_grid[key].append(shape_index)

func _build_country_labels() -> void:
	var largest: Dictionary = {}
	for shape in country_shapes:
		var name := str(shape.get("name", ""))
		var bounds: Rect2 = shape.get("bounds", Rect2())
		var area := bounds.size.x * bounds.size.y
		if not largest.has(name) or area > _number_or(largest[name].get("area", 0.0)):
			largest[name] = {"area": area, "bounds": bounds}
	for name in largest.keys():
		var bounds: Rect2 = largest[name]["bounds"]
		country_label_data.append({
			"name": str(name),
			"longitude": bounds.position.x + bounds.size.x * 0.5,
			"latitude": bounds.position.y + bounds.size.y * 0.5,
			"width": bounds.size.x,
			"height": bounds.size.y
		})

func _load_cities() -> void:
	if not FileAccess.file_exists(CITIES_PATH):
		return
	var file := FileAccess.open(CITIES_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	for place_value in parsed.get("places", []):
		if typeof(place_value) != TYPE_DICTIONARY:
			continue
		var place: Dictionary = place_value
		city_points.append({
			"name": str(place.get("n", "")),
			"country": str(place.get("c", "")),
			"longitude": _number_or(place.get("x", 0.0)),
			"latitude": _number_or(place.get("y", 0.0)),
			"capital": false,
			"population": roundi(_number_or(place.get("p", 0)))
		})

func _load_capitals() -> void:
	if not FileAccess.file_exists(CAPITALS_PATH):
		return
	var file := FileAccess.open(CAPITALS_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	for place_value in parsed.get("capitals", []):
		if typeof(place_value) != TYPE_DICTIONARY:
			continue
		var place: Dictionary = place_value
		var capital := {
			"country": str(place.get("country", "")),
			"name": str(place.get("name", "")),
			"role": str(place.get("role", "capital")),
			"longitude": _number_or(place.get("x", 0.0)),
			"latitude": _number_or(place.get("y", 0.0))
		}
		capital_points.append(capital)
		capital_lookup[str(capital["country"])] = capital

func _load_profile_index() -> void:
	if not FileAccess.file_exists(PROFILES_PATH):
		return
	var file := FileAccess.open(PROFILES_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	for profile_value in parsed.get("profiles", []):
		if typeof(profile_value) != TYPE_DICTIONARY:
			continue
		var profile: Dictionary = profile_value
		var map_name := str(profile.get("map_name", profile.get("name", "")))
		country_iso3_by_map_name[map_name] = str(profile.get("iso3", ""))
		country_area_by_map_name[map_name] = _number_or(profile.get("area_km2", 0.0))

func get_render_shapes(map_size: Vector2) -> Array[Dictionary]:
	if not render_shapes_cache.is_empty() and render_cache_size == map_size:
		return render_shapes_cache
	render_shapes_cache.clear()
	render_cache_size = map_size
	for country in country_shapes:
		var screen_points := PackedVector2Array()
		var render_points: PackedVector2Array = country.get("render_points", country["points"])
		for point in render_points:
			screen_points.append(Vector2(
				(point.x + 180.0) / 360.0 * map_size.x,
				(90.0 - point.y) / 180.0 * map_size.y
			))
		if screen_points.size() < 3:
			continue
		var indices := Geometry2D.triangulate_polygon(screen_points)
		var triangles: Array[PackedVector2Array] = []
		for index in range(0, indices.size(), 3):
			if index + 2 >= indices.size():
				break
			triangles.append(PackedVector2Array([
				screen_points[indices[index]],
				screen_points[indices[index + 1]],
				screen_points[indices[index + 2]]
			]))
		if triangles.is_empty():
			for index in range(1, screen_points.size() - 1):
				triangles.append(PackedVector2Array([screen_points[0], screen_points[index], screen_points[index + 1]]))
		var border := screen_points.duplicate()
		border.append(border[0])
		render_shapes_cache.append({
			"name": str(country.get("name", "")),
			"triangles": triangles,
			"border": border,
			"color": country["color"]
		})
	return render_shapes_cache
