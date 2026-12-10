extends Control

const WORLD_MAP_SCENE := "res://WorldMap.tscn"

func _ready() -> void:
	_build_interface()

func _build_interface() -> void:
	var background := ColorRect.new()
	background.color = Color("#071321")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var decoration := ColorRect.new()
	decoration.color = Color("#102b3b")
	decoration.position = Vector2(0, 0)
	decoration.size = Vector2(12, 900)
	add_child(decoration)

	var content := VBoxContainer.new()
	content.set_anchors_preset(Control.PRESET_CENTER)
	content.offset_left = -260
	content.offset_top = -170
	content.offset_right = 260
	content.offset_bottom = 170
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 22)
	add_child(content)

	var eyebrow := Label.new()
	eyebrow.text = "ГЛОБАЛЬНАЯ СТРАТЕГИЯ"
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eyebrow.add_theme_font_size_override("font_size", 17)
	eyebrow.add_theme_color_override("font_color", Color("#69b9c9"))
	content.add_child(eyebrow)

	var title := Label.new()
	title.text = "WORLD\nDOMINION"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 54)
	title.add_theme_color_override("font_color", Color("#edf4f6"))
	content.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Создай свою историю на мировой арене"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 16)
	subtitle.add_theme_color_override("font_color", Color("#91a7b3"))
	content.add_child(subtitle)

	var start_button := Button.new()
	start_button.text = "ОТКРЫТЬ КАРТУ МИРА"
	start_button.custom_minimum_size = Vector2(280, 58)
	start_button.add_theme_font_size_override("font_size", 17)
	start_button.add_theme_color_override("font_color", Color("#071321"))
	start_button.add_theme_stylebox_override("normal", _button_style(Color("#75c7d2")))
	start_button.add_theme_stylebox_override("hover", _button_style(Color("#a0e0e5")))
	start_button.pressed.connect(_open_world_map)
	content.add_child(start_button)

	var version := Label.new()
	version.text = "РАННЯЯ РАЗРАБОТКА • BUILD 0.1"
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	version.add_theme_font_size_override("font_size", 11)
	version.add_theme_color_override("font_color", Color("#58717f"))
	content.add_child(version)

func _button_style(fill: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	style.content_margin_left = 18
	style.content_margin_right = 18
	return style

func _open_world_map() -> void:
	get_tree().change_scene_to_file(WORLD_MAP_SCENE)
