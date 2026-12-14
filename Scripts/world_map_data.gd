extends Node

const DATA_PATH := "res://Data/world_countries.txt"
const CITIES_PATH := "res://Data/world_cities.json"
const CAPITALS_PATH := "res://Data/current_capitals.json"
const PROFILES_PATH := "res://Data/world_country_profiles.json"
const PROVINCES_PATH := "res://Data/world_provinces.json"
const DATA_2025_PATH := "res://Data/world_countries_2025.txt"
const PROVINCES_2025_PATH := "res://Data/world_provinces_2025.json"
const PROVINCE_ID_MAP_PATH := "res://Data/province_id_map.png"
const PROVINCE_ID_MAP_2025_PATH := "res://Data/province_id_map_2025.png"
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
const PROVINCE_GRID_COLUMNS := 72
const PROVINCE_GRID_ROWS := 36

var loaded := false
var loaded_scenario_id := ""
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
var country_profiles: Array[Dictionary] = []
var country_iso2_by_map_name: Dictionary = {}
var country_name_by_iso2: Dictionary = {}
var country_color_by_iso2: Dictionary = {}
var provinces: Array[Dictionary] = []
var province_by_id: Dictionary = {}
var province_spatial_grid: Dictionary = {}
var province_label_data: Array[Dictionary] = []
var province_render_shapes_cache: Array[Dictionary] = []
var province_render_cache_size := Vector2.ZERO
var provinces_loaded := false
var last_load_time_ms := 0.0
var province_id_image: Image
var province_id_by_numeric: Array[String] = [""]
var province_numeric_by_id: Dictionary = {}
var province_id_map_loaded := false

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

func _has_2025_map_files() -> bool:
	return FileAccess.file_exists(DATA_2025_PATH) and FileAccess.file_exists(PROVINCES_2025_PATH)

func _active_data_path() -> String:
	if str(GameState.pending_scenario_id) == "world_2025" and _has_2025_map_files():
		return DATA_2025_PATH
	return DATA_PATH

func _active_provinces_path() -> String:
	if str(GameState.pending_scenario_id) == "world_2025" and _has_2025_map_files():
		return PROVINCES_2025_PATH
	return PROVINCES_PATH

func _clear_loaded_data() -> void:
	country_shapes.clear()
	country_spatial_grid.clear()
	country_label_data.clear()
	city_points.clear()
	capital_points.clear()
	capital_lookup.clear()
	country_iso3_by_map_name.clear()
	country_area_by_map_name.clear()
	render_shapes_cache.clear()
	render_cache_size = Vector2.ZERO
	country_color_by_name.clear()
	country_profiles.clear()
	country_iso2_by_map_name.clear()
	country_name_by_iso2.clear()
	country_color_by_iso2.clear()
	provinces.clear()
	province_by_id.clear()
	province_id_by_numeric = [""]
	province_numeric_by_id.clear()
	province_id_image = null
	province_id_map_loaded = false
	province_spatial_grid.clear()
	province_label_data.clear()
	province_render_shapes_cache.clear()
	province_render_cache_size = Vector2.ZERO
	map_loaded = false
	provinces_loaded = false

func ensure_loaded() -> void:
	var requested_scenario := str(GameState.pending_scenario_id)
	if loaded and loaded_scenario_id == requested_scenario:
		return
	var load_started_usec := Time.get_ticks_usec()
	if loaded:
		_clear_loaded_data()
		loaded = false
	if requested_scenario == "world_2025" and not _has_2025_map_files():
		push_warning("Не найден импорт границ 2025 года. Временно используется базовая карта; это не подтверждённый срез 2025.")
	_load_country_shapes()
	_load_profile_index()
	_load_provinces()
	_load_cities()
	_load_capitals()
	loaded = true
	loaded_scenario_id = requested_scenario
	last_load_time_ms = float(Time.get_ticks_usec() - load_started_usec) / 1000.0
	print("WorldMapData load: %.1f ms (%d provinces, ID map: %s)" % [last_load_time_ms, provinces.size(), str(province_id_map_loaded)])

