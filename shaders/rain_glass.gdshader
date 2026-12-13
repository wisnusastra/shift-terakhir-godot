shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec4 tint : source_color = vec4(0.45, 0.58, 0.66, 0.20);
uniform float rain_speed : hint_range(0.1, 3.0) = 0.72;
uniform float rain_amount : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	float wet = 0.0;
	if (rain_amount > 0.01) {
		vec2 uv = UV * vec2(18.0, 6.0);
		vec2 cell = floor(uv);
		vec2 f = fract(uv);
		float h = hash21(cell);
		float y_drop = fract(TIME * rain_speed * (0.6 + h * 0.8) + h * 11.0);
		float x_drop = 0.2 + 0.6 * fract(h * 17.3);
		float dx = abs(f.x - x_drop);
		float dy = f.y - y_drop;
		float bead = smoothstep(0.09, 0.01, length(vec2(dx * 2.2, dy * 1.4)));
		float trail = smoothstep(0.045, 0.0, dx) * smoothstep(0.42, 0.0, y_drop - f.y) * step(f.y, y_drop);
		wet = clamp(bead + trail * 0.55, 0.0, 1.0) * rain_amount;
	}

	ALBEDO = mix(tint.rgb, vec3(0.82, 0.90, 0.96), wet * 0.65);
	ROUGHNESS = mix(0.14, 0.04, wet);
	METALLIC = 0.16;
	ALPHA = clamp(tint.a + wet * 0.28, 0.08, 0.64);
}
