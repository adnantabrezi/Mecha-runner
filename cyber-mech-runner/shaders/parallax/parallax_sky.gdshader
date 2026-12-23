shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform vec3 zenith_col : source_color = vec3(0.025, 0.055, 0.155);
uniform vec3 upper_col : source_color = vec3(0.065, 0.145, 0.345);
uniform vec3 mid_col : source_color = vec3(0.145, 0.245, 0.500);
uniform vec3 horizon_col : source_color = vec3(0.285, 0.255, 0.545);
uniform vec3 nadir_col : source_color = vec3(0.060, 0.075, 0.165);
uniform vec3 nebula_col : source_color = vec3(0.380, 0.210, 0.620);
uniform float star_intensity : hint_range(0.0, 2.5) = 1.0;
uniform float nebula_intensity : hint_range(0.0, 2.0) = 0.85;
uniform float sky_scroll_u = 0.0;
uniform float time_sec = 0.0;
uniform float fast_mobile = 0.0;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p, int octaves) {
	float v = 0.0;
	float a = 0.5;
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	for (int i = 0; i < octaves; i++) {
		v += a * noise2(p);
		p = rot * p * 2.03 + vec2(17.1, 31.7);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	// UV.y = 0 at top (zenith), 1 at bottom (nadir) on QuadMesh
	float y = clamp(UV.y, 0.0, 1.0);
	vec3 col = zenith_col;
	if (y < 0.28) {
		col = mix(zenith_col, upper_col, smoothstep(0.0, 0.28, y));
	} else if (y < 0.54) {
		col = mix(upper_col, mid_col, smoothstep(0.28, 0.54, y));
	} else if (y < 0.72) {
		col = mix(mid_col, horizon_col, smoothstep(0.54, 0.72, y));
	} else {
		col = mix(horizon_col, nadir_col, smoothstep(0.72, 1.0, y));
	}

	// Flowing cyberpunk nebula band across upper-mid sky
	vec2 neb_uv = vec2(UV.x * 3.2 + sky_scroll_u * 0.4 + time_sec * 0.004, UV.y * 2.2);
	float n1 = fbm(neb_uv, (fast_mobile < 0.5) ? 4 : 2);
	float neb_mix = n1;
	if (fast_mobile < 0.5) {
		float n2 = fbm(neb_uv * 1.85 - vec2(time_sec * 0.003, 1.4), 4);
		neb_mix = n1 * 0.62 + n2 * 0.38;
	}
	float neb_mask = smoothstep(0.36, 0.78, neb_mix);
	float sky_band = smoothstep(0.02, 0.32, y) * (1.0 - smoothstep(0.55, 0.80, y));
	col += nebula_col * neb_mask * sky_band * nebula_intensity * 0.68;

	// Soft horizon atmospheric glow streak
	float hglow = exp(-pow((y - 0.67) * 9.0, 2.0));
	col += mix(horizon_col, nebula_col, 0.35) * hglow * 0.22;

	// Crisp starfield concentrated in upper half of sky (1 layer on mobile to halve per-pixel hash cost)
	float star_vis = (1.0 - smoothstep(0.10, 0.62, y)) * star_intensity;
	if (star_vis > 0.01) {
		int max_layers = (fast_mobile < 0.5) ? 2 : 1;
		for (int layer = 0; layer < max_layers; layer++) {
			float scale_g = (layer == 0) ? 95.0 : 165.0;
			vec2 suv = vec2(UV.x * 2.2 + sky_scroll_u * (layer == 0 ? 0.15 : 0.08), UV.y) * scale_g;
			vec2 cell = floor(suv);
			vec2 f = fract(suv) - 0.5;
			float rnd = hash21(cell + float(layer) * 71.0);
			if (rnd > (layer == 0 ? 0.965 : 0.945)) {
				vec2 offset = vec2(hash21(cell + 13.7), hash21(cell + 29.3)) - 0.5;
				float d = length(f - offset * 0.62);
				float rad = (layer == 0) ? 0.16 : 0.12;
				float twinkle = 0.72 + 0.28 * sin(time_sec * (1.4 + rnd * 2.5) + rnd * 40.0);
				float s = smoothstep(rad, 0.0, d) * twinkle * star_vis;
				vec3 scol = mix(vec3(0.75, 0.88, 1.0), vec3(1.0, 0.86, 0.95), fract(rnd * 19.3));
				col += scol * s * (layer == 0 ? 1.15 : 0.72);
			}
		}
	}

	ALBEDO = col;
}
