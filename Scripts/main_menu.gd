extends Control

const WORLD_MAP_SCENE := "res://WorldMap.tscn"

@onready var start_button: Button = $Content/StartButton

func _ready() -> void:
	start_button.pressed.connect(_open_world_map)
	start_button.custom_minimum_size = Vector2(300, 58)
	if GameState.has_save():
		var resume_button := Button.new()
		resume_button.text = "ПРОДОЛЖИТЬ КАМПАНИЮ"
		resume_button.custom_minimum_size = Vector2(280, 50)
		resume_button.pressed.connect(_resume_game)
		$Content.add_child(resume_button)
		$Content.move_child(resume_button, start_button.get_index() + 1)
		_style_menu_button(resume_button)
	_style_menu_button(start_button)

func _open_world_map() -> void:
	get_tree().change_scene_to_file(WORLD_MAP_SCENE)

func _resume_game() -> void:
	if GameState.load_game():
		get_tree().change_scene_to_file("res://GameScreen.tscn")

func _style_menu_button(button: Button) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 15)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#263b48")
	normal.border_color = Color("#a18e5c")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(4)
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	normal.content_margin_top = 9
	normal.content_margin_bottom = 9
	var hover := normal.duplicate()
	hover.bg_color = Color("#3a5360")
	hover.border_color = Color("#d6c48c")
	var pressed := normal.duplicate()
	pressed.bg_color = Color("#526b60")
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_color_override("font_color", Color("#f0eee3"))
	button.add_theme_color_override("font_hover_color", Color("#ffffff"))
