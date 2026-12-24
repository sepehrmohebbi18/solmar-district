shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 leaf_color : source_color = vec4(0.20, 0.44, 0.19, 1.0);
uniform vec4 leaf_tip_color : source_color = vec4(0.36, 0.58, 0.22, 1.0);
uniform sampler2D leaf_mask : filter_linear_mipmap, repeat_disable;
uniform bool use_alpha_mask = false;
uniform float sway_amount = 0.08;
uniform float sway_speed = 1.6;

varying vec4 v_color;
varying vec2 v_uv;
varying vec3 v_world_pos;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	v_color = COLOR;
	v_uv = UV;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float phase = (MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.29);
	float mask = use_alpha_mask ? UV.y : clamp(VERTEX.y * 0.35, 0.0, 1.0);
	float wave = sin(TIME * sway_speed + phase + VERTEX.x * 0.9 + VERTEX.z * 0.7);
	VERTEX.x += wave * sway_amount * mask;
	VERTEX.z += cos(TIME * sway_speed * 0.77 + phase) * sway_amount * 0.6 * mask;
}

void fragment() {
	vec4 m = texture(leaf_mask, v_uv);
	if (use_alpha_mask && m.a < 0.42) {
		discard;
	}
	float tip = use_alpha_mask ? v_uv.y : clamp(v_color.g, 0.0, 1.0);
	vec3 col = mix(leaf_color.rgb, leaf_tip_color.rgb, tip * 0.72) * mix(0.65, 1.15, m.r);
	// Crisp inner canopy vertex AO
	col *= mix(0.42, 1.02, v_color.r);
	ALBEDO = col;
	ROUGHNESS = 0.64;
	METALLIC = 0.0;
	BACKLIGHT = leaf_tip_color.rgb * 0.28;
}
