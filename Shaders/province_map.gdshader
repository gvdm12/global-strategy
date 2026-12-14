shader_type canvas_item;

uniform sampler2D id_map : filter_nearest, repeat_disable;
uniform sampler2D province_owner_map : filter_nearest, repeat_disable;
uniform sampler2D owner_palette : filter_nearest, repeat_disable;
uniform sampler2D province_metrics : filter_nearest, repeat_disable;
uniform int province_count = 3507;
uniform int owner_count = 1;
uniform int map_mode = 0;
uniform float zoom_level = 1.0;
uniform float border_alpha = 0.78;
uniform float selected_province_id = 0.0;
uniform float hovered_province_id = 0.0;
uniform float changed_province_id = 0.0;
uniform float owner_change_flash = 0.0;

float read_id(vec2 uv) {
	vec3 encoded = texture(id_map, clamp(uv, vec2(0.0), vec2(1.0))).rgb;
	return floor(encoded.r * 255.0 + 0.5) * 65536.0
		+ floor(encoded.g * 255.0 + 0.5) * 256.0
		+ floor(encoded.b * 255.0 + 0.5);
}

vec4 read_owner_data(float province_id) {
	if (province_id < 0.5 || province_id > float(province_count)) {
		return vec4(1.0, 0.0, 0.0, 1.0);
	}
	float x = (province_id + 0.5) / float(province_count + 1);
	return texture(province_owner_map, vec2(x, 0.5));
}

float read_owner(float province_id) {
	return floor(read_owner_data(province_id).r * 255.0 + 0.5);
}

vec3 palette_color(float owner_index) {
	if (owner_index >= 254.5) {
		return vec3(0.48, 0.53, 0.56);
	}
	float x = (owner_index + 0.5) / float(max(owner_count, 1));
	return texture(owner_palette, vec2(x, 0.5)).rgb;
}

vec3 metric_color(float value) {
	vec3 low = vec3(0.55, 0.31, 0.29);
	vec3 mid = vec3(0.82, 0.72, 0.44);
	vec3 high = vec3(0.29, 0.57, 0.47);
	value = clamp(value, 0.0, 1.0);
	return value < 0.5 ? mix(low, mid, value * 2.0) : mix(mid, high, (value - 0.5) * 2.0);
}

void fragment() {
	float province_id = read_id(UV);
	if (province_id < 0.5) {
		COLOR = vec4(0.32, 0.49, 0.59, 1.0);
	} else {
	float owner_index = read_owner(province_id);
	vec3 fill = palette_color(owner_index);
	vec4 metric = texture(province_metrics, vec2((province_id + 0.5) / float(province_count + 1), 0.5));

	float terrain_flags = floor(read_owner_data(province_id).b * 255.0 + 0.5);
	float desert = mod(terrain_flags, 2.0);
	float neutral = mod(floor(terrain_flags / 2.0), 2.0);
	if (map_mode == 0 && neutral > 0.5) {
		fill = vec3(0.48, 0.51, 0.49);
	} else if (map_mode == 0 && desert > 0.5) {
		fill = vec3(0.76, 0.67, 0.48);
	}

	if (map_mode == 1) {
		fill = metric_color(metric.r);
	} else if (map_mode == 2) {
		fill = metric_color(metric.g);
	} else if (map_mode == 3) {
		fill = metric_color(metric.b);
	} else if (map_mode == 5) {
		fill = metric_color(metric.a);
	} else if (map_mode == 4) {
		float flags = floor(read_owner_data(province_id).g * 255.0 + 0.5);
		float occupied = mod(flags, 2.0);
		float siege = mod(floor(flags / 2.0), 2.0);
		float at_war = mod(floor(flags / 4.0), 2.0);
		if (occupied > 0.5) {
			fill = vec3(0.74, 0.32, 0.29);
		} else if (siege > 0.5 || at_war > 0.5) {
			fill = vec3(0.83, 0.61, 0.31);
		} else {
			fill *= 0.82;
		}
	}

	vec2 texel = 1.0 / vec2(textureSize(id_map, 0));
	// Keep province lines hairline-thin at close zoom and readable at world zoom.
	float radius = clamp(2.0 / max(zoom_level, 1.0), 1.0, 2.0);
	vec2 dx = vec2(texel.x * radius, 0.0);
	vec2 dy = vec2(0.0, texel.y * radius);
	float id_l = read_id(UV - dx);
	float id_r = read_id(UV + dx);
	float id_u = read_id(UV - dy);
	float id_d = read_id(UV + dy);
	float edge = 0.0;
	float national_edge = 0.0;
	float current_owner = owner_index;
	if (abs(id_l - province_id) > 0.5) {
		edge = 1.0;
		if (abs(read_owner(id_l) - current_owner) > 0.5) { national_edge = 1.0; }
	}
	if (abs(id_r - province_id) > 0.5) {
		edge = 1.0;
		if (abs(read_owner(id_r) - current_owner) > 0.5) { national_edge = 1.0; }
	}
	if (abs(id_u - province_id) > 0.5) {
		edge = 1.0;
		if (abs(read_owner(id_u) - current_owner) > 0.5) { national_edge = 1.0; }
	}
	if (abs(id_d - province_id) > 0.5) {
		edge = 1.0;
		if (abs(read_owner(id_d) - current_owner) > 0.5) { national_edge = 1.0; }
	}

	// Only sample the wider neighborhood on an internal province edge.
	// This makes national borders thicker without extra texture fetches on land interiors.
	if (edge > 0.5 && national_edge < 0.5) {
		float far_l = read_id(UV - dx * 2.0);
		float far_r = read_id(UV + dx * 2.0);
		float far_u = read_id(UV - dy * 2.0);
		float far_d = read_id(UV + dy * 2.0);
		if ((abs(far_l - province_id) > 0.5 && abs(read_owner(far_l) - current_owner) > 0.5)
			|| (abs(far_r - province_id) > 0.5 && abs(read_owner(far_r) - current_owner) > 0.5)
			|| (abs(far_u - province_id) > 0.5 && abs(read_owner(far_u) - current_owner) > 0.5)
			|| (abs(far_d - province_id) > 0.5 && abs(read_owner(far_d) - current_owner) > 0.5)) {
			national_edge = 1.0;
		}
	}

	if (edge > 0.5) {
		fill = mix(fill, vec3(0.91, 0.90, 0.82), 0.54 * border_alpha);
	}
	if (national_edge > 0.5) {
		fill = mix(fill, vec3(0.12, 0.17, 0.19), 0.84);
	}
	if (province_id == selected_province_id) {
		fill = mix(fill, vec3(1.0, 0.84, 0.39), 0.58);
	}
	if (province_id == hovered_province_id) {
		fill = mix(fill, vec3(0.93, 0.96, 1.0), 0.30);
	}
	if (province_id == changed_province_id && owner_change_flash > 0.0) {
		fill = mix(fill, vec3(1.0, 0.82, 0.35), owner_change_flash * 0.58);
	}
	COLOR = vec4(fill, 1.0);
	}
}
