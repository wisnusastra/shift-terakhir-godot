shader_type canvas_item;

// Authentic Fears-to-Fathom cinematic found-footage grading (smooth realistic 3D, NOT crunchy pixelated PS1!)
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform float glitch_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float danger_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float vhs_strength : hint_range(0.0, 1.0) = 1.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 centered = uv * 2.0 - 1.0;

	// Authentic Fears-to-Fathom subtle camcorder fisheye lens curve (inspired by BATPANn VHS_Mobile.shader!)
	float dist_sq = dot(centered, centered);
	uv = uv + centered * dist_sq * (0.018 * vhs_strength);

	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		COLOR = vec4(0.0, 0.0, 0.0, 1.0);
	} else {
		vec2 sample_uv = uv;
		// Horizontal tracking tear ONLY during horror glitches
		float band = floor(sample_uv.y * 54.0);
		float tear_n = hash12(vec2(band, floor(TIME * 22.0)));
		if (glitch_intensity > 0.02 && tear_n > (1.0 - glitch_intensity * 0.45)) {
			sample_uv.x += (tear_n - 0.5) * 0.075 * glitch_intensity;
		}

		// Authentic F2F subtle horizontal chromatic bleed (stronger at lens edge & scares)
		float edge = smoothstep(0.28, 1.20, length(centered));
		float ca = (0.0014 * edge + glitch_intensity * 0.008 + danger_intensity * 0.0025) * vhs_strength;
		float r = texture(screen_texture, vec2(sample_uv.x + ca, sample_uv.y)).r;
		float g = texture(screen_texture, sample_uv).g;
		float b = texture(screen_texture, vec2(sample_uv.x - ca, sample_uv.y)).b;
		vec3 col = vec3(r, g, b);

		// Fears-to-Fathom filmic grade: slightly desaturated, deeper shadows, moody contrast
		float luma = dot(col, vec3(0.299, 0.587, 0.114));
		col = mix(col, vec3(luma), 0.14 * vhs_strength);
		col = clamp((col - 0.015) * 1.05, 0.0, 1.0);

		// Fine realistic analog film grain
		vec2 res = vec2(1.0) / SCREEN_PIXEL_SIZE;
		float grain = (hash12(sample_uv * res * 0.65 + fract(TIME * 23.1) * 113.0) - 0.5)
			* (0.036 + glitch_intensity * 0.16 + danger_intensity * 0.032) * vhs_strength;
		col += grain;

		// Ultra-subtle camcorder scanline texture
		float scan = sin(sample_uv.y * res.y * 1.15) * 0.010 * vhs_strength;
		col -= scan;

		// Claustrophobic F2F dark vignette pulsing with danger
		float pulse = 1.0 + sin(TIME * 6.2) * 0.035 * danger_intensity;
		float vig = smoothstep(1.38, 0.30, length(centered) * pulse);
		col *= mix(0.46 - danger_intensity * 0.28, 1.04, vig);

		COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
	}
}
