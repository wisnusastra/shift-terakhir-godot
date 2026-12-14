shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;

uniform vec4 albedo_tint : source_color = vec4(0.18, 0.34, 0.16, 1.0);
uniform float wind_speed = 1.65;
uniform float wind_strength = 0.085;
uniform float roughness_val : hint_range(0.0, 1.0) = 0.86;

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h_factor = clamp(VERTEX.y * 1.4, 0.0, 1.2);
	float sway_x = sin(TIME * wind_speed + world_pos.x * 0.7 + world_pos.z * 0.5) * wind_strength * h_factor;
	float sway_z = cos(TIME * (wind_speed * 0.83) + world_pos.z * 0.9 - world_pos.x * 0.4) * (wind_strength * 0.75) * h_factor;
	VERTEX.x += sway_x;
	VERTEX.z += sway_z;
}

void fragment() {
	ALBEDO = albedo_tint.rgb * (0.78 + 0.30 * UV.y);
	ROUGHNESS = roughness_val;
	METALLIC = 0.0;
}
