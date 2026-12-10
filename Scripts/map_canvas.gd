extends Control

const DATA_PATH := "res://Data/world_countries.txt"
const LAND_PALETTE: Array[Color] = [
	Color("#c9bd98"), Color("#b9b28f"), Color("#d0c39e"), Color("#b7ad88"),
	Color("#c4b38f"), Color("#c1bb9c"), Color("#b8b69a"), Color("#cdbb9a")
]

var zoom_level: float = 1.0
var map_offset := Vector2.ZERO
var dragging := false
var last_mouse_position := Vector2.ZERO
var country_shapes: Array[Dictionary] = []
var render_shapes: Array[Dictionary] = []
var map_loaded := false
var render_data_ready := false
var cached_map_size := Vector2.ZERO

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
				country_shapes.append({"points": points, "color": country_color})
	map_loaded = not country_shapes.is_empty()

func _prepare_render_data(map_size: Vector2) -> void:
	render_shapes.clear()
	for country in country_shapes:
		var screen_points := PackedVector2Array()
		for point in country["points"]:
			var x: float = (point.x + 180.0) / 360.0 * map_size.x
			var y: float = (90.0 - point.y) / 180.0 * map_size.y
			screen_points.append(Vector2(x, y))

		var indices := Geometry2D.triangulate_polygon(screen_points)
		var triangles: Array[PackedVector2Array] = []
		for i in range(0, indices.size(), 3):
			if i + 2 >= indices.size():
				break
			triangles.append(PackedVector2Array([
				screen_points[indices[i]],
				screen_points[indices[i + 1]],
				screen_points[indices[i + 2]]
			]))
		if not triangles.is_empty():
			var border := screen_points.duplicate()
			border.append(border[0])
			render_shapes.append({
				"triangles": triangles,
				"border": border,
				"color": country["color"]
			})
	cached_map_size = map_size
	render_data_ready = true

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#667b7c"))
	if not map_loaded:
		draw_string(ThemeDB.fallback_font, Vector2(30, 60), "Загрузка карты стран...", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("#f0e8d2"))
		return

	var map_size := _get_map_size()
	if not render_data_ready or cached_map_size != map_size:
		_prepare_render_data(map_size)

	var map_position := (size - map_size) * 0.5
	var transform_origin := size * 0.5 + map_offset + (map_position - size * 0.5) * zoom_level
	draw_set_transform(transform_origin, 0.0, Vector2.ONE * zoom_level)

	var grid_color := Color("#d4d5c3", 0.10)
	for longitude in range(-150, 181, 30):
		var x := (float(longitude) + 180.0) / 360.0 * map_size.x
		draw_line(Vector2(x, 0), Vector2(x, map_size.y), grid_color, 1.0)
	for latitude in range(-60, 91, 30):
		var y := (90.0 - float(latitude)) / 180.0 * map_size.y
		draw_line(Vector2(0, y), Vector2(map_size.x, y), grid_color, 1.0)

	for shape in render_shapes:
		for triangle in shape["triangles"]:
			draw_colored_polygon(triangle, shape["color"])
	for shape in render_shapes:
		draw_polyline(shape["border"], Color("#655d4d"), maxf(0.65, 0.9 / zoom_level), true)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _get_map_size() -> Vector2:
	var map_width := minf(size.x, size.y * 2.0)
	return Vector2(map_width, map_width * 0.5)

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
		render_data_ready = false
		queue_redraw()
