extends Node2D

var map_size := Vector2.ZERO
var render_shapes: Array[Dictionary] = []
var province_shapes: Array[Dictionary] = []
var province_states: Dictionary = {}
var owner_colors: Dictionary = {}
var map_metrics: Dictionary = {}
var map_mode: String = "political"
var province_overlay_root: Node2D
var province_shape_by_id: Dictionary = {}
var province_overlay_nodes: Dictionary = {}
var _max_population_log := 1.0
var _max_income := 1.0
var _id_sprite: Sprite2D
var _id_map_texture: ImageTexture
var _owner_image: Image
var _owner_texture: ImageTexture
var _palette_image: Image
var _palette_texture: ImageTexture
var _metrics_image: Image
var _metrics_texture: ImageTexture
var _owner_ids: Array[String] = []
var _owner_index_by_id: Dictionary = {}
var _numeric_id_by_province: Dictionary = {}
var _selected_province_id := ""
var _hovered_province_id := ""

func _ready() -> void:
	province_overlay_root = Node2D.new()
	province_overlay_root.name = "ChangedProvinceOverlays"
	add_child(province_overlay_root)
	province_shape_by_id.clear()
	_max_population_log = 1.0
	_max_income = 1.0
	for shape in province_shapes:
		var province_id := str(shape.get("id", ""))
		if not province_id.is_empty():
			province_shape_by_id[province_id] = shape
			_numeric_id_by_province[province_id] = int(shape.get("numeric_id", WorldMapData.province_numeric_by_id.get(province_id, 0)))
		_max_population_log = maxf(_max_population_log, log(maxf(0.0, float(shape.get("population", 0.0))) + 1.0))
		_max_income = maxf(_max_income, float(shape.get("income", 0.0)))
	_setup_id_shader()

func _clear_province_overlays() -> void:
	if province_overlay_root == null:
		return
	for child in province_overlay_root.get_children():
		child.queue_free()
	province_overlay_nodes.clear()

func update_province_overlays(states: Dictionary, changed_ids: Array) -> void:
	if province_overlay_root == null:
		return
	for province_id_value in changed_ids:
		var province_id := str(province_id_value)
		var shape_value = province_shape_by_id.get(province_id, null)
		if typeof(shape_value) != TYPE_DICTIONARY:
			continue
		var shape: Dictionary = shape_value
		var border: PackedVector2Array = shape.get("border", PackedVector2Array())
		if border.size() < 4:
			continue
		if province_overlay_nodes.has(province_id):
			var old_node: Node = province_overlay_nodes[province_id]
			if is_instance_valid(old_node):
				old_node.queue_free()
		var state: Dictionary = states.get(province_id, {})
		var fill := Polygon2D.new()
		var polygon := PackedVector2Array()
		for point_index in range(border.size() - 1):
			polygon.append(border[point_index])
		fill.polygon = polygon
		fill.color = _province_color(shape, state, _max_population_log, _max_income)
		if map_mode == "political" or map_mode == "ownership":
			var variation := float(posmod(province_id.hash(), 9) - 4) / 100.0
			fill.color = fill.color.lightened(variation) if variation >= 0.0 else fill.color.darkened(absf(variation))
		var outline := Line2D.new()
		outline.points = border
		outline.width = 0.62
		outline.default_color = Color("#f4f1df", 0.72)
		var overlay := Node2D.new()
		overlay.add_child(fill)
		overlay.add_child(outline)
		province_overlay_root.add_child(overlay)
		province_overlay_nodes[province_id] = overlay
	province_overlay_root.queue_redraw()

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
	# Full redraws are reserved for initial load and map-mode changes.
	_clear_province_overlays()
	# Flat, readable atlas: no paper texture or decorative graticule.
	draw_rect(Rect2(Vector2.ZERO, map_size), Color("#527f9a"))
	for shape in render_shapes:
		var country_color: Color = shape.get("color", Color("#aeb9c4"))
		for triangle in shape.get("triangles", []):
			draw_primitive(triangle, PackedColorArray([country_color, country_color, country_color]), PackedVector2Array(), null)

	var max_population_log := 1.0
	var max_income := 1.0
	for shape in province_shapes:
		max_population_log = maxf(max_population_log, log(maxf(0.0, float(shape.get("population", 0.0))) + 1.0))
		max_income = maxf(max_income, float(shape.get("income", 0.0)))
	for shape in province_shapes:
		var province_id := str(shape.get("id", ""))
		var state: Dictionary = province_states.get(province_id, {})
		var fill_color := _province_color(shape, state, max_population_log, max_income)
		if map_mode == "political" or map_mode == "ownership":
			# Tiny deterministic variation keeps provinces legible without breaking national colour identity.
			var variation := float(posmod(province_id.hash(), 9) - 4) / 100.0
			fill_color = fill_color.lightened(variation) if variation >= 0.0 else fill_color.darkened(absf(variation))
		for triangle in shape.get("triangles", []):
			draw_primitive(triangle, PackedColorArray([fill_color, fill_color, fill_color]), PackedVector2Array(), null)

	# Thin light internal borders, then strong dark national borders on top.
	for shape in province_shapes:
		var border: PackedVector2Array = shape.get("border", PackedVector2Array())
		if border.size() >= 4:
			draw_polyline(border, Color("#f4f1df", 0.72), 0.62, true)
	for shape in render_shapes:
		var border: PackedVector2Array = shape.get("border", PackedVector2Array())
		if border.size() >= 4:
			draw_polyline(border, Color("#26333a", 0.96), 2.25, true)