func _get_country_color(country_name: String) -> Color:
	if country_color_by_name.has(country_name):
		return country_color_by_name[country_name]
	var color_index := country_color_by_name.size()
	var country_color: Color = LAND_PALETTE[posmod(color_index, LAND_PALETTE.size())]
	country_color_by_name[country_name] = country_color
	return country_color

func _load_country_shapes() -> void:
	var data_path := _active_data_path()
	if not FileAccess.file_exists(data_path):
		push_error("Не найден файл границ стран: " + data_path)
		return
	var file := FileAccess.open(data_path, FileAccess.READ)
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
	country_label_data.clear()
	var largest: Dictionary = {}
	for shape in country_shapes:
		var name := str(shape.get("name", ""))
		var points: PackedVector2Array = shape.get("points", PackedVector2Array())
		if points.size() < 3:
			continue
		var cross_sum := 0.0
		var centroid_x := 0.0
		var centroid_y := 0.0
		for index in range(points.size()):
			var current: Vector2 = points[index]
			var next: Vector2 = points[(index + 1) % points.size()]
			var cross := current.x * next.y - next.x * current.y
			cross_sum += cross
			centroid_x += (current.x + next.x) * cross
			centroid_y += (current.y + next.y) * cross
		var area := absf(cross_sum) * 0.5
		if area <= 0.0001:
			continue
		var center := Vector2(centroid_x / (3.0 * cross_sum), centroid_y / (3.0 * cross_sum))
		if not Geometry2D.is_point_in_polygon(center, points):
			var bounds: Rect2 = shape.get("bounds", Rect2())
			center = bounds.get_center()
		var bounds: Rect2 = shape.get("bounds", Rect2())
		if not largest.has(name) or area > float(largest[name].get("area", 0.0)):
			largest[name] = {"area": area, "bounds": bounds, "center": center}
	for name in largest.keys():
		var entry: Dictionary = largest[name]
		var bounds: Rect2 = entry["bounds"]
		var center: Vector2 = entry["center"]
		country_label_data.append({
			"name": str(name),
			"longitude": center.x,
			"latitude": center.y,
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
		country_profiles.append(profile)
		var map_name := str(profile.get("map_name", profile.get("name", "")))
		var iso3 := str(profile.get("iso3", ""))
		var iso2 := str(profile.get("id", ""))
		country_iso3_by_map_name[map_name] = iso3
		country_iso2_by_map_name[map_name] = iso2
		country_name_by_iso2[iso2] = map_name
		country_area_by_map_name[map_name] = _number_or(profile.get("area_km2", 0.0))
		for country_shape in country_shapes:
			if str(country_shape.get("name", "")) == map_name:
				country_color_by_iso2[iso2] = country_shape.get("color", _get_country_color(map_name))
				break

func _province_grid_key(column: int, row: int) -> String:
	return "%d:%d" % [column, row]

func _load_provinces() -> void:
	provinces.clear()
	province_by_id.clear()
	province_id_by_numeric = [""]
	province_numeric_by_id.clear()
	province_id_image = null
	province_id_map_loaded = false
	province_spatial_grid.clear()
	province_label_data.clear()
	var provinces_path := _active_provinces_path()
	if not FileAccess.file_exists(provinces_path):
		push_error("Не найдена локальная база провинций: " + provinces_path + ". Запустите Tools/generate_world_provinces.py.")
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(provinces_path))
	if typeof(parsed) != TYPE_DICTIONARY or int(parsed.get("version", 0)) != 1:
		push_error("База провинций имеет неподдерживаемый формат.")
		return
	var province_values = parsed.get("provinces", [])
	if typeof(province_values) != TYPE_ARRAY:
		push_error("В базе провинций отсутствует массив provinces.")
		return
	for source_index in range(province_values.size()):
		var province_value = province_values[source_index]
		if typeof(province_value) != TYPE_DICTIONARY:
			province_id_by_numeric.append("")
			continue
		var source: Dictionary = province_value
		var points := PackedVector2Array()
		for coordinate in source.get("polygon", []):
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
		var center_value = source.get("center", [])
		var center := Vector2(_number_or(center_value[0], 0.0), _number_or(center_value[1], 0.0)) if typeof(center_value) == TYPE_ARRAY and center_value.size() >= 2 else points[0]
		var province: Dictionary = source.duplicate(true)
		province["points"] = points
		province["bounds"] = Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x, max_y - min_y))
		province["center_point"] = center
		var index := provinces.size()
		var numeric_id := source_index + 1
		province["numeric_id"] = numeric_id
		provinces.append(province)
		var province_id := str(province.get("id", ""))
		province_by_id[province_id] = index
		while province_id_by_numeric.size() <= numeric_id:
			province_id_by_numeric.append("")
		province_id_by_numeric[numeric_id] = province_id
		province_numeric_by_id[province_id] = numeric_id
		var bounds: Rect2 = province["bounds"]
		var min_column := clampi(floori((bounds.position.x + 180.0) / 360.0 * PROVINCE_GRID_COLUMNS), 0, PROVINCE_GRID_COLUMNS - 1)
		var max_column := clampi(floori((bounds.end.x + 180.0) / 360.0 * PROVINCE_GRID_COLUMNS), 0, PROVINCE_GRID_COLUMNS - 1)
		var min_row := clampi(floori((90.0 - bounds.end.y) / 180.0 * PROVINCE_GRID_ROWS), 0, PROVINCE_GRID_ROWS - 1)
		var max_row := clampi(floori((90.0 - bounds.position.y) / 180.0 * PROVINCE_GRID_ROWS), 0, PROVINCE_GRID_ROWS - 1)
		for row in range(min_row, max_row + 1):
			for column in range(min_column, max_column + 1):
				var key := _province_grid_key(column, row)
				if not province_spatial_grid.has(key):
					province_spatial_grid[key] = []
				province_spatial_grid[key].append(index)
		province_label_data.append({
			"id": str(province.get("id", "")),
			"name": str(province.get("name", "unknown")),
			"longitude": center.x,
			"latitude": center.y,
			"width": bounds.size.x,
			"height": bounds.size.y,
			"area_km2": _number_or(province.get("area_km2", 0.0))
		})
	while province_id_by_numeric.size() <= province_values.size():
		province_id_by_numeric.append("")
	provinces_loaded = provinces.size() >= 1500
	_load_province_id_map()
	if not provinces_loaded:
		push_error("Локальная база содержит только %d провинций; ожидается не менее 1500." % provinces.size())
	province_render_shapes_cache.clear()

