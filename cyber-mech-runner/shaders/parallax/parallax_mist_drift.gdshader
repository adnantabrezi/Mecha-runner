shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform vec3 mist_col : source_color = vec3(0.24, 0.40, 0.68);
uniform float opacity : hint_range(0.0, 1.0) = 0.36;
uniform float drift_speed = 0.03;
uniform float noise_scale = 2.6;
uniform float vertical_fade_mode = 0.0; // 0 = centered wisp/cloud, 1 = bottom horizon haze band
uniform float time_sec = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * noise2(p);
		p = p * 2.08 + vec2(11.3, 7.1);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 nuv = vec2(UV.x * noise_scale + time_sec * drift_speed, UV.y * noise_scale * 0.65);
	float n = fbm(nuv);
	float a = 1.0;

	if (vertical_fade_mode < 0.5) {
		// Soft elliptical cloud / smoke wisp with zero hard quad edges
		vec2 d = (UV - vec2(0.5)) * 2.0;
		float rad = smoothstep(1.0, 0.15, length(d));
		a = rad * smoothstep(0.28, 0.78, n) * opacity;
	} else {
		// Smooth wide horizon mist band (bright near middle-bottom, soft fade top & bottom)
		float y_mask = smoothstep(0.0, 0.45, UV.y) * smoothstep(1.0, 0.35, UV.y);
		a = y_mask * mix(0.62, 1.0, n) * opacity;
	}

	ALBEDO = mist_col * (0.85 + 0.30 * n);
	ALPHA = a;
}
