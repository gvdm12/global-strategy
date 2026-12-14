extends Control

const SCENARIOS := {
	"world_1936":"res://Data/4x/scenario_1936.json",
	"world_1914":"res://Data/4x/scenario_1914.json",
	"world_2025":"res://Data/4x/scenario_2025.json"
}
const PALETTE: Array[Color] = [
	Color("#9eaf8a"), Color("#c4a276"), Color("#8da8bd"), Color("#bd897b"),
	Color("#a995bb"), Color("#c7b979"), Color("#78a99d"), Color("#c18d9c"),
	Color("#9bb3cd"), Color("#b4a16e"), Color("#82a58b"), Color("#c29c72"),
	Color("#8da69e"), Color("#b9856c"), Color("#a5ad78"), Color("#b69ab0")
]

var scenario_id := "world_1936"
var owner_by_province: Dictionary = {}
var overlay_loaded := false
var proxy_map := false
var warning_text := ""
var shapes: Array[Dictionary] = []

func _ready() -> void:
	WorldMapData.ensure_loaded()
	_load_scenario(scenario_id)

func set_scenario(value: String) -> void:
	if scenario_id == value:
		return
	scenario_id = value
	_load_scenario(value)

func _load_scenario(value: String) -> void:
	scenario_id = value
	owner_by_province.clear()
	overlay_loaded = false
	proxy_map = false
	warning_text = ""
	shapes.clear()
	var path: String = SCENARIOS.get(value, SCENARIOS["world_1936"])
	if not FileAccess.file_exists(path):
		queue_redraw()
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		queue_redraw()
		return
	var scenario: Dictionary = parsed
	var ownership_path := str(scenario.get("province_owners", ""))
	if not ownership_path.is_empty() and not ownership_path.begins_with("unknown"):
		if not ownership_path.begins_with("res://"):
			ownership_path = "res://" + ownership_path
		if FileAccess.file_exists(ownership_path):
			var ownership = JSON.parse_string(FileAccess.get_file_as_string(ownership_path))
			if typeof(ownership) == TYPE_DICTIONARY:
				var owners_value = ownership.get("owners", {})
				if typeof(owners_value) == TYPE_DICTIONARY:
					owner_by_province = owners_value
					overlay_loaded = not owner_by_province.is_empty()
	proxy_map = scenario_id == "world_2025" and not overlay_loaded
	warning_text = _scenario_warning(scenario)
	for province_value in WorldMapData.provinces:
		if typeof(province_value) != TYPE_DICTIONARY:
			continue
		var province: Dictionary = province_value
		var province_id := str(province.get("id", ""))
		var owner := str(owner_by_province.get(province_id, "")) if overlay_loaded else str(province.get("owner", province.get("country", "")))
		var points: PackedVector2Array = province.get("points", PackedVector2Array())
		if points.size() < 3:
			continue
		var screen_points := PackedVector2Array()
		for point in points:
			screen_points.append(Vector2((point.x + 180.0) / 360.0, (90.0 - point.y) / 180.0))
		var indices := Geometry2D.triangulate_polygon(screen_points)
		var triangles: Array[PackedVector2Array] = []
		if indices.size() >= 3 and indices.size() % 3 == 0:
			for index in range(0, indices.size(), 3):
				var triangle := PackedVector2Array([
					screen_points[indices[index]],
					screen_points[indices[index + 1]],
					screen_points[indices[index + 2]]
				])
				triangles.append(triangle)
		else:
			for index in range(1, screen_points.size() - 1):
				triangles.append(PackedVector2Array([screen_points[0], screen_points[index], screen_points[index + 1]]))
		shapes.append({"points":screen_points,"triangles":triangles,"owner":owner})
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#15252c"))
	if shapes.is_empty() or size.x <= 0.0 or size.y <= 0.0:
		return
	for shape_value in shapes:
		var shape: Dictionary = shape_value
		var points: PackedVector2Array = shape["points"]
		var scaled := PackedVector2Array()
		for point in points:
			scaled.append(Vector2(point.x * size.x, point.y * size.y))
		var owner := str(shape.get("owner", ""))
		var fallback_color := PALETTE[absi(owner.hash()) % PALETTE.size()]
		var fill := Color("#52636a") if owner.is_empty() else ScenarioNames.country_color(owner, fallback_color, scenario_id)
		var triangles: Array = shape.get("triangles", [])
		for triangle_value in triangles:
			var triangle: PackedVector2Array = triangle_value
			var scaled_triangle := PackedVector2Array()
			for point in triangle:
				scaled_triangle.append(Vector2(point.x * size.x, point.y * size.y))
			if scaled_triangle.size() != 3:
				continue
			var twice_area := absf((scaled_triangle[1] - scaled_triangle[0]).cross(scaled_triangle[2] - scaled_triangle[0]))
			if twice_area < 0.05:
				continue
			draw_colored_polygon(scaled_triangle, fill)
		scaled.append(scaled[0])
		draw_polyline(scaled, Color("#17242a", 0.62), 0.55, true)
	if not warning_text.is_empty():
		var warning_width := minf(size.x - 16.0, 470.0)
		draw_rect(Rect2(Vector2(8.0, 8.0), Vector2(warning_width, 28.0)), Color("#392f20", 0.94))
		draw_string(ThemeDB.fallback_font, Vector2(16.0, 26.0), warning_text, HORIZONTAL_ALIGNMENT_LEFT, warning_width - 12.0, 10, Color("#f0d7a0"))

func _scenario_warning(scenario: Dictionary) -> String:
	var coverage_value = scenario.get("province_owner_coverage", {})
	var coverage: Dictionary = coverage_value if typeof(coverage_value) == TYPE_DICTIONARY else {}
	var unknown := int(coverage.get("unknown", 0))
	var accuracy := str(scenario.get("historical_accuracy", "")).to_lower()
	var status := str(scenario.get("data_status", "")).to_lower()
	if unknown > 0:
		return "%d • %d ПРОВИНЦИЙ БЕЗ ПРОВЕРЕННОГО ВЛАДЕЛЬЦА" % [int(scenario.get("start_year", 0)), unknown]
	if accuracy.contains("proxy") or accuracy.contains("not_yet_verified") or status.contains("partial"):
		if scenario_id == "world_1936":
			return "1936 • ИСТОРИЧЕСКИЕ ВЛАДЕЛЬЦЫ ЧАСТИЧНО ПРИБЛИЗИТЕЛЬНЫ"
		if scenario_id == "world_2025":
			return "2025 • ГРАНИЦЫ НЕ ПРОВЕРЕНЫ; КАРТА ПРИБЛИЗИТЕЛЬНАЯ"
		return "%d • ИСТОРИЧЕСКИЕ ДАННЫЕ ЧАСТИЧНО ПРОВЕРЕНЫ" % int(scenario.get("start_year", 0))
	return ""
