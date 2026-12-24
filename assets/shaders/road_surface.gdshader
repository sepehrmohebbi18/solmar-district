shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D road_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_rough : filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec4 tint_color : source_color = vec4(0.68, 0.69, 0.72, 1.0);
uniform float uv_scale = 0.24;
uniform float wear_strength : hint_range(0.0, 1.0) = 0.48;
uniform float dampness : hint_range(0.0, 1.0) = 0.42;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 19.19);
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

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p *= 2.07;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = v_world_pos.xz * uv_scale;
	vec3 alb = texture(road_albedo, uv).rgb * tint_color.rgb;
	vec3 nrm = texture(road_normal, uv).rgb;
	float rgh = texture(road_rough, uv).r;

	// Gritty macro weathering, aggregate breakup & subtle oil stains
	float macro = fbm(v_world_pos.xz * 0.055);
	float grime = fbm(v_world_pos.xz * 0.24 + vec2(7.3, 13.1));
	alb *= mix(1.0 - wear_strength * 0.42, 1.0 + wear_strength * 0.14, macro);
	alb *= mix(0.84, 1.08, grime);

	// Subtle glossy rain-damp puddle patches that catch Vulkan SSR skyscrapers, palm trees, sunset & sirens!
	float puddle_n = fbm(v_world_pos.xz * 0.085 + vec2(3.1, -5.4));
	float puddle = smoothstep(0.56, 0.72, puddle_n) * dampness;
	float damp_film = smoothstep(0.42, 0.62, macro) * dampness * 0.55;
	float wetness = clamp(puddle + damp_film * 0.5, 0.0, 1.0);

	alb *= mix(1.0, 0.52, puddle);
	alb *= mix(1.0, 0.80, damp_film);

	float dry_r = clamp(rgh * 0.92, 0.52, 0.96);
	float final_rough = mix(dry_r, 0.24, damp_film);
	final_rough = mix(final_rough, 0.04, puddle);

	ALBEDO = alb;
	ROUGHNESS = final_rough;
	METALLIC = mix(0.0, 0.06, puddle);
	SPECULAR = mix(0.45, 0.85, wetness);
	NORMAL_MAP = mix(nrm, vec3(0.5, 0.5, 1.0), puddle * 0.88);
	NORMAL_MAP_DEPTH = 1.05 * (1.0 - puddle * 0.85);
}
