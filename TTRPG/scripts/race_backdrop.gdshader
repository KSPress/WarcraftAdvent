shader_type canvas_item;

uniform float blur_radius = 4.0;
uniform float brightness = 0.768;

void fragment() {
	vec2 offset = TEXTURE_PIXEL_SIZE * blur_radius;
	vec4 sample_color = texture(TEXTURE, UV) * 4.0;
	sample_color += (texture(TEXTURE, UV - vec2(offset.x, 0.0))
		+ texture(TEXTURE, UV + vec2(offset.x, 0.0))
		+ texture(TEXTURE, UV - vec2(0.0, offset.y))
		+ texture(TEXTURE, UV + vec2(0.0, offset.y))) * 2.0;
	sample_color += texture(TEXTURE, UV - offset) + texture(TEXTURE, UV + offset)
		+ texture(TEXTURE, UV + vec2(offset.x, -offset.y))
		+ texture(TEXTURE, UV + vec2(-offset.x, offset.y));
	COLOR = vec4(sample_color.rgb * brightness / 16.0, sample_color.a / 16.0);
}
