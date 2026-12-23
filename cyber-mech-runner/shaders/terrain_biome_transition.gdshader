shader_type spatial;
render_mode cull_back, depth_draw_opaque;

uniform vec4 base_albedo : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform vec4 target_tint : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float metallic_val = 0.2;
uniform float roughness_val = 0.6;
uniform vec4 base_emission : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy = 0.0;
uniform vec4 edge_glow : source_color = vec4(0.1, 0.9, 1.0, 1.0);
uniform float edge_energy = 1.6;
uniform float is_emissive = 0.0;

uniform float progress = 0.0;
uniform float is_incoming = 0.0;
uniform float sweep_center_x = 0.0;
uniform float sweep_half_w = 16.0;

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float rel_x = clamp((v_world_pos.x - sweep_center_x) / max(1.0, sweep_half_w), -1.0, 1.0);
	float p_smooth = progress * progress * (3.0 - 2.0 * progress);
	float diag = rel_x * 0.22 + sin(v_world_pos.y * 2.1 + v_world_pos.x * 0.7) * 0.02;
	float local_t = clamp(p_smooth * 1.48 - 0.24 - diag, 0.0, 1.0);

	vec3 alb = base_albedo.rgb;
	vec3 em = base_emission.rgb * emission_energy;
	vec3 mid_em = edge_glow.rgb * (edge_energy * (is_emissive > 0.5 ? 0.85 : 0.08));
	if (is_incoming < 0.5) {
		float cmix = smoothstep(0.0, 0.52, local_t);
		alb = mix(alb, target_tint.rgb, cmix);
		em = mix(em, mid_em, cmix);
	} else {
		float cmix = smoothstep(0.48, 1.0, local_t);
		alb = mix(target_tint.rgb, alb, cmix);
		em = mix(mid_em, em, cmix);
	}

	float dist_mid = abs(local_t - 0.5);
	float band = 1.0 - smoothstep(0.0, 0.09, dist_mid);
	float scan = 0.72 + 0.28 * sin(v_world_pos.y * 14.0 + v_world_pos.x * 3.0);
	float rim_mask = smoothstep(0.01, 0.10, local_t) * (1.0 - smoothstep(0.90, 0.99, local_t));
	em += edge_glow.rgb * (edge_energy * 0.48 * band * scan * rim_mask);

	ALBEDO = alb;
	METALLIC = metallic_val;
	ROUGHNESS = roughness_val;
	EMISSION = em;
}
