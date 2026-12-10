extends Node2D

var map_size := Vector2.ZERO
var render_shapes: Array[Dictionary] = []

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, map_size), Color("#183343"))

	var grid_color := Color("#b7c9c7", 0.13)
	for longitude in range(-150, 181, 30):
		var x: float = (longitude + 180.0) / 360.0 * map_size.x
		draw_line(Vector2(x, 0), Vector2(x, map_size.y), grid_color, 1.0)
	for latitude in range(-60, 91, 30):
		var y: float = (90.0 - latitude) / 180.0 * map_size.y
		draw_line(Vector2(0, y), Vector2(map_size.x, y), grid_color, 1.0)

	for shape in render_shapes:
		for triangle in shape["triangles"]:
			draw_colored_polygon(triangle, shape["color"])
	for shape in render_shapes:
		draw_polyline(shape["border"], Color("#273e45", 0.9), 1.45, true)
		draw_polyline(shape["border"], Color("#d7d1b8", 0.42), 0.55, true)