func _load_province_id_map() -> void:
	# If 2025 source boundaries are unavailable, _active_provinces_path()
	# deliberately falls back to the base data and must use its matching ID map.
	var has_2025_source := str(GameState.pending_scenario_id) == "world_2025" and _has_2025_map_files()
	var path := PROVINCE_ID_MAP_2025_PATH if has_2025_source else PROVINCE_ID_MAP_PATH
	if not ResourceLoader.exists(path):
		return
	var loaded_texture := ResourceLoader.load(path) as Texture2D
	if loaded_texture == null:
		push_warning("Province ID map texture could not be loaded: " + path)
		return
	var loaded_image := loaded_texture.get_image()
	if loaded_image == null or loaded_image.is_empty():
		push_warning("Province ID map is missing or empty: " + path)
		return
	var image_format := loaded_image.get_format()
	if image_format != Image.FORMAT_RGB8 and image_format != Image.FORMAT_RGBA8:
		push_warning("Province ID map is not lossless 8-bit RGB/RGBA: " + path)
		return
	var image_width := loaded_image.get_width()
	var image_height := loaded_image.get_height()
	if image_width < 4096 or image_height < 2048 or absf(float(image_width) / float(image_height) - 2.0) > 0.01:
		push_warning("Province ID map must be a high-resolution 2:1 equirectangular texture (at least 4096x2048): " + path)
		return
	var expected_ids := province_id_by_numeric.size() - 1
	if expected_ids <= 0 or expected_ids != provinces.size():
		push_warning("Province ID map index does not match the loaded province database: " + path)
		return
	province_id_image = loaded_image
	province_id_map_loaded = image_width > 0 and image_height > 0

