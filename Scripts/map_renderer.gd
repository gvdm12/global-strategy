extends Node2D

var map_size := Vector2.ZERO
var render_shapes: Array[Dictionary] = []

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, map_size), Color("#667b7c"))

	var grid_color := Color("#d4d5c3", 0.10)
	for longitude in range(-150, 181, 30):
		var x: float = (float(longitude) + 180.0) / 360.0 * map_size.x
		draw_line(Vector2(x, 0), Vector2(x, map_size.y), grid_color, 1.0)
	for latitude in range(-60, 91, 30):
		var y: float = (90.0 - float(latitude)) / 180.0 * map_size.y
		draw_line(Vector2(0, y), Vector2(map_size.x, y), grid_color, 1.0)

	for shape in render_shapes:
		for triangle in shape["triangles"]:
			draw_colored_polygon(triangle, shape["color"])
	for shape in render_shapes:
		draw_polyline(shape["border"], Color("#655d4d"), 1.0, true)
