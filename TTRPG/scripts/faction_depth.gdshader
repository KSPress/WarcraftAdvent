shader_type canvas_item;

void fragment() {
	vec2 step_uv = TEXTURE_PIXEL_SIZE * 3.5;
	vec4 color = texture(TEXTURE, UV) * 4.0;
	color += texture(TEXTURE, UV + vec2(step_uv.x, 0.0));
	color += texture(TEXTURE, UV - vec2(step_uv.x, 0.0));
	color += texture(TEXTURE, UV + vec2(0.0, step_uv.y));
	color += texture(TEXTURE, UV - vec2(0.0, step_uv.y));
	COLOR = vec4(color.rgb * 0.064, color.a / 8.0);
}

