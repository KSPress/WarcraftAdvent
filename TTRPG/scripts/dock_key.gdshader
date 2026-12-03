shader_type canvas_item;

void fragment() {
	vec4 color = texture(TEXTURE, UV);
	float peak = max(color.r, max(color.g, color.b));
	COLOR.a *= smoothstep(0.018, 0.082, peak);
}
