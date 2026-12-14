#!/usr/bin/env python3
"""Static performance contracts for the map and campaign UI hot paths."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def source(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def block(text: str, start: str, end: str) -> str:
    left = text.index(start)
    right = text.index(end, left + len(start))
    return text[left:right]


game_state = source("Scripts/game_state.gd")
map_canvas = source("Scripts/map_canvas.gd")
map_renderer = source("Scripts/map_renderer.gd")
world_map_data = source("Scripts/world_map_data.gd")
province_shader = source("Shaders/province_map.gdshader")
ui_layer = source("Scripts/game_screen_ui_layer_4.gd")
base = source("Scripts/game_screen_base.gd")

assert "state_changed.connect(save_game)" not in game_state
assert "state_changed.connect(_schedule_autosave)" in game_state
assert "_autosave_timer.wait_time = 2.5" in game_state
assert "_autosave_thread.start" in game_state
save_body = block(game_state, "func save_game() -> bool:", "func load_game() -> bool:")
assert "duplicate(true)" not in save_body
assert "JSON.stringify(payload)" in save_body
assert "signal province_owner_changed" in game_state
assert "signal turn_ended" in game_state

metrics_body = block(map_canvas, "func _refresh_map_metrics() -> void:", "func set_map_mode(mode: String) -> void:")
assert "_refresh_historical_province_shapes" not in metrics_body
province_refresh = block(map_canvas, "func _refresh_historical_province_shapes(", "func _rebuild_campaign_province_index()")
assert "duplicate(" not in province_refresh
assert "update_province_overlays" in province_refresh
assert "old_state != next_state" in province_refresh
assert "dirty_ids.is_empty()" in province_refresh
local_regions = block(map_canvas, "func _emit_local_regions(country_name: String) -> void:", "func _select_country_at(")
assert "province_indices_by_country.get(country_name" in local_regions
assert "for province in WorldMapData.provinces" not in local_regions
assert "_cached_label_size" in map_canvas
assert "KEY_F3" in map_canvas
assert "func update_province_overlays" in map_renderer
assert "func _setup_id_shader" in map_renderer
assert "ImageTexture.create_from_image" in map_renderer
assert "func get_province_id_at_map_uv" in world_map_data
assert "get_province_id_at_map_uv(map_uv)" in map_canvas
assert "province_id_image.get_pixelv(pixel)" in world_map_data
assert "var has_2025_source := str(GameState.pending_scenario_id) == \"world_2025\" and _has_2025_map_files()" in world_map_data
assert "image_width < 4096 or image_height < 2048" in world_map_data
assert "duplicate(true)" not in block(map_canvas, "func _refresh_historical_province_shapes(", "func _rebuild_campaign_province_index()")
assert "texture(id_map" in province_shader
assert "selected_province_id" in province_shader and "hovered_province_id" in province_shader
assert "terrain_flags" in province_shader and "if (edge > 0.5 && national_edge < 0.5)" in province_shader
assert "read_id(UV - dx * 2.0)" in province_shader
assert "mix(fill, vec3(0.12, 0.17, 0.19), 0.84)" in province_shader
assert "province_id_map_loaded" in block(map_canvas, "func _select_country_at(", "func _update_hovered_province(")
assert "map_viewport.size = Vector2i(maxi(1, roundi(size.x)), maxi(1, roundi(size.y)))" in map_canvas
assert "draw_texture_rect(map_texture, Rect2(Vector2.ZERO, size), false)" in map_canvas
assert "renderer.scale = Vector2.ONE * map_scale" in map_canvas
assert "map_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE" in block(map_canvas, "func _update_map_renderer_transform()", "func zoom_in()")
click_body = block(map_canvas, "func _select_country_at(", "func _update_hovered_province(")
assert "get_province_at(geographic_point)" in click_body
assert "if province.is_empty() and not WorldMapData.province_id_map_loaded" in click_body
assert "if WorldMapData.province_id_map_loaded:" in click_body
shader_setup = block(map_renderer, "func _setup_id_shader() -> void:", "func _shader_map_mode() -> int:")
assert "for state_value in province_states.values()" in shader_setup
assert "for owner_value in owner_colors.keys()" not in shader_setup
owner_update = block(map_renderer, "func update_province_overlays(", "func _animate_owner_change(")
assert "if changed_ids.size() == 1:" in owner_update
assert "_animate_owner_change(numeric_id)" in owner_update
assert "_refresh_shader_uniforms()" in block(map_renderer, "func set_hovered_province_id(", "func _clear_province_overlays(")
assert "_request_map_render()" in block(map_renderer, "func _refresh_shader_uniforms() -> void:", "func set_zoom_level(")
assert "Tools/generate_province_id_map.py" in source(".github/workflows/godot-validation.yml")

page_refresh = block(ui_layer, "func _refresh_current_page() -> void:", "func _select_map_mode(mode: String) -> void:")
assert "_show_page(" not in page_refresh
assert "label.text" not in page_refresh or "_refresh_page_values" in page_refresh
assert "GameState.ui_dirty.connect(_refresh_current_page)" in base

print("Performance contracts: PASS")