func get_province_id_at_map_uv(map_uv: Vector2) -> String:
	if not province_id_map_loaded or province_id_image == null:
		return ""
	if map_uv.x < 0.0 or map_uv.y < 0.0 or map_uv.x >= 1.0 or map_uv.y >= 1.0:
		return ""
	var pixel := Vector2i(
		clampi(floori(map_uv.x * province_id_image.get_width()), 0, province_id_image.get_width() - 1),
		clampi(floori(map_uv.y * province_id_image.get_height()), 0, province_id_image.get_height() - 1)
	)
	var encoded := province_id_image.get_pixelv(pixel)
	var numeric_id := roundi(encoded.r * 255.0) * 65536 + roundi(encoded.g * 255.0) * 256 + roundi(encoded.b * 255.0)
	if numeric_id <= 0 or numeric_id >= province_id_by_numeric.size():
		return ""
	return province_id_by_numeric[numeric_id]

func get_province_by_numeric_id(numeric_id: int) -> Dictionary:
	if numeric_id <= 0 or numeric_id >= province_id_by_numeric.size():
		return {}
	return get_province_by_id(province_id_by_numeric[numeric_id])

func get_province_at(geographic_point: Vector2) -> Dictionary:
	var column := clampi(floori((geographic_point.x + 180.0) / 360.0 * PROVINCE_GRID_COLUMNS), 0, PROVINCE_GRID_COLUMNS - 1)
	var row := clampi(floori((90.0 - geographic_point.y) / 180.0 * PROVINCE_GRID_ROWS), 0, PROVINCE_GRID_ROWS - 1)
	var candidates: Array = province_spatial_grid.get(_province_grid_key(column, row), [])
	for index_value in candidates:
		var index := int(index_value)
		if index < 0 or index >= provinces.size():
			continue
		var province: Dictionary = provinces[index]
		var bounds: Rect2 = province.get("bounds", Rect2())
		if bounds.has_point(geographic_point) and Geometry2D.is_point_in_polygon(geographic_point, province.get("points", PackedVector2Array())):
			return province
	return {}

func get_province_by_id(province_id: String) -> Dictionary:
	var index := int(province_by_id.get(province_id, -1))
	return provinces[index] if index >= 0 and index < provinces.size() else {}

func get_campaign_provinces() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for source in provinces:
		var province: Dictionary = source.duplicate(true)
		var owner_id := str(province.get("owner", province.get("country", "")))
		province.erase("points")
		province.erase("bounds")
		province.erase("center_point")
		province.erase("polygon")
		province["province_of"] = owner_id
		province["original_owner"] = owner_id
		province["owner"] = owner_id
		province["occupied_by"] = ""
		province["population"] = _number_or(province.get("population_millions", 0.0))
		province["gold"] = _number_or(province.get("gold", province.get("income", 0.0)))
		province["food"] = _number_or(province.get("food", 0.0))
		province["materials"] = _number_or(province.get("materials", 0.0))
		province["garrison"] = _number_or(province.get("garrison", 0.0))
		province["buildings"] = province.get("buildings", []).duplicate(true)
		result.append(province)
	return result

