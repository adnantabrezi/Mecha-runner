shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque, blend_mix;

uniform float body_mode = 0.0; // 0 = Giant Planet, 1 = Moon
uniform vec3 lit_col : source_color = vec3(0.28, 0.56, 0.95);
uniform vec3 dark_col : source_color = vec3(0.03, 0.06, 0.16);
uniform vec3 rim_col : source_color = vec3(0.45, 0.86, 1.0);
uniform vec3 cloud_col : source_color = vec3(0.72, 0.90, 1.0);
uniform vec3 sky_blend_col : source_color = vec3(0.07, 0.14, 0.34);
uniform vec3 light_dir = vec3(-0.62, 0.55, 0.56);
uniform float time_sec = 0.0;
uniform float visibility_alpha : hint_range(0.0, 1.0) = 0.96;
uniform float fast_mobile = 0.0;

float hash31(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash31(i + vec3(0,0,0)), hash31(i + vec3(1,0,0)), f.x),
			mix(hash31(i + vec3(0,1,0)), hash31(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash31(i + vec3(0,0,1)), hash31(i + vec3(1,0,1)), f.x),
			mix(hash31(i + vec3(0,1,1)), hash31(i + vec3(1,1,1)), f.x), f.y),
		f.z);
}

float fbm3(vec3 p, int octaves) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < octaves; i++) {
		v += a * noise3(p);
		p = p * 2.04 + vec3(3.1, 5.7, 1.9);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 l = normalize(light_dir);
	vec3 v = normalize(VIEW);

	float ndotl = dot(n, l);
	float crescent = smoothstep(-0.18, 0.58, ndotl);
	float fresnel = pow(1.0 - max(0.0, dot(n, v)), 3.2);

	// Procedural planetary bands/continents or craters (2 octaves on mobile to halve 3D noise cost)
	int octs = (fast_mobile < 0.5) ? 4 : 2;
	vec3 sample_p = n * (body_mode < 0.5 ? vec3(2.4, 5.2, 2.4) : vec3(6.2, 6.2, 6.2));
	if (body_mode < 0.5) {
		sample_p.x += time_sec * 0.012;
		sample_p.z += time_sec * 0.008;
	}
	float terrain = fbm3(sample_p, octs);
	float swirls = (fast_mobile < 0.5)
		? fbm3(sample_p * 2.2 + vec3(terrain * 1.4, 0.0, 0.0), 4)
		: noise3(sample_p * 2.2 + vec3(terrain * 1.4, 0.0, 0.0));

	vec3 surf = mix(lit_col * 0.58, lit_col, smoothstep(0.32, 0.72, terrain));
	if (body_mode < 0.5) {
		float clouds = smoothstep(0.48, 0.76, swirls);
		surf = mix(surf, cloud_col, clouds * 0.65);
	} else {
		float craters = smoothstep(0.55, 0.78, swirls);
		surf = mix(surf, lit_col * 0.42, craters * 0.45);
	}

	// Dark side blends softly into atmospheric sky color (authentic daylight/dusk planet look!)
	vec3 base = mix(mix(dark_col, sky_blend_col, 0.55), surf, crescent);
	// Bright sunlit atmospheric limb halo
	float lit_rim = fresnel * smoothstep(-0.32, 0.45, ndotl);
	vec3 col = base + rim_col * lit_rim * (body_mode < 0.5 ? 1.55 : 0.95);
	// Subtle atmospheric scatter on edge
	col = mix(col, sky_blend_col, fresnel * (1.0 - crescent) * 0.45);

	ALBEDO = col;
	ALPHA = visibility_alpha;
}
