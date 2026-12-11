extends Node2D

var map_size := Vector2.ZERO
var render_shapes: Array[Dictionary] = []
var map_metrics: Dictionary = {}
var map_mode: String = "political"
var region_borders: Array = []
var region_shapes: Array[Dictionary] = []

func _shape_color(shape: Dictionary) -> Color:
	if map_mode == "political" or map_mode == "ownership":
		return shape.get("color", Color("#b8c2ad"))
	var country_name := str(shape.get("name", ""))
	var metrics: Dictionary = map_metrics.get(country_name, {})
	var metric_key := "population"
	match map_mode:
		"economy":
			metric_key = "economy"
		"development":
			metric_key = "development"
		"diplomacy":
			metric_key = "diplomacy"
	var value := clampf(float(metrics.get(metric_key, 45.0)) / 100.0, 0.0, 1.0)
	var low := Color("#8d514b")
	var middle := Color("#d1b76f")
	var high := Color("#4c927b")
	if value < 0.5:
		return low.lerp(middle, value * 2.0)
	return middle.lerp(high, (value - 0.5) * 2.0)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, map_size), Color("#173447"))
	# Subtle sea shading keeps the map readable without competing with borders.
	for latitude_band in range(0, 6):
		var band_y := float(latitude_band) * map_size.y / 6.0
		draw_line(Vector2(0, band_y), Vector2(map_size.x, band_y), Color("#6f91a0", 0.045), 1.0)

	var grid_color := Color("#b7c9c7", 0.13)
	for longitude in range(-150, 181, 30):
		var x: float = (longitude + 180.0) / 360.0 * map_size.x
		draw_line(Vector2(x, 0), Vector2(x, map_size.y), grid_color, 1.0)
	for latitude in range(-60, 91, 30):
		var y: float = (90.0 - latitude) / 180.0 * map_size.y
		draw_line(Vector2(0, y), Vector2(map_size.x, y), grid_color, 1.0)

	for shape in render_shapes:
		for triangle in shape["triangles"]:
			draw_colored_polygon(triangle, _shape_color(shape))
	for region_shape in region_shapes:
		var fill_color: Color = region_shape.get("color", Color("#d0a6a6", 0.4))
		for triangle in region_shape.get("triangles", []):
			draw_colored_polygon(triangle, fill_color)
	# Two-pass borders keep neighboring countries visually separated at every zoom.
	for shape in render_shapes:
		draw_polyline(shape["border"], Color("#263a40", 0.98), 2.8, true)
		draw_polyline(shape["border"], Color("#f0e5ca", 0.88), 1.0, true)
	for region_border in region_borders:
		if region_border is PackedVector2Array and region_border.size() >= 3:
			draw_polyline(region_border, Color("#273c45", 0.98), 2.0, true)
			draw_polyline(region_border, Color("#f5d58b", 0.95), 1.05, true)
