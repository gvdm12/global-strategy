extends SceneTree

var failures: Array[String] = []
var checked_scripts := 0

func _initialize() -> void:
	call_deferred("_run_validation")

func _run_validation() -> void:
	_validate_directory("res://Scripts")
	_validate_directory("res://Tests")
	_validate_directory("res://Tools")

	var game_scene: PackedScene = load("res://GameScreen.tscn") as PackedScene
	if game_scene == null:
		failures_append("Не удалось загрузить res://GameScreen.tscn")
	else:
		print("VALIDATION: GameScreen.tscn resource loaded")

	var world_scene: PackedScene = load("res://WorldMap.tscn") as PackedScene
	if world_scene == null:
		failures_append("Не удалось загрузить res://WorldMap.tscn")
	else:
		print("VALIDATION: WorldMap.tscn resource loaded")

	print("VALIDATION: проверено GDScript-файлов: %d" % checked_scripts)
	if failures.is_empty():
		print("PROJECT SCRIPT VALIDATION: PASS")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		print("PROJECT SCRIPT VALIDATION: FAIL (%d)" % failures.size())
		quit(1)

func _validate_directory(directory_path: String) -> void:
	var directory := DirAccess.open(directory_path)
	if directory == null:
		failures_append("Не удалось открыть каталог: " + directory_path)
		return

	for file_name in directory.get_files():
		if not file_name.ends_with(".gd"):
			continue
		var script_path := directory_path.path_join(file_name)
		var resource := ResourceLoader.load(script_path, "GDScript", ResourceLoader.CACHE_MODE_REPLACE)
		checked_scripts += 1
		if resource == null:
			failures.append("Не удалось разобрать GDScript: " + script_path)
		elif not resource is GDScript:
			failures.append("Ресурс не является GDScript: " + script_path)
		elif not (resource as GDScript).can_instantiate():
			failures.append("GDScript не компилируется или не может быть создан: " + script_path)
		else:
			print("VALIDATION: OK " + script_path)

	for subdirectory in directory.get_directories():
		if subdirectory.begins_with("."):
			continue
		_validate_directory(directory_path.path_join(subdirectory))

func failures_append(message: String) -> void:
	failures.append(message)
