shader_type sky;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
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
		p = rot * p * 2.04 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

float fbm_low(vec2 p) {
	float v = 0.0;
	float a = 0.52;
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	for (int i = 0; i < 3; i++) {
		v += a * noise2d(p);
		p = rot * p * 2.08 + vec2(3.1, 5.7);
		a *= 0.48;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	vec3 sun_dir = normalize(vec3(0.68, 0.31, -0.66));
	float elev = clamp(dir.y, -0.15, 1.0);
	float up = clamp(dir.y, 0.0, 1.0);

	// Broad atmospheric bias from cool cobalt storm side to warm golden-hour break
	float side_bias = smoothstep(-0.72, 0.78, dot(dir.xz, normalize(sun_dir.xz)));
	float sun_dot = max(dot(dir, sun_dir), 0.0);

	// Deep dusty cobalt-to-amber golden-hour storm-break gradient
	vec3 horizon_cool = vec3(0.32, 0.36, 0.44);
	vec3 horizon_mid  = vec3(0.66, 0.49, 0.36);
	vec3 horizon_warm = vec3(0.92, 0.62, 0.34);
	vec3 horizon_col = mix(horizon_cool, horizon_mid, smoothstep(0.0, 0.55, side_bias));
	horizon_col = mix(horizon_col, horizon_warm, smoothstep(0.42, 1.0, side_bias));

	vec3 mid_cool = vec3(0.18, 0.24, 0.35);
	vec3 mid_warm = vec3(0.42, 0.46, 0.53);
	vec3 mid_col = mix(mid_cool, mid_warm, side_bias * 0.82);

	vec3 zenith_storm = vec3(0.09, 0.13, 0.22);
	vec3 zenith_break = vec3(0.24, 0.31, 0.44);
	vec3 zenith_col = mix(zenith_storm, zenith_break, side_bias * 0.75);

	float h_to_m = smoothstep(0.0, 0.28, up);
	float m_to_z = smoothstep(0.18, 0.88, up);
	vec3 col = mix(horizon_col, mid_col, pow(max(h_to_m, 0.0001), 0.75));
	col = mix(col, zenith_col, pow(max(m_to_z, 0.0001), 0.90));

	// Below-horizon warm desert-bounce gradient so high-altitude views blend smoothly
	if (dir.y < 0.0) {
		float down = clamp(-dir.y * 5.0, 0.0, 1.0);
		vec3 ground_bounce = mix(vec3(0.54, 0.45, 0.36), vec3(0.76, 0.59, 0.41), side_bias);
		col = mix(horizon_col * 0.94, ground_bounce, smoothstep(0.0, 1.0, down));
	}

	// Warm Mie-style forward scattering behind clouds
	float g = 0.76;
	float g2 = g * g;
	float mie = (1.0 - g2) / pow(max(1.0 + g2 - 2.0 * g * sun_dot, 0.08), 1.5);
	mie = clamp(mie * 0.095, 0.0, 0.52);
	col += vec3(1.0, 0.72, 0.38) * mie * smoothstep(-0.08, 0.06, dir.y);

	if (dir.y > -0.02) {
		float horizon_fade = smoothstep(-0.01, 0.11, dir.y);
		vec2 sun_xz = normalize(sun_dir.xz);

		// --- Layer 1: High windswept golden cirrus wisps ---
		vec2 cirrus_uv = dir.xz / (max(dir.y, 0.06) + 0.22);
		vec2 c_drift = vec2(TIME * 0.0045, -TIME * 0.0018);
		float c_warp = fbm_low(cirrus_uv * 0.9 + c_drift);
		float cirrus_n = fbm_low(vec2(cirrus_uv.x * 1.4, cirrus_uv.y * 3.1) + c_warp * 0.65 + c_drift * 1.4);
		float cirrus_mask = smoothstep(0.48, 0.82, cirrus_n) * horizon_fade * smoothstep(0.02, 0.18, dir.y);
		vec3 cirrus_col = mix(vec3(0.68, 0.64, 0.68), vec3(1.0, 0.82, 0.56), pow(max(side_bias, 0.0001), 0.7) * 0.85 + pow(max(sun_dot, 0.0001), 2.0) * 0.35);
		col = mix(col, cirrus_col, cirrus_mask * 0.36);

		// --- Layer 2: Volumetric-looking storm-break cumulus & stratocumulus ---
		vec2 uv = dir.xz / (max(dir.y, 0.045) + 0.15);
		vec2 drift = vec2(TIME * 0.0075, -TIME * 0.0028);

		float base = fbm(uv * 0.82 + drift);
		float detail = fbm(uv * 1.95 - drift * 0.55 + vec2(4.2, -1.9));
		float wisp = fbm_low(uv * 3.8 + drift * 0.32 + vec2(-2.1, 5.4));
		float raw = base * 0.56 + detail * 0.30 + wisp * 0.14;
		float cloud_density = smoothstep(0.34, 0.76, raw);

		// Sample optical thickness slightly toward the sun for lit edges & self-shadowing
		vec2 shadow_uv = uv + sun_xz * 0.18;
		float raw_sun = fbm(shadow_uv * 0.82 + drift) * 0.62 + fbm(shadow_uv * 1.95 - drift * 0.55 + vec2(4.2, -1.9)) * 0.38;
		float light_trans = clamp(1.0 - smoothstep(0.32, 0.78, raw_sun), 0.0, 1.0);

		// Cool blue-slate storm bellies vs warm amber-gold sunlit rims
		vec3 dark_belly = vec3(0.13, 0.16, 0.23);
		vec3 mid_cloud  = vec3(0.38, 0.39, 0.44);
		vec3 warm_rim   = vec3(0.96, 0.74, 0.46);
		vec3 silver_rim = vec3(1.0, 0.89, 0.72);

		float belly_to_mid = smoothstep(0.14, 0.74, detail * 0.45 + light_trans * 0.55 + side_bias * 0.28);
		vec3 cloud_col = mix(dark_belly, mid_cloud, belly_to_mid);

		// Golden-hour rim illumination where clouds break open near the sun
		float rim_factor = smoothstep(0.30, 0.85, light_trans) * (0.35 + 0.65 * side_bias);
		float silver_lining = pow(max(sun_dot, 0.0001), 3.0) * smoothstep(0.20, 0.75, 1.0 - cloud_density * 0.65);
		cloud_col = mix(cloud_col, warm_rim, rim_factor * 0.68);
		cloud_col += silver_rim * silver_lining * 0.42;

		// Atmospheric perspective fading distant low clouds softly into horizon band
		float dist_blend = smoothstep(0.0, 0.24, dir.y);
		vec3 dist_tint = mix(horizon_cool, horizon_warm, side_bias * 0.75);
		cloud_col = mix(dist_tint * 0.88, cloud_col, 0.42 + 0.58 * dist_blend);

		col = mix(col, cloud_col, cloud_density * horizon_fade * 0.88);
	}

	// Crisp controlled sun halo & disk (clamped to avoid SDR washout)
	float sd_safe = max(sun_dot, 0.0001);
	col += vec3(1.0, 0.74, 0.42) * pow(sd_safe, 14.0) * 0.34;
	col += vec3(1.0, 0.88, 0.68) * pow(sd_safe, 72.0) * 0.42;
	col += vec3(1.0, 0.94, 0.82) * pow(sd_safe, 360.0) * 0.65;

	// Warm dusty aerial perspective horizon band (softens terrain-sky seam from high altitude)
	float haze = exp(-max(dir.y, 0.0) * 9.5);
	vec3 haze_col = mix(vec3(0.58, 0.51, 0.45), vec3(0.88, 0.65, 0.42), side_bias);
	col = mix(col, haze_col, haze * 0.54);

	COLOR = clamp(col, vec3(0.0), vec3(2.2));
}
