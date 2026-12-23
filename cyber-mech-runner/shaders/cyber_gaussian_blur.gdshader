shader_type canvas_item;

uniform vec2 blur_offset = vec2(1.6, 0.0);

void fragment() {
	vec2 step_uv = TEXTURE_PIXEL_SIZE * blur_offset;
	vec4 c = texture(TEXTURE, UV) * 0.204164;
	c += texture(TEXTURE, UV + step_uv * 1.407333) * 0.304005;
	c += texture(TEXTURE, UV - step_uv * 1.407333) * 0.304005;
	c += texture(TEXTURE, UV + step_uv * 3.294215) * 0.093913;
	c += texture(TEXTURE, UV - step_uv * 3.294215) * 0.093913;
	COLOR = c;
}
