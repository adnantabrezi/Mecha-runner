shader_type canvas_item;

uniform vec4 outline_color : source_color = vec4(0.26, 0.90, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.04, 0.50, 1.0, 0.34);
uniform vec4 secondary_color : source_color = vec4(0.26, 0.90, 1.0, 1.0);
uniform vec4 tertiary_color : source_color = vec4(0.26, 0.90, 1.0, 1.0);
uniform int color_count = 1;
uniform float outline_radius = 4.0;
uniform float pulse_speed = 5.0;
uniform bool fast_mobile_mode = false;

void fragment() {
	float center_a = texture(TEXTURE, UV).a;
	if (center_a > 0.45) {
		discard;
	}

	vec2 px = TEXTURE_PIXEL_SIZE * outline_radius;
	float edge = 0.0;
	float glow = 0.0;

	const vec2 dirs[8] = vec2[8](
		vec2(1.0, 0.0),
		vec2(-1.0, 0.0),
		vec2(0.0, 1.0),
		vec2(0.0, -1.0),
		vec2(0.7071, 0.7071),
		vec2(-0.7071, 0.7071),
		vec2(0.7071, -0.7071),
		vec2(-0.7071, -0.7071)
	);

	if (fast_mobile_mode) {
		for (int i = 0; i < 8; i++) {
			float s1 = texture(TEXTURE, UV + dirs[i] * px * 0.85).a;
			float s2 = texture(TEXTURE, UV + dirs[i] * px * 1.45).a;
			edge = max(edge, s1);
			glow = max(glow, s2);
		}
	} else {
		for (int i = 0; i < 8; i++) {
			float s1 = texture(TEXTURE, UV + dirs[i] * px * 0.50).a;
			float s2 = texture(TEXTURE, UV + dirs[i] * px * 1.00).a;
			float s3 = texture(TEXTURE, UV + dirs[i] * px * 1.55).a;
			edge = max(edge, max(s1, s2));
			glow = max(glow, s3);
		}
	}

	float amp = (pulse_speed > 7.0) ? 0.16 : 0.10;
	float pulse = (1.0 - amp) + amp * sin(TIME * pulse_speed);
	float alpha = max(edge * outline_color.a, glow * glow_color.a) * pulse;
	if (alpha <= 0.01) {
		discard;
	}

	vec3 rim_rgb = outline_color.rgb;
	vec3 halo_rgb = glow_color.rgb;
	if (color_count == 2) {
		float wave = 0.5 + 0.5 * sin(UV.y * 28.0 - TIME * 4.5 + UV.x * 10.0);
		rim_rgb = mix(outline_color.rgb, secondary_color.rgb, smoothstep(0.32, 0.78, wave) * 0.78);
		halo_rgb = mix(glow_color.rgb, secondary_color.rgb * 0.62, 0.58);
	} else if (color_count >= 3) {
		float phase = fract(UV.y * 2.4 - TIME * 0.75 + UV.x * 0.65);
		if (phase < 0.3333) {
			rim_rgb = mix(outline_color.rgb, secondary_color.rgb, smoothstep(0.0, 0.3333, phase));
		} else if (phase < 0.6666) {
			rim_rgb = mix(secondary_color.rgb, tertiary_color.rgb, smoothstep(0.3333, 0.6666, phase));
		} else {
			rim_rgb = mix(tertiary_color.rgb, outline_color.rgb, smoothstep(0.6666, 1.0, phase));
		}
		halo_rgb = mix(outline_color.rgb, secondary_color.rgb, 0.5) * 0.55;
	}

	vec3 col = mix(halo_rgb, rim_rgb, clamp(edge * 1.4, 0.0, 1.0));
	COLOR = vec4(col, alpha);
}
