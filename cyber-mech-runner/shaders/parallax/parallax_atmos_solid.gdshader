shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

uniform vec3 albedo_col : source_color = vec3(0.09, 0.13, 0.22);
uniform vec3 rim_col : source_color = vec3(0.28, 0.62, 0.98);
uniform float rim_strength : hint_range(0.0, 2.0) = 0.48;
uniform vec3 sun_dir = vec3(-0.45, 0.68, 0.58);
uniform vec3 fog_col : source_color = vec3(0.14, 0.24, 0.46);
uniform float aerial_factor : hint_range(0.0, 1.0) = 0.25;
uniform float mist_bot_y = -12.0;
uniform float mist_top_y = -2.0;
uniform float layer_base_y = 0.0;
uniform float mist_strength : hint_range(0.0, 1.0) = 0.72;
uniform float surface_shade : hint_range(0.2, 2.0) = 1.0;

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	vec3 l = normalize(sun_dir);

	// Stylized half-lambert key shading + cool shadow tint
	float ndl = dot(n, l) * 0.5 + 0.5;
	float key = mix(0.54, 1.18, smoothstep(0.18, 0.85, ndl));
	vec3 lit = albedo_col * key * surface_shade;

	// Crisp Fresnel rim highlight separating foreground & midground silhouettes
	float fresnel = pow(1.0 - max(0.0, dot(n, v)), 2.8);
	float up_rim = clamp(n.y * 0.5 + 0.5, 0.15, 1.0);
	lit += rim_col * fresnel * up_rim * rim_strength;

	// Distance aerial perspective + altitude valley mist fade
	vec3 col = mix(lit, fog_col, aerial_factor);
	float alt_u = 1.0 - smoothstep(mist_bot_y, mist_top_y, v_world_pos.y - layer_base_y);
	col = mix(col, fog_col, alt_u * mist_strength);

	ALBEDO = col;
}
