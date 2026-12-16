shader_type canvas_item;

uniform sampler2D filtered_scene : source_color, filter_linear, repeat_disable;
uniform float brightness = 0.768;

// Cubic B-spline reconstruction. Combine the four weights on each axis
// into two bilinear reads so the gradient stays continuous across texels.
void fragment() {
	vec2 dims = vec2(textureSize(filtered_scene, 0));
	vec2 p = UV * dims - 0.5;
	vec2 f = fract(p);
	vec2 g = 1.0 - f;
	vec2 w0 = g * g * g / 6.0;
	vec2 w3 = f * f * f / 6.0;
	vec2 w1 = (4.0 - 6.0*f*f + 3.0*f*f*f) / 6.0;
	vec2 a = w0 + w1;
	vec2 base = floor(p) + 0.5;
	vec2 lo = (base - w0 / a) / dims;
	vec2 hi = (base + 1.0 + w3 / (1.0 - a)) / dims;
	vec3 top = mix(texture(filtered_scene, vec2(hi.x,lo.y)).rgb,
		texture(filtered_scene, lo).rgb, a.x);
	vec3 bottom = mix(texture(filtered_scene, hi).rgb,
		texture(filtered_scene, vec2(lo.x,hi.y)).rgb, a.x);
	COLOR = vec4(mix(bottom, top, a.y) * brightness, 1.0);
}
