shader_type canvas_item;
render_mode unshaded;

uniform vec4 accent : source_color;
uniform vec4 metal : source_color;
uniform bool shield = false;
uniform bool staff = false;
uniform bool straight_staff = false;
uniform bool wood = false;
uniform bool mossy = false;

// Map midtones to the finish while keeping black outlines and bright reflections.
vec3 shade(vec3 pigment, float light) {
	return mix(pigment * min(light * 2.0, 1.0), vec3(1.0), max(2.0 * light - 1.0, 0.0));
}

void fragment() {
	vec3 rgb = COLOR.rgb;
	float light = dot(rgb, vec3(0.299, 0.587, 0.114));
	float chroma = max(max(rgb.r, rgb.g), rgb.b) - min(min(rgb.r, rgb.g), rgb.b);
	float mask = smoothstep(0.09, 0.26, chroma);
	if (shield) {
		// Warm red rim and gold field are both saturated.
		mask = smoothstep(0.33, 0.57, (rgb.r - rgb.g) / max(chroma, 0.01));
	}
	vec3 finish = mix(metal.rgb, accent.rgb, mask);
	if (staff) {
		// Straight staves have neutral bands. Bent staves have teal wrapping.
		float wrap = straight_staff ? 1.0 - smoothstep(0.08, 0.22, chroma) : smoothstep(0.0, 0.09, rgb.g - rgb.r);
		finish = mix(mix(vec3(0.63, 0.37, 0.17), metal.rgb, 0.32), accent.rgb, wrap);
	}
	if (wood) {
		// Follow the painted facets, reserving the lightest wood for narrow highlights.
		vec3 body = accent.rgb;
		vec3 grain = metal.rgb;
		if (mossy) {
			float growth = smoothstep(0.25, 0.65, UV.y + 0.17 * sin(19.0 * UV.x + 4.0 * UV.y) + chroma * 0.25);
			body = mix(vec3(0.39, 0.23, 0.12), body, growth);
			grain = mix(vec3(0.86, 0.65, 0.39), grain, growth);
		}
		COLOR.rgb = mix(body * min(light / 0.57, 1.0), grain, pow(max((light - 0.57) / 0.43, 0.0), 1.55));
	} else {
		COLOR.rgb = mix(rgb, shade(finish, light), 0.94);
	}
}
