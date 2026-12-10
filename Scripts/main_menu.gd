extends Control

const WORLD_MAP_SCENE := "res://WorldMap.tscn"

@onready var start_button: Button = $Content/StartButton

func _ready() -> void:
	start_button.pressed.connect(_open_world_map)
	if GameState.has_save():
		var resume_button := Button.new()
		resume_button.text = "ПРОДОЛЖИТЬ КАМПАНИЮ"
		resume_button.custom_minimum_size = Vector2(280, 50)
		resume_button.pressed.connect(_resume_game)
		$Content.add_child(resume_button)
		$Content.move_child(resume_button, start_button.get_index() + 1)

func _open_world_map() -> void:
	get_tree().change_scene_to_file(WORLD_MAP_SCENE)

func _resume_game() -> void:
	if GameState.load_game():
		get_tree().change_scene_to_file("res://GameScreen.tscn")
