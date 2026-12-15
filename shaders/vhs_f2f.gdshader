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
		// Subtle VHS head-switching jitter at very bottom 1.8% of tape + horror tracking tear
		float band = floor(sample_uv.y * 62.0);
		float tear_n = hash12(vec2(band, floor(TIME * 24.0)));
		if (sample_uv.y > 0.982) {
			sample_uv.x += (hash12(vec2(floor(sample_uv.y * 240.0), floor(TIME * 30.0))) - 0.5) * 0.008 * vhs_strength;
		}
		if (glitch_intensity > 0.02 && tear_n > (1.0 - glitch_intensity * 0.48)) {
			sample_uv.x += (tear_n - 0.5) * 0.085 * glitch_intensity;
		} else if (danger_intensity > 0.35 && tear_n > 0.975) {
			sample_uv.x += (tear_n - 0.5) * 0.018 * danger_intensity;
		}

		// Authentic F2F edge chromatic bleed (stronger at lens corners, dark stress & scares)
		float edge = smoothstep(0.24, 1.18, length(centered));
		float ca = (0.0020 * edge + glitch_intensity * 0.009 + danger_intensity * 0.0032) * vhs_strength;
		float r = texture(screen_texture, vec2(sample_uv.x + ca, sample_uv.y)).r;
		float g = texture(screen_texture, sample_uv).g;
		float b = texture(screen_texture, vec2(sample_uv.x - ca, sample_uv.y)).b;
		vec3 col = vec3(r, g, b);

		// Fears-to-Fathom analog camcorder color grade: deeper shadows, cinematic S-curve contrast, subtle cool-shadow tint
		float luma = dot(col, vec3(0.299, 0.587, 0.114));
		col = mix(col, vec3(luma), 0.18 * vhs_strength);
		vec3 s_curve = col * col * (3.0 - 2.0 * col);
		col = mix(col, s_curve, 0.26 * vhs_strength);
		col = clamp((col - 0.022) * 1.07, 0.0, 1.0);
		// Subtle cool shadow cast / warm incandescent midtone split
		float shadow_mask = clamp(1.0 - luma * 2.4, 0.0, 1.0);
		col += vec3(-0.006, 0.002, 0.012) * shadow_mask * vhs_strength;

		// Low-light CCD camcorder grain (naturally stronger in dark shadows!)
		vec2 res = vec2(1.0) / SCREEN_PIXEL_SIZE;
		float low_light_boost = 1.0 + shadow_mask * 0.85;
		float grain = (hash12(sample_uv * res * 0.72 + fract(TIME * 27.3) * 137.0) - 0.5)
			* (0.042 * low_light_boost + glitch_intensity * 0.17 + danger_intensity * 0.040) * vhs_strength;
		col += grain;

		// Subtle analog scanlines
		float scan = sin(sample_uv.y * res.y * 1.15) * 0.013 * vhs_strength;
		col -= scan;

		// Claustrophobic F2F dark vignette pulsing with heartbeat danger
		float pulse = 1.0 + sin(TIME * 6.2) * 0.040 * danger_intensity;
		float vig = smoothstep(1.34, 0.26, length(centered) * pulse);
		col *= mix(0.38 - danger_intensity * 0.26, 1.05, vig);

		COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
	}
}
