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

func _setup_id_shader() -> void:
	if not WorldMapData.province_id_map_loaded or WorldMapData.province_id_image == null:
		return
	var source_image: Image = WorldMapData.province_id_image
	_id_map_texture = ImageTexture.create_from_image(source_image)
	var province_count := WorldMapData.province_id_by_numeric.size() - 1
	if province_count <= 0:
		return
	_owner_ids.clear()
	# Keep the palette limited to owners that actually appear on this map.
	# Country profile colours may contain many nations absent from a historical scenario.
	for shape in province_shapes:
		var province_id := str(shape.get("id", ""))
		var state: Dictionary = province_states.get(province_id, {})
		var owner_id := str(state.get("owner", shape.get("owner", "")))
		if not owner_id.is_empty() and not _owner_ids.has(owner_id):
			_owner_ids.append(owner_id)
	for state_value in province_states.values():
		if typeof(state_value) != TYPE_DICTIONARY:
			continue
		var owner_id := str(state_value.get("owner", ""))
		if not owner_id.is_empty() and not _owner_ids.has(owner_id):
			_owner_ids.append(owner_id)
	_owner_ids.sort()
	if _owner_ids.size() > 254:
		push_warning("Province shader palette supports up to 254 owners; using legacy renderer.")
		_id_map_texture = null
		return
	_owner_index_by_id.clear()
	for index in range(_owner_ids.size()):
		_owner_index_by_id[_owner_ids[index]] = index
	_palette_image = Image.create(maxi(1, _owner_ids.size()), 1, false, Image.FORMAT_RGBA8)
	for index in range(_owner_ids.size()):
		var owner_id := _owner_ids[index]
		var color := _get_owner_color(owner_id)
		_palette_image.set_pixel(index, 0, color)
	_palette_texture = ImageTexture.create_from_image(_palette_image)
	_owner_image = Image.create(province_count + 1, 1, false, Image.FORMAT_RGBA8)
	_metrics_image = Image.create(province_count + 1, 1, false, Image.FORMAT_RGBA8)
	_owner_image.fill(Color(1.0, 0.0, 0.0, 1.0))
	_metrics_image.fill(Color(0.0, 0.0, 0.0, 1.0))
	for numeric_id in range(1, province_count + 1):
		var province_id := WorldMapData.province_id_by_numeric[numeric_id]
		if province_id.is_empty():
			continue
		var shape: Dictionary = province_shape_by_id.get(province_id, WorldMapData.get_province_by_id(province_id))
		var state: Dictionary = province_states.get(province_id, {})
		_write_province_shader_data(numeric_id, shape, state)
	_owner_texture = ImageTexture.create_from_image(_owner_image)
	_metrics_texture = ImageTexture.create_from_image(_metrics_image)
	var shader := load("res://Shaders/province_map.gdshader") as Shader
	if shader == null:
		push_warning("Province ID shader could not be loaded; using legacy map renderer.")
		return
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("id_map", _id_map_texture)
	material.set_shader_parameter("province_owner_map", _owner_texture)
	material.set_shader_parameter("owner_palette", _palette_texture)
	material.set_shader_parameter("province_metrics", _metrics_texture)
	material.set_shader_parameter("province_count", province_count)
	material.set_shader_parameter("owner_count", maxi(1, _owner_ids.size()))
	material.set_shader_parameter("map_mode", _shader_map_mode())
	material.set_shader_parameter("zoom_level", 1.0)
	_id_sprite = Sprite2D.new()
	_id_sprite.name = "ProvinceIdMap"
	_id_sprite.centered = false
	_id_sprite.texture = _id_map_texture
	_id_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_id_sprite.material = material
	_id_sprite.position = Vector2.ZERO
	_id_sprite.scale = map_size / Vector2(source_image.get_width(), source_image.get_height())
	add_child(_id_sprite)

func _shader_map_mode() -> int:
	match map_mode:
		"population": return 1
		"income", "economy": return 2
		"diplomacy": return 3
		"war": return 4
		"development": return 5
	return 0