func _append_render_triangle(target: Array[PackedVector2Array], a: Vector2, b: Vector2, c: Vector2) -> void:
	if not is_finite(a.x) or not is_finite(a.y) or not is_finite(b.x) or not is_finite(b.y) or not is_finite(c.x) or not is_finite(c.y):
		return
	if absf((b - a).cross(c - a)) < 0.0001:
		return
	target.append(PackedVector2Array([a, b, c]))

func get_province_render_shapes(map_size: Vector2) -> Array[Dictionary]:
	if not province_render_shapes_cache.is_empty() and province_render_cache_size == map_size:
		return province_render_shapes_cache
	province_render_shapes_cache.clear()
	province_render_cache_size = map_size
	for province in provinces:
		var points: PackedVector2Array = province.get("points", PackedVector2Array())
		var screen_points := PackedVector2Array()
		for point in points:
			screen_points.append(Vector2((point.x + 180.0) / 360.0 * map_size.x, (90.0 - point.y) / 180.0 * map_size.y))
		if screen_points.size() < 3:
			continue
		var indices := Geometry2D.triangulate_polygon(screen_points)
		var triangles: Array[PackedVector2Array] = []
		for i in range(0, indices.size(), 3):
			if i + 2 < indices.size():
				_append_render_triangle(triangles, screen_points[indices[i]], screen_points[indices[i + 1]], screen_points[indices[i + 2]])
		if triangles.is_empty():
			for i in range(1, screen_points.size() - 1):
				_append_render_triangle(triangles, screen_points[0], screen_points[i], screen_points[i + 1])
		if triangles.is_empty():
			continue
		var border := screen_points.duplicate()
		border.append(border[0])
		var country_name := str(province.get("country_name", ""))
		var owner_id := str(province.get("owner", ""))
		var owner_color: Color = country_color_by_iso2.get(owner_id, country_color_by_name.get(country_name, Color("#aeb9c4")))
		province_render_shapes_cache.append({
			"id": str(province.get("id", "")),
			"numeric_id": int(province.get("numeric_id", 0)),
			"name": str(province.get("name", "")),
			"country": str(province.get("country", "")),
			"country_name": country_name,
			"owner": owner_id,
			"population": _number_or(province.get("population", 0.0)),
			"income": _number_or(province.get("income", 0.0)),
			"resource": str(province.get("resource", "none")),
			"capital": bool(province.get("capital", false)),
			"center": province.get("center_point", Vector2.ZERO),
			"area_km2": _number_or(province.get("area_km2", 0.0)),
			"triangles": triangles,
			"border": border,
			"color": owner_color
		})
	return province_render_shapes_cache

func get_render_shapes(map_size: Vector2) -> Array[Dictionary]:
	if not render_shapes_cache.is_empty() and render_cache_size == map_size:
		return render_shapes_cache
	render_shapes_cache.clear()
	render_cache_size = map_size
	for country in country_shapes:
		var screen_points := PackedVector2Array()
		var render_points: PackedVector2Array = country.get("render_points", country["points"])
		for point in render_points:
			screen_points.append(Vector2((point.x + 180.0) / 360.0 * map_size.x, (90.0 - point.y) / 180.0 * map_size.y))
		if screen_points.size() < 3:
			continue
		var indices := Geometry2D.triangulate_polygon(screen_points)
		var triangles: Array[PackedVector2Array] = []
		for i in range(0, indices.size(), 3):
			if i + 2 < indices.size():
				_append_render_triangle(triangles, screen_points[indices[i]], screen_points[indices[i + 1]], screen_points[indices[i + 2]])
		if triangles.is_empty():
			for i in range(1, screen_points.size() - 1):
				_append_render_triangle(triangles, screen_points[0], screen_points[i], screen_points[i + 1])
		if triangles.is_empty():
			continue
		var border := screen_points.duplicate()
		border.append(border[0])
		render_shapes_cache.append({
			"name": str(country.get("name", "")),
			"triangles": triangles,
			"border": border,
			"color": country["color"]
		})
	return render_shapes_cache
