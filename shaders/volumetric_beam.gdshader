shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 beam_color : source_color = vec4(1.0, 0.94, 0.78, 1.0);
uniform float intensity : hint_range(0.0, 2.0) = 0.24;

void fragment() {
	// Soft Fresnel edge fade so cone never looks like a hard geometry cylinder
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge = pow(ndv, 1.65);
	// UV.y goes 0 (tip near flashlight lens) -> 1 (far wide end)
	float dist_fade = pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.85);
	float tip_fade = smoothstep(0.0, 0.08, UV.y);
	// Subtle floating dust shimmer in the beam
	float dust = 0.88 + 0.12 * sin(UV.y * 18.0 - TIME * 1.4 + UV.x * 12.0);
	float alpha = edge * dist_fade * tip_fade * intensity * dust;
	ALBEDO = beam_color.rgb;
	ALPHA = clamp(alpha, 0.0, 0.65);
}
