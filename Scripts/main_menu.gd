extends Control

const WORLD_MAP_SCENE := "res://WorldMap.tscn"

@onready var start_button: Button = $Content/StartButton

func _ready() -> void:
	start_button.pressed.connect(_open_world_map)

func _open_world_map() -> void:
	get_tree().change_scene_to_file(WORLD_MAP_SCENE)
