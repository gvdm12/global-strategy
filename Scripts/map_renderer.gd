extends Node2D

var map_size := Vector2.ZERO
var render_shapes: Array[Dictionary] = []
var province_shapes: Array[Dictionary] = []
var province_states: Dictionary = {}
var owner_colors: Dictionary = {}
var map_metrics: Dictionary = {}
var map_mode: String = "political"

func _metric_color(value: float) -> Color:
	var normalized := clampf(value, 0.0, 1.0)
	var low := Color("#8d514b")
	var middle := Color("#d1b76f")
	var high := Color("#4c927b")
	return low.lerp(middle, normalized * 2.0) if normalized < 0.5 else middle.lerp(high, (normalized - 0.5) * 2.0)

func _owner_color(owner_id: String, fallback: Color) -> Color:
	if owner_id.is_empty():
		return fallback
	if owner_colors.has(owner_id):
		return owner_colors[owner_id]
	if not province_states.is_empty() and owner_id == "":
		return fallback
	var hue := float(posmod(owner_id.hash(), 360)) / 360.0
	return Color.from_hsv(hue, 0.36, 0.82)

func _province_color(shape: Dictionary, state: Dictionary, max_population_log: float, max_income: float) -> Color:
	var owner := str(state.get("owner", shape.get("owner", "")))
	var base_color: Color = shape.get("color", Color("#aeb9c4"))
	if bool(state.get("owner_unknown", false)):
		base_color = Color("#7d8992")
	elif owner != str(shape.get("owner", "")):
		base_color = _owner_color(owner, base_color)
	match map_mode:
		"political", "ownership":
			return base_color
		"population":
			var population := maxf(0.0, float(shape.get("population", 0.0)))
			var normalized := log(population + 1.0) / maxf(0.001, max_population_log)
			return _metric_color(normalized)
		"income", "economy":
			return _metric_color(float(shape.get("income", 0.0)) / maxf(0.001, max_income))
		"development":
			return _metric_color(float(state.get("development", 45.0)) / 100.0)
		"diplomacy":
			var metrics: Dictionary = map_metrics.get(owner, map_metrics.get(str(shape.get("country_name", "")), {}))
			return _metric_color(float(metrics.get("diplomacy", 50.0)) / 100.0)
		"war":
			var occupied_by := str(state.get("occupied_by", ""))
			if not occupied_by.is_empty() and occupied_by != owner:
				return Color("#bd514d")
			if bool(state.get("under_siege", false)) or bool(state.get("at_war", false)):
				return Color("#d69a4d")
			return base_color.darkened(0.18)
	return base_color

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, map_size), Color("#263f55"))
	for latitude_band in range(0, 6):
		var band_y := float(latitude_band) * map_size.y / 6.0
		draw_line(Vector2(0, band_y), Vector2(map_size.x, band_y), Color("#d4d0b9", 0.045), 1.0)
	var grid_color := Color("#c6d0c8", 0.075)
	for longitude in range(-150, 181, 30):
		var x: float = (longitude + 180.0) / 360.0 * map_size.x
		draw_line(Vector2(x, 0), Vector2(x, map_size.y), grid_color, 1.0)
	for latitude in range(-60, 91, 30):
		var y: float = (90.0 - latitude) / 180.0 * map_size.y
		draw_line(Vector2(0, y), Vector2(map_size.x, y), grid_color, 1.0)

	for shape in render_shapes:
		for triangle in shape.get("triangles", []):
			draw_primitive(triangle, PackedColorArray([shape.get("color", Color("#aeb9c4")), shape.get("color", Color("#aeb9c4")), shape.get("color", Color("#aeb9c4"))]), PackedVector2Array(), null)

	var max_population_log := 1.0
	var max_income := 1.0
	for shape in province_shapes:
		max_population_log = maxf(max_population_log, log(maxf(0.0, float(shape.get("population", 0.0))) + 1.0))
		max_income = maxf(max_income, float(shape.get("income", 0.0)))
	for shape in province_shapes:
		var province_id := str(shape.get("id", ""))
		var state: Dictionary = province_states.get(province_id, {})
		var fill_color := _province_color(shape, state, max_population_log, max_income)
		for triangle in shape.get("triangles", []):
			draw_primitive(triangle, PackedColorArray([fill_color, fill_color, fill_color]), PackedVector2Array(), null)

	# Province borders stay subtle; country outlines are redrawn above them.
	for shape in province_shapes:
		var border: PackedVector2Array = shape.get("border", PackedVector2Array())
		if border.size() >= 4:
			draw_polyline(border, Color("#1c2a32", 0.58), 0.72, true)
	for shape in render_shapes:
		var border: PackedVector2Array = shape.get("border", PackedVector2Array())
		if border.size() >= 4:
			draw_polyline(border, Color("#17232e", 1.0), 3.0, true)
			draw_polyline(border, Color("#f4ead2", 0.96), 1.0, true)
