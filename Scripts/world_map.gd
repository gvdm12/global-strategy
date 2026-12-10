extends Control

const MAIN_MENU_SCENE := "res://MainMenu.tscn"
const PROFILES_PATH := "res://Data/world_country_profiles.json"

@onready var map_canvas: Node = $MapCanvas
@onready var zoom_in_button: Button = $Interface/ZoomInButton
@onready var zoom_out_button: Button = $Interface/ZoomOutButton
@onready var back_button: Button = $Interface/BackButton

var country_profiles: Array[Dictionary] = []
var country_info_label: Label

func _ready() -> void:
	zoom_in_button.pressed.connect(_zoom_in)
	zoom_out_button.pressed.connect(_zoom_out)
	back_button.pressed.connect(_return_to_menu)
	map_canvas.country_selected.connect(_on_country_selected)
	_load_country_profiles()
	_create_country_info_panel()

func _load_country_profiles() -> void:
	if not FileAccess.file_exists(PROFILES_PATH):
		push_warning("Не найден файл профилей стран.")
		return
	var file := FileAccess.open(PROFILES_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("profiles"):
		return
	for profile in parsed["profiles"]:
		country_profiles.append(profile)

func _create_country_info_panel() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(18, 98)
	panel.custom_minimum_size = Vector2(350, 250)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#172a2c", 0.94)
	style.border_color = Color("#81928a", 0.65)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", style)

	country_info_label = Label.new()
	country_info_label.text = "Выберите страну на карте"
	country_info_label.add_theme_color_override("font_color", Color("#f0e8d2"))
	country_info_label.add_theme_font_size_override("font_size", 13)
	country_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(country_info_label)
	add_child(panel)

func _on_country_selected(country_name: String) -> void:
	var profile: Dictionary = {}
	for item in country_profiles:
		if str(item.get("map_name", "")) == country_name:
			profile = item
			break

	if profile.is_empty():
		country_info_label.text = "%s\nПрофиль страны пока не добавлен." % country_name
		return

	var capital := str(profile.get("capital", "Не указана"))
	var population_value = profile.get("population", null)
	var area_value = profile.get("area_km2", null)
	var population_text := "нет данных"
	var area_text := "нет данных"
	if population_value != null:
		population_text = _format_integer(int(population_value)) + " чел. (оценка GeoNames)"
	if area_value != null:
		area_text = _format_integer(int(area_value)) + " км²"

	var currency: Dictionary = profile.get("currency", {})
	var currency_text := str(currency.get("name", "не указана"))
	if str(currency.get("code", "")) != "":
		currency_text += " (" + str(currency.get("code", "")) + ")"

	var neighbors: Array = profile.get("neighbors", [])
	var neighbor_text := str(neighbors.size()) + " сухопутных соседей"
	if neighbors.is_empty():
		neighbor_text = "нет данных"

	var other_centres: Array = profile.get("other_centres", [])
	var centres_text := ""
	for centre in other_centres:
		centres_text += "\n• %s — %s" % [str(centre.get("name", "")), _role_name(str(centre.get("role", "")))]

	var gameplay: Dictionary = profile.get("gameplay", {})
	var government_value = profile.get("government_system", null)
	var government := "данные уточняются" if government_value == null or str(government_value) == "" else str(government_value)
	var status := str(profile.get("status", ""))
	var result := "%s\nСтолица: %s\nНаселение: %s\nПлощадь: %s\nВалюта: %s\nСоседи: %s" % [
		country_name, capital, population_text, area_text, currency_text, neighbor_text
	]
	if centres_text != "":
		result += "\nДругие центры:" + centres_text
	if status != "":
		result += "\nСтатус: " + status
	result += "\n\nПолитическая система: " + government
	result += "\nЭкономические показатели: готовятся к подключению"
	result += "\n\nИгровые параметры (стартовые):"
	result += "\nСтабильность: %d  •  Развитие: %d" % [
		int(gameplay.get("stability", 50)), int(gameplay.get("development", 50))
	]
	result += "\nПромышленность: %d  •  Сельское хозяйство: %d" % [
		int(gameplay.get("industry", 50)), int(gameplay.get("agriculture", 50))
	]
	result += "\nИнфраструктура: %d" % int(gameplay.get("infrastructure", 50))
	country_info_label.text = result

func _role_name(role: String) -> String:
	match role:
		"seat_of_government":
			return "место пребывания правительства"
		"administrative":
			return "административный центр"
		"legislative":
			return "законодательная столица"
		"judicial":
			return "судебная столица"
		"constitutional":
			return "конституционная столица"
		"legislative_and_royal":
			return "законодательный и королевский центр"
		"executive_and_commercial":
			return "исполнительный и деловой центр"
		"administrative_seat":
			return "административный центр"
		"claimed":
			return "заявленная столица"
		"de_facto":
			return "фактический административный центр"
		_:
			return "дополнительный государственный центр"

func _format_integer(value: int) -> String:
	var raw := str(value)
	var result := ""
	for i in range(raw.length()):
		if i > 0 and (raw.length() - i) % 3 == 0:
			result += " "
		result += raw.substr(i, 1)
	return result

func _zoom_in() -> void:
	map_canvas.call("zoom_in")

func _zoom_out() -> void:
	map_canvas.call("zoom_out")

func _return_to_menu() -> void:
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
