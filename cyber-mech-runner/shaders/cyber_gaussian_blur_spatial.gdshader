shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform sampler2D source_tex : source_color, filter_linear, repeat_disable;
uniform vec2 blur_offset = vec2(0.0, 1.6);
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void fragment() {
	vec2 tex_size = vec2(textureSize(source_tex, 0));
	vec2 step_uv = blur_offset / max(tex_size, vec2(1.0));
	vec4 c = texture(source_tex, UV) * 0.204164;
	c += texture(source_tex, UV + step_uv * 1.407333) * 0.304005;
	c += texture(source_tex, UV - step_uv * 1.407333) * 0.304005;
	c += texture(source_tex, UV + step_uv * 3.294215) * 0.093913;
	c += texture(source_tex, UV - step_uv * 3.294215) * 0.093913;
	ALBEDO = c.rgb * tint_color.rgb;
	ALPHA = c.a * tint_color.a;
}
