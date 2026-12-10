extends Control

const DATA_PATH := "res://Data/world_countries.txt"

const LAND_PALETTE: Array[Color] = [
	Color("#c9bd98"),
	Color("#b9b28f"),
	Color("#d0c39e"),
	Color("#b7ad88"),
	Color("#c4b38f"),
	Color("#c1bb9c"),
	Color("#b8b69a"),
	Color("#cdbb9a")
]

var zoom_level: float = 1.0
var map_offset := Vector2.ZERO
var dragging := false
var last_mouse_position := Vector2.ZERO
var country_shapes: Array[Dictionary] = []
var map_loaded := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_load_country_data()
	queue_redraw()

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
		var country_name: String = str(feature.get("n", ""))
		var geometry_type: String = str(feature.get("t", ""))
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
			var outer_ring = polygon[0]
			if outer_ring.size() < 3:
				continue

			var points := PackedVector2Array()
			for coordinate in outer_ring:
				if coordinate.size() >= 2:
					points.append(Vector2(float(coordinate[0]), float(coordinate[1])))

			if points.size() > 3 and points[0].is_equal_approx(points[points.size() - 1]):
				points.remove_at(points.size() - 1)

			if points.size() >= 3:
				country_shapes.append({
					"name": country_name,
					"points": points,
					"color": country_color
				})

	map_loaded = not country_shapes.is_empty()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#667b7c"))

	var map_size := _get_map_size()
	var map_rect := Rect2((size - map_size) * 0.5, map_size)
	_draw_ocean_details(map_rect)

	if not map_loaded:
		draw_string(ThemeDB.fallback_font, Vector2(30, 60), "Загрузка карты стран...", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("#f0e8d2"))
		return

	var projected_shapes: Array[Dictionary] = []
	for country in country_shapes:
		var source_points: PackedVector2Array = country["points"]
		var screen_points := PackedVector2Array()
		for point in source_points:
			screen_points.append(_project_point(point, map_rect))
		var triangle_indices := Geometry2D.triangulate_polygon(screen_points)
		if triangle_indices.size() >= 3:
			for triangle_start in range(0, triangle_indices.size(), 3):
				var triangle := PackedVector2Array([
					screen_points[triangle_indices[triangle_start]],
					screen_points[triangle_indices[triangle_start + 1]],
					screen_points[triangle_indices[triangle_start + 2]]
				])
				draw_colored_polygon(triangle, country["color"])
		projected_shapes.append({"points": screen_points})

	_draw_map_grain(map_rect)

	for shape in projected_shapes:
		var border_points: PackedVector2Array = shape["points"]
		border_points.append(border_points[0])
		draw_polyline(border_points, Color("#655d4d"), maxf(0.65, 0.9 * zoom_level), true)

func _get_map_size() -> Vector2:
	var map_width := minf(size.x, size.y * 2.0)
	return Vector2(map_width, map_width * 0.5)

func _project_point(longitude_latitude: Vector2, map_rect: Rect2) -> Vector2:
	var longitude: float = longitude_latitude.x
	var latitude: float = longitude_latitude.y
	var x := (longitude + 180.0) / 360.0 * map_rect.size.x
	var y := (90.0 - latitude) / 180.0 * map_rect.size.y
	var point := map_rect.position + Vector2(x, y)
	var center := size * 0.5
	return center + map_offset + (point - center) * zoom_level

func _draw_ocean_details(map_rect: Rect2) -> void:
	var grid_color := Color("#d4d5c3")
	grid_color.a = 0.10

	for longitude in range(-150, 181, 30):
		var top := _project_point(Vector2(longitude, 90.0), map_rect)
		var bottom := _project_point(Vector2(longitude, -90.0), map_rect)
		draw_line(top, bottom, grid_color, 1.0)

	for latitude in range(-60, 91, 30):
		var left := _project_point(Vector2(-180.0, latitude), map_rect)
		var right := _project_point(Vector2(180.0, latitude), map_rect)
		draw_line(left, right, grid_color, 1.0)

func _draw_map_grain(map_rect: Rect2) -> void:
	var transformed_position := size * 0.5 + map_offset + (map_rect.position - size * 0.5) * zoom_level
	var transformed_size := map_rect.size * zoom_level
	var rng := RandomNumberGenerator.new()
	rng.seed = 481516
	for i in range(1500):
		var dot := transformed_position + Vector2(
			rng.randf() * transformed_size.x,
			rng.randf() * transformed_size.y
		)
		var grain := Color("#e0d9bd") if i % 2 == 0 else Color("#344b4c")
		grain.a = 0.045
		draw_circle(dot, 0.65, grain)

func zoom_in() -> void:
	zoom_level = minf(zoom_level * 1.25, 5.0)
	queue_redraw()

func zoom_out() -> void:
	zoom_level = maxf(zoom_level / 1.25, 0.65)
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
			last_mouse_position = event.position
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
		queue_redraw()
