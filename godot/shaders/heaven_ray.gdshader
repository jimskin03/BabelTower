shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec4 ray_color : source_color = vec4(1.0, 0.88, 0.56, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.14;
uniform float edge_softness : hint_range(0.5, 6.0) = 2.6;

void fragment() {
	// Softly fade out at top and bottom ends so there are ZERO hard edges
	float v_fade = sin(clamp(UV.y, 0.0, 1.0) * 3.14159265);
	v_fade = pow(v_fade, 1.5);

	// Fresnel edge fade so cylinder silhouettes disappear seamlessly into the sky
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge_fade = pow(facing, edge_softness);

	float alpha = v_fade * edge_fade * intensity;
	ALBEDO = ray_color.rgb;
	ALPHA = clamp(alpha, 0.0, 0.35);
}
