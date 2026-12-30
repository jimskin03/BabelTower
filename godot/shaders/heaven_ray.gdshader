shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec4 ray_color : source_color = vec4(1.0, 0.88, 0.56, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.14;
uniform float edge_softness : hint_range(0.5, 6.0) = 2.6;
uniform float shimmer_strength : hint_range(0.0, 1.0) = 0.28;
uniform float time_speed : hint_range(0.0, 4.0) = 0.55;

void fragment() {
	// Softly fade out at top and bottom ends so there are ZERO hard edges
	float v = clamp(UV.y, 0.0, 1.0);
	float v_fade = pow(sin(v * 3.14159265), 1.55);

	// Fresnel edge fade so cylinder silhouettes disappear seamlessly into the sky
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge_fade = pow(facing, edge_softness);

	// Subtle upward-drifting celestial shimmer streaks (WebGL2-safe, zero blowout)
	float t = TIME * time_speed;
	float streak = 0.5 + 0.5 * sin(UV.x * 25.13274 + sin(v * 6.28318 - t * 1.1) * 1.2 + t * 0.45);
	float wave = 0.5 + 0.5 * sin(v * 14.0 - t * 2.2 + UV.x * 12.56637);
	float shimmer = mix(1.0, 0.72 + 0.28 * (streak * 0.65 + wave * 0.35), shimmer_strength);

	float alpha = v_fade * edge_fade * intensity * shimmer;
	vec3 tint = mix(ray_color.rgb, vec3(1.0, 0.96, 0.84), v * 0.22 * shimmer);
	ALBEDO = tint;
	ALPHA = clamp(alpha, 0.0, 0.32);
}