func _write_province_shader_data(numeric_id: int, shape: Dictionary, state: Dictionary) -> void:
	if _owner_image == null or numeric_id <= 0 or numeric_id >= _owner_image.get_width():
		return
	var owner_id := str(state.get("owner", shape.get("owner", "")))
	var owner_index := int(_owner_index_by_id.get(owner_id, 255))
	var flags := 0
	var terrain_flags := 0
	var terrain_text := str(shape.get("terrain", shape.get("biome", ""))).to_lower()
	if terrain_text.contains("desert") or terrain_text.contains("arid"):
		terrain_flags |= 1
	if owner_id.is_empty() and not bool(state.get("owner_unknown", false)):
		terrain_flags |= 2
	var occupied_by := str(state.get("occupied_by", ""))
	if not occupied_by.is_empty() and occupied_by != owner_id:
		flags |= 1
	if bool(state.get("under_siege", false)):
		flags |= 2
	if bool(state.get("at_war", false)):
		flags |= 4
	if bool(state.get("owner_unknown", false)):
		owner_index = 255
	_owner_image.set_pixel(numeric_id, 0, Color(float(owner_index) / 255.0, float(flags) / 255.0, float(terrain_flags) / 255.0, 1.0))
	_write_metric_data(numeric_id, shape, state)

func _write_metric_data(numeric_id: int, shape: Dictionary, state: Dictionary) -> void:
	var owner_id := str(state.get("owner", shape.get("owner", "")))
	var population := maxf(0.0, float(shape.get("population", 0.0)))
	var income := maxf(0.0, float(shape.get("income", 0.0)))
	var metrics: Dictionary = map_metrics.get(owner_id, map_metrics.get(str(shape.get("country_name", "")), {}))
	var diplomacy := clampf(float(metrics.get("diplomacy", 50.0)) / 100.0, 0.0, 1.0)
	var development := clampf(float(state.get("development", shape.get("development", 50.0))) / 100.0, 0.0, 1.0)
	var population_value := clampf(log(population + 1.0) / maxf(0.001, _max_population_log), 0.0, 1.0)
	var income_value := clampf(income / maxf(0.001, _max_income), 0.0, 1.0)
	_metrics_image.set_pixel(numeric_id, 0, Color(population_value, income_value, diplomacy, development))

func refresh_metric_texture() -> void:
	if _metrics_image == null or _metrics_texture == null:
		return
	for numeric_id in range(1, WorldMapData.province_id_by_numeric.size()):
		var province_id := WorldMapData.province_id_by_numeric[numeric_id]
		if province_id.is_empty():
			continue
		var shape: Dictionary = province_shape_by_id.get(province_id, WorldMapData.get_province_by_id(province_id))
		_write_metric_data(numeric_id, shape, province_states.get(province_id, {}))
	_metrics_texture.update(_metrics_image)

func set_map_mode(mode: String) -> void:
	map_mode = mode
	_refresh_shader_uniforms()
	_request_map_render()
	if _id_sprite == null:
		queue_redraw()

func refresh_map_metrics(metrics: Dictionary) -> void:
	map_metrics = metrics
	if _metrics_image != null:
		refresh_metric_texture()
	else:
		queue_redraw()
	_request_map_render()

func _request_map_render() -> void:
	var map_viewport := get_viewport() as SubViewport
	if map_viewport != null:
		map_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func _get_owner_color(owner_id: String) -> Color:
	if owner_colors.has(owner_id):
		return owner_colors[owner_id]
	var fallback := Color.from_hsv(float(posmod(owner_id.hash(), 360)) / 360.0, 0.38, 0.84)
	return ScenarioNames.country_color(owner_id, fallback) if not owner_id.is_empty() else Color("#7d8992")

func _refresh_shader_uniforms() -> void:
	if _id_sprite == null or not is_instance_valid(_id_sprite):
		return
	var material := _id_sprite.material as ShaderMaterial
	if material == null:
		return
	material.set_shader_parameter("map_mode", _shader_map_mode())
	material.set_shader_parameter("owner_count", maxi(1, _owner_ids.size()))
	material.set_shader_parameter("selected_province_id", float(_numeric_id_by_province.get(_selected_province_id, 0)))
	material.set_shader_parameter("hovered_province_id", float(_numeric_id_by_province.get(_hovered_province_id, 0)))
	_request_map_render()

