extends Control

const MAIN_MENU_SCENE := "res://MainMenu.tscn"

var zoom_level: float = 1.0
var map_offset := Vector2.ZERO
var dragging := false
var last_mouse_position := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_interface()
	queue_redraw()

func _draw() -> void:
	var rect := get_rect()
	draw_rect(rect, Color("#092333"))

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

	# Small island groups add visual scale without pretending this is a detailed geographic dataset.
	for island in [Vector2(890, 215), Vector2(905, 225), Vector2(920, 235), Vector2(690, 250), Vector2(700, 260), Vector2(370, 220)]:
		var p := _map_point(island)
		draw_circle(p, maxf(2.0, 3.0 * zoom_level), Color("#719889"))

func _map_point(point: Vector2) -> Vector2:
	var base_scale := minf(size.x / 1000.0, size.y / 500.0)
	var scale := base_scale * zoom_level
	return size * 0.5 + map_offset + (point - Vector2(500, 250)) * scale

func _build_interface() -> void:
	var header := PanelContainer.new()
	header.position = Vector2(18, 18)
	header.custom_minimum_size = Vector2(360, 66)
	header.add_theme_stylebox_override("panel", _panel_style(Color("#102b3b"), 0.92))
	add_child(header)

	var header_text := VBoxContainer.new()
	header.add_child(header_text)
	var title := Label.new()
	title.text = "GLOBAL STRATEGY"
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color("#eaf3f4"))
	header_text.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "МИРОВАЯ КАРТА • ПРОТОТИП"
	subtitle.add_theme_font_size_override("font_size", 10)
	subtitle.add_theme_color_override("font_color", Color("#79b9c5"))
	header_text.add_child(subtitle)

	var zoom_in := Button.new()
	zoom_in.text = "+"
	zoom_in.position = Vector2(-74, 20)
	zoom_in.size = Vector2(48, 44)
	zoom_in.anchor_left = 1.0
	zoom_in.anchor_right = 1.0
	zoom_in.offset_left = -130
	zoom_in.offset_right = -82
	zoom_in.pressed.connect(_zoom_in)
	add_child(zoom_in)

	var zoom_out := Button.new()
	zoom_out.text = "−"
	zoom_out.position = Vector2(-74, 20)
	zoom_out.size = Vector2(48, 44)
	zoom_out.anchor_left = 1.0
	zoom_out.anchor_right = 1.0
	zoom_out.offset_left = -74
	zoom_out.offset_right = -26
	zoom_out.pressed.connect(_zoom_out)
	add_child(zoom_out)

	var hint := Label.new()
	hint.text = "Перетаскивай карту мышью  •  Колесо мыши — масштаб"
	hint.position = Vector2(20, -42)
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color("#c1d3d8"))
	add_child(hint)

	var back := Button.new()
	back.text = "←  ГЛАВНОЕ МЕНЮ"
	back.position = Vector2(0, -48)
	back.anchor_left = 1.0
	back.anchor_top = 1.0
	back.anchor_right = 1.0
	back.anchor_bottom = 1.0
	back.offset_left = -190
	back.offset_top = -68
	back.offset_right = -20
	back.offset_bottom = -20
	back.pressed.connect(_return_to_menu)
	add_child(back)

func _panel_style(fill: Color, alpha: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(fill.r, fill.g, fill.b, alpha)
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_left = 10
	style.corner_radius_bottom_right = 10
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style

func _zoom_in() -> void:
	zoom_level = minf(zoom_level * 1.25, 4.0)
	queue_redraw()

func _zoom_out() -> void:
	zoom_level = maxf(zoom_level / 1.25, 0.65)
	queue_redraw()

func _return_to_menu() -> void:
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
			last_mouse_position = event.position
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_in()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_out()
	elif event is InputEventMouseMotion and dragging:
		map_offset += event.position - last_mouse_position
		last_mouse_position = event.position
		queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()
