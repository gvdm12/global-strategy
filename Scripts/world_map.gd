extends Control

const MAIN_MENU_SCENE := "res://MainMenu.tscn"
const CITIES_PATH := "res://Data/world_cities.json"

@onready var map_canvas: Node = $MapCanvas
@onready var zoom_in_button: Button = $Interface/ZoomInButton
@onready var zoom_out_button: Button = $Interface/ZoomOutButton
@onready var back_button: Button = $Interface/BackButton

var city_data: Array[Dictionary] = []
var country_info_label: Label

func _ready() -> void:
	zoom_in_button.pressed.connect(_zoom_in)
	zoom_out_button.pressed.connect(_zoom_out)
	back_button.pressed.connect(_return_to_menu)
	map_canvas.country_selected.connect(_on_country_selected)
	_load_city_data()
	_create_country_info_panel()

func _load_city_data() -> void:
	if not FileAccess.file_exists(CITIES_PATH):
		return
	var file := FileAccess.open(CITIES_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	for place in parsed.get("places", []):
		city_data.append(place)

func _create_country_info_panel() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(18, 98)
	panel.custom_minimum_size = Vector2(320, 100)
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
	country_info_label.add_theme_font_size_override("font_size", 14)
	country_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(country_info_label)
	add_child(panel)

func _on_country_selected(country_name: String) -> void:
	var aliases := {
		"United Republic of Tanzania": "Tanzania",
		"eSwatini": "Eswatini",
		"Republic of the Congo": "Congo",
		"Côte d'Ivoire": "Ivory Coast",
		"Czechia": "Czech Republic",
		"United States of America": "United States"
	}
	var lookup_name: String = str(aliases.get(country_name, country_name))
	var capital := "не указана"
	var cities: Array[String] = []
	for place in city_data:
		if str(place.get("c", "")) == lookup_name:
			var city_name := str(place.get("n", ""))
			if bool(place.get("k", false)):
				capital = city_name
			elif int(place.get("p", 0)) >= 1000000:
				cities.append(city_name)
	cities.sort()
	var city_line := ", ".join(cities.slice(0, 5))
	if city_line == "":
		city_line = "данные о крупных городах уточняются"
	country_info_label.text = "%s\nСтолица: %s\nКрупные города: %s" % [country_name, capital, city_line]

func _zoom_in() -> void:
	map_canvas.call("zoom_in")

func _zoom_out() -> void:
	map_canvas.call("zoom_out")

func _return_to_menu() -> void:
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
