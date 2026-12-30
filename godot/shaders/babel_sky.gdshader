shader_type sky;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	for (int i = 0; i < 5; i++) {
		v += a * noise2d(p);
		p = rot * p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	vec3 sun_dir = normalize(vec3(0.68, 0.34, -0.64));
	float elev = clamp(dir.y, -0.1, 1.0);

	float side_bias = smoothstep(-0.68, 0.72, dir.x * 0.90 - dir.z * 0.22);

	vec3 horizon_warm = vec3(0.90, 0.79, 0.60);
	vec3 horizon_cool = vec3(0.54, 0.53, 0.50);
	vec3 horizon_color = mix(horizon_cool, horizon_warm, side_bias);

	vec3 zenith_storm = vec3(0.18, 0.20, 0.23);
	vec3 zenith_bright = vec3(0.68, 0.66, 0.60);
	vec3 zenith_color = mix(zenith_storm, zenith_bright, side_bias * 0.88);

	vec3 col = mix(horizon_color, zenith_color, pow(clamp(elev, 0.0, 1.0), 0.48));

	if (dir.y > -0.02) {
		vec2 uv = dir.xz / (max(dir.y, 0.04) + 0.14);
		vec2 drift = vec2(TIME * 0.008, -TIME * 0.003);
		float c1 = fbm(uv * 0.95 + drift);
		float c2 = fbm(uv * 2.1 - drift * 0.6 + vec2(4.2, -1.9));
		float c3 = fbm(uv * 4.2 + drift * 0.35 + vec2(-2.1, 5.4));
		float raw = c1 * 0.58 + c2 * 0.28 + c3 * 0.14;
		float cloud_density = smoothstep(0.28, 0.72, raw);

		vec3 dark_cloud = vec3(0.19, 0.20, 0.22);
		vec3 mid_cloud = vec3(0.52, 0.51, 0.48);
		vec3 bright_cloud = vec3(0.97, 0.92, 0.82);

		float sun_align = clamp(dot(dir, sun_dir), 0.0, 1.0);
		float light_mix = clamp(c2 * 0.5 + side_bias * 0.75 + (1.0 - c1) * 0.25, 0.0, 1.0);
		vec3 cloud_col = mix(dark_cloud, mid_cloud, smoothstep(0.18, 0.78, light_mix));
		cloud_col = mix(
			cloud_col,
			bright_cloud,
			pow(sun_align, 1.4) * 0.7 + side_bias * smoothstep(0.45, 0.85, 1.0 - c1 * 0.55) * 0.55
		);

		float horizon_fade = smoothstep(-0.01, 0.09, dir.y);
		col = mix(col, cloud_col, cloud_density * horizon_fade * 0.92);
	}

	float sun_dot = max(dot(dir, sun_dir), 0.0);
	col += vec3(1.0, 0.84, 0.56) * pow(sun_dot, 10.0) * 0.42;
	col += vec3(1.0, 0.95, 0.84) * pow(sun_dot, 160.0) * 0.75;

	float haze = exp(-max(dir.y, 0.0) * 11.0);
	vec3 haze_col = mix(vec3(0.60, 0.55, 0.48), vec3(0.90, 0.79, 0.62), side_bias);
	col = mix(col, haze_col, haze * 0.52);

	COLOR = col;
}
