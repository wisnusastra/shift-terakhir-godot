shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float glitch_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float danger_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float retro_pixel_scale : hint_range(0.0, 1.0) = 0.48;
uniform float vhs_strength : hint_range(0.0, 1.0) = 1.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 centered = uv * 2.0 - 1.0;
	float dist_sq = dot(centered, centered);

	// Subtle CRT camcorder lens curvature
	uv = uv + centered * dist_sq * (0.016 * vhs_strength);

	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		COLOR = vec4(0.0, 0.0, 0.0, 1.0);
	} else {
		// Subtle Fears-to-Fathom PS2/VHS resolution quantization (keeps text/UI crisp since overlay sits below HUD)
		vec2 res = vec2(1.0) / SCREEN_PIXEL_SIZE;
		float target_h = mix(720.0, 460.0, retro_pixel_scale);
		vec2 grid = vec2(target_h * (res.x / max(res.y, 1.0)), target_h);
		vec2 sample_uv = mix(uv, (floor(uv * grid) + 0.5) / grid, retro_pixel_scale * 0.65);

		// Horizontal VHS tracking tear during glitches
		float band = floor(sample_uv.y * 46.0);
		float tear_n = hash12(vec2(band, floor(TIME * 20.0)));
		if (glitch_intensity > 0.02 && tear_n > (1.0 - glitch_intensity * 0.48)) {
			sample_uv.x += (tear_n - 0.5) * 0.085 * glitch_intensity;
		}

		// Subtle VHS chroma bleed & aberration
		float ca = (0.0014 + glitch_intensity * 0.009 + danger_intensity * 0.0032) * vhs_strength;
		float r = texture(screen_texture, vec2(sample_uv.x + ca, sample_uv.y)).r;
		float g = texture(screen_texture, sample_uv).g;
		float b = texture(screen_texture, vec2(sample_uv.x - ca, sample_uv.y)).b;
		vec3 col = vec3(r, g, b);

		// Soft 6-bit retro color banding
		col = mix(col, floor(col * 46.0 + 0.5) / 46.0, 0.55 * vhs_strength);

		// Animated organic film grain
		float grain = (hash12(sample_uv * grid + fract(TIME * 19.7) * 97.0) - 0.5)
			* (0.055 + glitch_intensity * 0.20 + danger_intensity * 0.045) * vhs_strength;
		col += grain;

		// Fine CRT scanlines
		float scan = sin(sample_uv.y * grid.y * 2.2) * 0.024 * vhs_strength;
		col -= scan;

		// Faint rolling VHS head-switch tracking bar
		float bar_y = fract(TIME * 0.09);
		float bar = smoothstep(0.028, 0.0, abs(sample_uv.y - bar_y)) * (0.03 + glitch_intensity * 0.14) * vhs_strength;
		col += vec3(bar * 0.65, bar * 0.74, bar * 0.70);

		// Midnight horror fluorescent film grade (cool shadows, warm highlights)
		col *= vec3(0.95, 1.00, 0.97);

		// Dynamic vignette darkening with danger pulse
		float pulse = 1.0 + sin(TIME * 6.5) * 0.04 * danger_intensity;
		float vig = smoothstep(1.36, 0.28, length(centered) * pulse);
		col *= mix(0.56 - danger_intensity * 0.30, 1.06, vig);

		COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
	}
}
