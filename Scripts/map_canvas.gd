extends Control

signal country_selected(country_name: String)

const DATA_PATH := "res://Data/world_countries.txt"
const CITIES_PATH := "res://Data/world_cities.json"
const MAP_RENDERER_SCRIPT = preload("res://Scripts/map_renderer.gd")
const LAND_PALETTE: Array[Color] = [
	Color("#c9bd98"), Color("#b9b28f"), Color("#d0c39e"), Color("#b7ad88"),
	Color("#c4b38f"), Color("#c1bb9c"), Color("#b8b69a"), Color("#cdbb9a")
]

var zoom_level: float = 1.0
var map_offset := Vector2.ZERO
var dragging := false
var press_position := Vector2.ZERO
var last_mouse_position := Vector2.ZERO
var country_shapes: Array[Dictionary] = []
var city_points: Array[Dictionary] = []
var map_loaded := false
var map_viewport: SubViewport
var map_texture: ViewportTexture
var selected_country := ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_load_country_data()
	_load_city_data()
	call_deferred("_create_cached_map")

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
					points.append(Vector2(float(coordinate[0]), float(coordinate[1])))
			if points.size() > 3 and points[0].is_equal_approx(points[points.size() - 1]):
				points.remove_at(points.size() - 1)
			if points.size() >= 3:
				country_shapes.append({"name": country_name, "points": points, "color": country_color})
	map_loaded = not country_shapes.is_empty()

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
		city_points.append({
			"name": str(place.get("n", "")),
			"country": str(place.get("c", "")),
			"longitude": float(place.get("x", 0.0)),
			"latitude": float(place.get("y", 0.0)),
			"capital": bool(place.get("k", false)),
			"population": int(place.get("p", 0))
		})

func _create_cached_map() -> void:
	if not map_loaded:
		queue_redraw()
		return
	var map_size := _get_map_size()
	var shapes_for_renderer: Array[Dictionary] = []
	for country in country_shapes:
		var screen_points := PackedVector2Array()
		for point in country["points"]:
			var px: float = (point.x + 180.0) / 360.0 * map_size.x
			var py: float = (90.0 - point.y) / 180.0 * map_size.y
			screen_points.append(Vector2(px, py))
		var indices := Geometry2D.triangulate_polygon(screen_points)
		var triangles: Array[PackedVector2Array] = []
		if indices.size() >= 3:
			for i in range(0, indices.size(), 3):
				if i + 2 >= indices.size():
					break
				triangles.append(PackedVector2Array([
					screen_points[indices[i]],
					screen_points[indices[i + 1]],
					screen_points[indices[i + 2]]
				]))
		else:
			# Fallback for geometries rejected by the triangulator.
			for i in range(1, screen_points.size() - 1):
				triangles.append(PackedVector2Array([screen_points[0], screen_points[i], screen_points[i + 1]]))
		var border := screen_points.duplicate()
		border.append(border[0])
		shapes_for_renderer.append({
			"triangles": triangles,
			"border": border,
			"color": country["color"]
		})

	map_viewport = SubViewport.new()
	map_viewport.size = Vector2i(maxi(1, int(map_size.x)), maxi(1, int(map_size.y)))
	map_viewport.transparent_bg = false
	map_viewport.disable_3d = true
	map_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(map_viewport)

	var renderer := Node2D.new()
	renderer.set_script(MAP_RENDERER_SCRIPT)
	renderer.set("map_size", map_size)
	renderer.set("render_shapes", shapes_for_renderer)
	map_viewport.add_child(renderer)
	map_texture = map_viewport.get_texture()
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#667b7c"))
	if map_texture == null:
		draw_string(ThemeDB.fallback_font, Vector2(30, 60), "Загрузка карты стран...", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("#f0e8d2"))
		return

	var map_size := _get_map_size()
	var map_position := (size - map_size) * 0.5
	var transform_origin := size * 0.5 + map_offset + (map_position - size * 0.5) * zoom_level
	var transformed_size := map_size * zoom_level
	draw_texture_rect(map_texture, Rect2(transform_origin, transformed_size), false)

	draw_set_transform(transform_origin, 0.0, Vector2.ONE * zoom_level)
	if zoom_level >= 1.45:
		for city in city_points:
			var is_capital: bool = city["capital"]
			if not is_capital and int(city["population"]) < 5000000:
				continue
			var point := Vector2(
				(float(city["longitude"]) + 180.0) / 360.0 * map_size.x,
				(90.0 - float(city["latitude"])) / 180.0 * map_size.y
			)
			draw_circle(point, 2.0 if is_capital else 1.4, Color("#f5e7bd") if is_capital else Color("#d9e1d8"))
			if zoom_level >= 1.9:
				draw_string(ThemeDB.fallback_font, point + Vector2(4, -4), str(city["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#f5f0df"))
	if selected_country != "":
		var selected_shape = _get_country_shape(selected_country)
		if not selected_shape.is_empty():
			var selected_points: PackedVector2Array = PackedVector2Array()
			for p in selected_shape["points"]:
				selected_points.append(Vector2(
					(p.x + 180.0) / 360.0 * map_size.x,
					(90.0 - p.y) / 180.0 * map_size.y
				))
			selected_points.append(selected_points[0])
			draw_polyline(selected_points, Color("#fff1a8"), 2.0 / zoom_level, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _get_country_shape(country_name: String) -> Dictionary:
	for country in country_shapes:
		if country["name"] == country_name:
			return country
	return {}

func _get_map_size() -> Vector2:
	var map_width := minf(size.x, size.y * 2.0)
	return Vector2(map_width, map_width * 0.5)

func zoom_in() -> void:
	zoom_level = minf(zoom_level * 1.25, 5.0)
	queue_redraw()

func zoom_out() -> void:
	zoom_level = maxf(zoom_level / 1.25, 0.65)
	queue_redraw()

func _select_country_at(mouse_position: Vector2) -> void:
	var map_size := _get_map_size()
	var map_position := (size - map_size) * 0.5
	var transform_origin := size * 0.5 + map_offset + (map_position - size * 0.5) * zoom_level
	var local_point := (mouse_position - transform_origin) / zoom_level
	if local_point.x < 0.0 or local_point.y < 0.0 or local_point.x > map_size.x or local_point.y > map_size.y:
		return
	var geographic_point := Vector2(
		local_point.x / map_size.x * 360.0 - 180.0,
		90.0 - local_point.y / map_size.y * 180.0
	)
	for country in country_shapes:
		var polygon: PackedVector2Array = country["points"]
		if Geometry2D.is_point_in_polygon(geographic_point, polygon):
			selected_country = str(country["name"])
			country_selected.emit(selected_country)
			queue_redraw()
			return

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
		queue_redraw()
		accept_event()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		if is_node_ready():
			if map_viewport != null:
				map_viewport.queue_free()
				map_viewport = null
				map_texture = null
			call_deferred("_create_cached_map")