func set_zoom_level(value: float) -> void:
	if _id_sprite == null:
		return
	var material := _id_sprite.material as ShaderMaterial
	if material != null:
		material.set_shader_parameter("zoom_level", maxf(1.0, value))

func set_selected_province_id(province_id: String) -> void:
	_selected_province_id = province_id
	_refresh_shader_uniforms()

func set_hovered_province_id(province_id: String) -> void:
	if _hovered_province_id == province_id:
		return
	_hovered_province_id = province_id
	_refresh_shader_uniforms()

func _clear_province_overlays() -> void:
	if province_overlay_root == null:
		return
	for child in province_overlay_root.get_children():
		child.queue_free()
	province_overlay_nodes.clear()

func update_province_overlays(states: Dictionary, changed_ids: Array) -> void:
	province_states = states
	if _id_sprite != null and _owner_image != null:
		for province_id_value in changed_ids:
			var province_id := str(province_id_value)
			var numeric_id := int(_numeric_id_by_province.get(province_id, 0))
			if numeric_id <= 0:
				continue
			var shape: Dictionary = province_shape_by_id.get(province_id, WorldMapData.get_province_by_id(province_id))
			var state: Dictionary = states.get(province_id, {})
			var owner_id := str(state.get("owner", shape.get("owner", "")))
			if not owner_id.is_empty() and not _owner_index_by_id.has(owner_id) and _owner_ids.size() < 254:
				var new_index := _owner_ids.size()
				_owner_ids.append(owner_id)
				_owner_index_by_id[owner_id] = new_index
				var color := _get_owner_color(owner_id)
				var expanded_palette := Image.create(_owner_ids.size(), 1, false, Image.FORMAT_RGBA8)
				for palette_index in range(_palette_image.get_width()):
					expanded_palette.set_pixel(palette_index, 0, _palette_image.get_pixel(palette_index, 0))
				expanded_palette.set_pixel(new_index, 0, color)
				_palette_image = expanded_palette
				_palette_texture = ImageTexture.create_from_image(_palette_image)
				(_id_sprite.material as ShaderMaterial).set_shader_parameter("owner_palette", _palette_texture)
			_write_province_shader_data(numeric_id, shape, state)
			if changed_ids.size() == 1:
				_animate_owner_change(numeric_id)
		_owner_texture.update(_owner_image)
		_metrics_texture.update(_metrics_image)
		_refresh_shader_uniforms()
		# Only the compact owner/metric lookup textures are uploaded; map geometry stays untouched.
		_request_map_render()
		return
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
		var outline := Line2D.new()
		outline.points = border
		outline.width = 0.62
		outline.default_color = Color("#f4f1df", 0.72)
		var overlay := Node2D.new()
		overlay.add_child(fill)
		overlay.add_child(outline)
		province_overlay_root.add_child(overlay)
		province_overlay_nodes[province_id] = overlay

func _animate_owner_change(numeric_id: int) -> void:
	if _id_sprite == null or numeric_id <= 0:
		return
	var material := _id_sprite.material as ShaderMaterial
	var map_viewport := get_viewport() as SubViewport
	if material == null or map_viewport == null:
		return
	material.set_shader_parameter("changed_province_id", float(numeric_id))
	material.set_shader_parameter("owner_change_flash", 1.0)
	map_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var tween := create_tween()
	tween.tween_method(func(value: float) -> void:
		material.set_shader_parameter("owner_change_flash", value)
	, 1.0, 0.0, 0.42)
	tween.tween_callback(func() -> void:
		material.set_shader_parameter("changed_province_id", 0.0)
		map_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	)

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
	if _id_sprite != null:
		return
	# Legacy polygon renderer is retained as a fallback until the ID-map asset is available.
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
