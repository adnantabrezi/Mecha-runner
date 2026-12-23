shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

uniform int glow_mode = 0; // 0=Neon, 1=BeaconPulse, 2=WindowGrid, 3=HoloSign
uniform vec3 glow_col : source_color = vec3(0.08, 0.92, 1.0);
uniform vec3 secondary_col : source_color = vec3(1.0, 0.24, 0.68);
uniform vec3 warm_col : source_color = vec3(1.0, 0.78, 0.34);
uniform float glow_energy : hint_range(0.0, 6.0) = 2.4;
uniform vec3 fog_col : source_color = vec3(0.14, 0.24, 0.46);
uniform float aerial_factor : hint_range(0.0, 1.0) = 0.20;
uniform float mist_bot_y = -12.0;
uniform float mist_top_y = -2.0;
uniform float layer_base_y = 0.0;
uniform float mist_strength : hint_range(0.0, 1.0) = 0.65;
uniform float time_sec = 0.0;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 em = glow_col * glow_energy;

	if (glow_mode == 1) {
		// Asynchronous aviation strobe pulse based on world position
		float phase = fract(v_world_pos.x * 0.137 + v_world_pos.y * 0.071) * 6.283;
		float pulse = pow(0.5 + 0.5 * sin(time_sec * 3.1 + phase), 3.0);
		em *= mix(0.22, 1.45, pulse);
	} else if (glow_mode == 2) {
		// Procedural razor-sharp cyberpunk skyscraper window grid
		vec2 grid_uv = UV * vec2(14.5, 22.0);
		vec2 cell = floor(grid_uv);
		vec2 f = fract(grid_uv);
		// Structural steel mullions between windows
		float frame = smoothstep(0.14, 0.24, f.x) * smoothstep(0.86, 0.76, f.x) * smoothstep(0.22, 0.34, f.y) * smoothstep(0.80, 0.68, f.y);
		float floor_band = hash21(vec2(floor(cell.y * 0.5), 7.0));
		float rnd = hash21(cell);
		float is_lit = step(0.55, rnd * 0.72 + floor_band * 0.42);
		vec3 wcol = glow_col;
		if (rnd > 0.84) {
			wcol = secondary_col;
		} else if (rnd < 0.32) {
			wcol = warm_col;
		}
		float flicker = 0.90 + 0.10 * sin(time_sec * 1.8 + rnd * 31.0);
		vec3 dark_glass = mix(vec3(0.022, 0.038, 0.082), fog_col * 0.42, aerial_factor);
		em = mix(dark_glass, wcol * glow_energy * 0.65 * flicker, frame * is_lit);
	} else if (glow_mode == 3) {
		// Animated holographic billboard scanlines + cyber stripes
		float scan = 0.72 + 0.28 * sin(UV.y * 85.0 - time_sec * 5.0);
		float band = smoothstep(0.15, 0.85, fract(UV.y * 2.2 - time_sec * 0.35));
		vec3 hcol = mix(glow_col, secondary_col, 0.35 + 0.65 * band);
		em = hcol * glow_energy * scan;
	}

	// Aerial fade & valley mist so distant neon glows softly without hard bottom seams
	vec3 col = mix(em, fog_col, aerial_factor * 0.52);
	float alt_u = 1.0 - smoothstep(mist_bot_y, mist_top_y, v_world_pos.y - layer_base_y);
	col = mix(col, fog_col, alt_u * mist_strength);

	ALBEDO = col;
}
