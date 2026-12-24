shader_type sky;

uniform sampler2D hdri_day : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform sampler2D hdri_sunset : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform bool use_hdri = false;

uniform vec3 sun_dir = vec3(0.4, 0.25, -0.88);
uniform vec3 sky_top_day : source_color = vec3(0.14, 0.36, 0.72);
uniform vec3 sky_horizon_day : source_color = vec3(0.58, 0.70, 0.84);
uniform vec3 sky_top_sunset : source_color = vec3(0.12, 0.16, 0.38);
uniform vec3 sky_horizon_sunset : source_color = vec3(0.86, 0.42, 0.24);
uniform vec3 sky_top_night : source_color = vec3(0.015, 0.024, 0.06);
uniform vec3 sky_horizon_night : source_color = vec3(0.05, 0.07, 0.14);
uniform float day_factor : hint_range(0.0, 1.0) = 0.2;
uniform float sunset_factor : hint_range(0.0, 1.0) = 0.8;
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;
uniform float cloud_speed = 0.006;
uniform float cloud_coverage : hint_range(0.0, 1.0) = 0.48;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec2 dir_to_equirect(vec3 d) {
	float u = atan(d.x, -d.z) / TAU + 0.5;
	float v = asin(clamp(d.y, -1.0, 1.0)) / PI + 0.5;
	return vec2(u, 1.0 - v);
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	vec3 sd = normalize(sun_dir);
	vec3 col;

	if (use_hdri) {
		vec2 suv = dir_to_equirect(dir);
		vec3 c_day = texture(hdri_day, suv).rgb;
		vec3 c_sun = texture(hdri_sunset, suv).rgb;
		float wsum = max(day_factor + sunset_factor, 0.001);
		vec3 lit_sky = (c_day * day_factor + c_sun * sunset_factor) / wsum;
		vec3 night_sky = mix(sky_top_night, sky_horizon_night, pow(1.0 - clamp(dir.y, 0.0, 1.0), 3.0));
		col = mix(lit_sky, night_sky, night_factor);
	} else {
		float up = clamp(dir.y, 0.0, 1.0);
		float horizon_mix = pow(1.0 - up, 3.0);
		vec3 top_col = sky_top_day * day_factor + sky_top_sunset * sunset_factor + sky_top_night * night_factor;
		vec3 hor_col = sky_horizon_day * day_factor + sky_horizon_sunset * sunset_factor + sky_horizon_night * night_factor;
		float wsum = max(day_factor + sunset_factor + night_factor, 0.001);
		col = mix(top_col / wsum, hor_col / wsum, horizon_mix);
	}

	// Crisp sun disc & subtle atmospheric corona
	float sun_dot = max(dot(dir, sd), 0.0);
	float sun_vis = clamp(1.0 - night_factor * 1.2, 0.0, 1.0) * smoothstep(-0.06, 0.05, sd.y);
	float sun_disc = smoothstep(0.9988, 0.9994, dot(dir, sd));
	float sun_halo = pow(sun_dot, 64.0) * 0.9;
	col += mix(vec3(1.0, 0.96, 0.88), vec3(1.0, 0.65, 0.34), sunset_factor) * (sun_halo + sun_disc * 3.8) * sun_vis;

	// Twinkling stars at night
	if (night_factor > 0.05 && dir.y > 0.02) {
		vec2 suv = dir.xz / (dir.y + 0.35) * 140.0;
		vec2 cell = floor(suv);
		float s = hash21(cell);
		if (s > 0.991) {
			vec2 fp = fract(suv) - 0.5;
			float twinkle = 0.72 + 0.28 * sin(TIME * 2.2 + s * 91.0);
			float star = smoothstep(0.16, 0.02, length(fp)) * twinkle * night_factor * smoothstep(0.02, 0.25, dir.y);
			col += vec3(0.88, 0.92, 1.0) * star * 1.8;
		}
	}

	COLOR = col;
}
