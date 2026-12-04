shader_type canvas_item;

void fragment() {
	vec2 offset = TEXTURE_PIXEL_SIZE * 4.0;
	vec4 sample_color = texture(TEXTURE, UV) * 4.0;
	sample_color += (texture(TEXTURE, UV - vec2(offset.x, 0.0))
		+ texture(TEXTURE, UV + vec2(offset.x, 0.0))
		+ texture(TEXTURE, UV - vec2(0.0, offset.y))
		+ texture(TEXTURE, UV + vec2(0.0, offset.y))) * 2.0;
	sample_color += texture(TEXTURE, UV - offset) + texture(TEXTURE, UV + offset)
		+ texture(TEXTURE, UV + vec2(offset.x, -offset.y))
		+ texture(TEXTURE, UV + vec2(-offset.x, offset.y));
	COLOR = vec4(sample_color.rgb * 0.048, sample_color.a / 16.0);
}
