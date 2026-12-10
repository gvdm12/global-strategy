extends Control

var zoom_level: float = 1.0
var map_offset := Vector2.ZERO
var dragging := false
var last_mouse_position := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#092333"))

	var grid_color := Color(0.28, 0.53, 0.61, 0.22)
	for longitude in range(-150, 181, 30):
		var top := _map_point(Vector2(500.0 + longitude * 2.5, 0))
		var bottom := _map_point(Vector2(500.0 + longitude * 2.5, 500))
		draw_line(top, bottom, grid_color, 1.0)
	for latitude in range(60, 451, 60):
		var left := _map_point(Vector2(0, latitude))
		var right := _map_point(Vector2(1000, latitude))
		draw_line(left, right, grid_color, 1.0)

	var land_shapes: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2(75, 95), Vector2(120, 55), Vector2(205, 48), Vector2(255, 78), Vector2(285, 125), Vector2(255, 160), Vector2(220, 178), Vector2(205, 225), Vector2(165, 245), Vector2(135, 205), Vector2(105, 190), Vector2(85, 145)]),
		PackedVector2Array([Vector2(235, 250), Vector2(285, 265), Vector2(315, 315), Vector2(300, 370), Vector2(275, 430), Vector2(245, 390), Vector2(225, 325)]),
		PackedVector2Array([Vector2(420, 85), Vector2(465, 55), Vector2(520, 65), Vector2(555, 95), Vector2(605, 78), Vector2(665, 88), Vector2(715, 65), Vector2(805, 85), Vector2(875, 125), Vector2(900, 165), Vector2(850, 190), Vector2(800, 175), Vector2(770, 210), Vector2(715, 190), Vector2(675, 225), Vector2(630, 205), Vector2(600, 245), Vector2(555, 220), Vector2(520, 180), Vector2(480, 190), Vector2(450, 155)]),
		PackedVector2Array([Vector2(470, 225), Vector2(525, 220), Vector2(565, 255), Vector2(550, 320), Vector2(520, 385), Vector2(490, 365), Vector2(465, 300), Vector2(445, 255)]),
		PackedVector2Array([Vector2(590, 205), Vector2(630, 220), Vector2(650, 255), Vector2(630, 285), Vector2(605, 260)]),
		PackedVector2Array([Vector2(755, 300), Vector2(805, 285), Vector2(850, 305), Vector2(865, 345), Vector2(825, 370), Vector2(780, 355), Vector2(750, 330)]),
		PackedVector2Array([Vector2(350, 45), Vector2(390, 25), Vector2(415, 55), Vector2(390, 90), Vector2(355, 80)])
	]

	for shape in land_shapes:
		var transformed := PackedVector2Array()
		for point in shape:
			transformed.append(_map_point(point))
		draw_colored_polygon(transformed, Color("#527b70"))
		var outline := transformed.duplicate()
		outline.append(transformed[0])
		draw_polyline(outline, Color("#8eb2a0"), 1.5, true)

	for island in [Vector2(890, 215), Vector2(905, 225), Vector2(920, 235), Vector2(690, 250), Vector2(700, 260), Vector2(370, 220)]:
		draw_circle(_map_point(island), maxf(2.0, 3.0 * zoom_level), Color("#719889"))

func _map_point(point: Vector2) -> Vector2:
	var base_scale := minf(size.x / 1000.0, size.y / 500.0)
	return size * 0.5 + map_offset + (point - Vector2(500, 250)) * base_scale * zoom_level

func zoom_in() -> void:
	zoom_level = minf(zoom_level * 1.25, 4.0)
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
