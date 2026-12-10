extends Control

const MAIN_MENU_SCENE := "res://MainMenu.tscn"

@onready var map_canvas: Node = $MapCanvas
@onready var zoom_in_button: Button = $Interface/ZoomInButton
@onready var zoom_out_button: Button = $Interface/ZoomOutButton
@onready var back_button: Button = $Interface/BackButton

func _ready() -> void:
	zoom_in_button.pressed.connect(_zoom_in)
	zoom_out_button.pressed.connect(_zoom_out)
	back_button.pressed.connect(_return_to_menu)

func _zoom_in() -> void:
	map_canvas.call("zoom_in")

func _zoom_out() -> void:
	map_canvas.call("zoom_out")

func _return_to_menu() -> void:
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
