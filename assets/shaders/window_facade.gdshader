shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D wall_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_rough : filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec4 wall_tint : source_color = vec4(0.76, 0.72, 0.68, 1.0);
uniform vec4 trim_color : source_color = vec4(0.58, 0.56, 0.53, 1.0);
uniform vec4 glass_day_color : source_color = vec4(0.05, 0.09, 0.13, 1.0);
uniform vec4 lit_warm_color : source_color = vec4(1.0, 0.74, 0.42, 1.0);
uniform vec4 lit_cool_color : source_color = vec4(0.76, 0.88, 1.0, 1.0);

uniform vec2 window_grid = vec2(0.32, 0.30);
uniform vec2 window_size = vec2(0.56, 0.62);
uniform float wall_uv_scale = 0.16;
uniform float lit_probability : hint_range(0.0, 1.0) = 0.34;
uniform float night_emission : hint_range(0.0, 3.0) = 0.0;
uniform float building_seed = 1.0;

varying vec3 v_world_pos;
varying vec3 v_local_pos;
varying vec3 v_local_norm;
varying vec4 v_color;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345) + building_seed * 0.17);
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_local_pos = VERTEX;
	v_local_norm = NORMAL;
	v_color = COLOR;
}

void fragment() {
	vec3 an = abs(v_local_norm);
	vec2 m_uv = (an.x > 0.6) ? vec2(v_local_pos.z, v_local_pos.y) : vec2(v_local_pos.x, v_local_pos.y);

	vec2 tex_uv = m_uv * wall_uv_scale;
	vec3 wall_col = texture(wall_albedo, tex_uv).rgb * wall_tint.rgb;
	vec3 wall_nrm = texture(wall_normal, tex_uv).rgb;
	float wall_r = texture(wall_rough, tex_uv).r;

	// Realistic urban weathering: vertical rain streaks & macro dirt variation
	float streak = vnoise(vec2(m_uv.x * 1.4, m_uv.y * 0.12));
	float grime = vnoise(m_uv * 0.22 + vec2(building_seed, 3.7));
	wall_col *= mix(0.76, 1.04, streak * 0.5 + grime * 0.5);

	// Architectural window grid
	vec2 cell_coord = m_uv * window_grid;
	vec2 cell_id = floor(cell_coord);
	vec2 cell_f = fract(cell_coord);
	vec2 half_w = window_size * 0.5;
	vec2 d = abs(cell_f - 0.5);

	float side_mask = step(an.y, 0.5);
	float is_frame = step(d.x, half_w.x + 0.055) * step(d.y, half_w.y + 0.055) * side_mask;
	float is_glass_raw = step(d.x, half_w.x) * step(d.y, half_w.y) * side_mask;
	float is_mullion = clamp(step(abs(cell_f.x - 0.5), 0.022) + step(abs(cell_f.y - 0.54), 0.020), 0.0, 1.0) * is_glass_raw;
	float is_glass = is_glass_raw * (1.0 - is_mullion);
	float is_sill = step(d.x, half_w.x + 0.075) * step(cell_f.y, 0.5 - half_w.y) * step(0.5 - half_w.y - 0.065, cell_f.y) * side_mask;
	// Subtle rain drip stain under every window sill
	float drip = step(d.x, half_w.x + 0.03) * smoothstep(0.5 - half_w.y - 0.22, 0.5 - half_w.y - 0.06, cell_f.y) * (1.0 - is_sill) * side_mask;
	wall_col *= mix(1.0, 0.78, drip * 0.65);

	// Per-window interior depth & curtain/blind variation (pseudo-parallax room feel!)
	float rnd = hash21(cell_id + vec2(an.x * 13.0, building_seed * 0.13));
	float rnd2 = hash21(cell_id * 1.9 + vec2(5.1, building_seed * 0.27));
	vec2 w_uv = (cell_f - (0.5 - half_w)) / max(window_size, vec2(0.01)); // 0..1 inside pane
	float room_ceil = smoothstep(0.88, 0.68, w_uv.y);
	float room_floor = smoothstep(0.0, 0.18, w_uv.y);
	float room_side = smoothstep(0.0, 0.16, min(w_uv.x, 1.0 - w_uv.x));
	float blind = step(w_uv.y, 1.0 - rnd2 * 0.42);
	float curtain = smoothstep(0.0, 0.22, min(w_uv.x, 1.0 - w_uv.x)) * 0.3 + 0.7;
	float room_depth = mix(0.28, 1.0, room_side * room_floor) * mix(0.62, 1.0, room_ceil);

	// Dark architectural reflective glass (SSR reflects real street & HDRI sky!)
	vec3 glass_col = glass_day_color.rgb * mix(0.65, 1.35, rnd2) * mix(0.45, 1.0, w_uv.y);

	// Warm / cool lit room emission at dusk & night
	float is_lit = step(1.0 - lit_probability, rnd);
	vec3 emit_tint = mix(lit_warm_color.rgb, lit_cool_color.rgb, step(0.80, rnd2));
	// Hint of ceiling fixture / back wall brightness
	float lamp_spot = smoothstep(0.75, 0.15, distance(w_uv, vec2(0.5, 0.65)));
	vec3 lit_col = emit_tint * room_depth * mix(0.55, 1.0, blind) * curtain * (0.45 + 0.72 * lamp_spot);

	// Compose layers
	vec3 col = wall_col;
	col = mix(col, trim_color.rgb * 0.42, is_frame);
	col = mix(col, trim_color.rgb * 0.85, is_sill);
	col = mix(col, glass_col, is_glass);

	// Crisp vertex-color + street-base ambient occlusion
	float ao = v_color.r;
	float base_ao = smoothstep(0.0, 6.0, v_local_pos.y);
	col *= mix(0.50, 1.0, min(ao, mix(0.64, 1.0, base_ao)));

	ALBEDO = col;
	ROUGHNESS = mix(clamp(wall_r * 0.94, 0.62, 0.98), 0.06, is_glass);
	METALLIC = mix(0.0, 0.72, is_glass);
	SPECULAR = mix(0.35, 0.95, is_glass);
	float flat_n = clamp(max(is_glass, is_frame), 0.0, 1.0);
	NORMAL_MAP = mix(wall_nrm, vec3(0.5, 0.5, 1.0), flat_n);
	NORMAL_MAP_DEPTH = 0.85 * (1.0 - flat_n);
	EMISSION = lit_col * is_lit * is_glass * night_emission;
}
