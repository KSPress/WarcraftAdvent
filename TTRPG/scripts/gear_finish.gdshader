shader_type canvas_item;
render_mode unshaded;

uniform int model;
uniform vec4 body : source_color;
uniform vec4 grain : source_color;
uniform vec4 accent : source_color;
uniform vec4 metal : source_color;
uniform bool mossy = false;

vec3 shade(vec3 pigment, float light) {
	return mix(pigment * min(light * 2.0, 1.0), vec3(1.0), max(2.0 * light - 1.0, 0.0));
}

float band(float x, float a, float b) {
	return smoothstep(a - 0.005, a + 0.005, x) * (1.0 - smoothstep(b - 0.005, b + 0.005, x));
}

void fragment() {
	vec3 rgb = COLOR.rgb;
	float light = dot(rgb, vec3(0.299, 0.587, 0.114));
	float chroma = max(max(rgb.r, rgb.g), rgb.b) - min(min(rgb.r, rgb.g), rgb.b);
	float red = (rgb.r - rgb.g) / max(chroma, 0.01);
	float x = UV.x;
	float wood = 0.0;
	float trim = 0.0;
	float value = light;
	// Separate materials using the original painted colors and grip positions.
	if (model == 11287) {
		wood = 1.0;
	} else if (model == 25) {
		wood = band(x, 0.78, 0.918) * smoothstep(0.1, 0.27, chroma);
	} else if (model == 2131) {
		trim = smoothstep(0.015, 0.13, rgb.b - rgb.r);
	} else if (model == 2092 || model == -1) {
		trim = model == 2092 ? band(x, 0.1, 0.275) : band(x, 0.735, 0.91);
		trim *= smoothstep(0.38, 0.63, red);
	} else if (model == 36) {
		wood = band(x, 0.11, 0.65);
	} else if (model == 2361 || model == 12282) {
		wood = smoothstep(0.06, 0.15, chroma) * smoothstep(0.01, 0.065, rgb.r - rgb.g);
		trim = (1.0 - smoothstep(-0.02, 0.05, rgb.r - rgb.g)) * smoothstep(0.02, 0.1, rgb.g - rgb.b);
		if (model == 12282) {
			wood *= band(x, 0.1, 0.61) + band(x, 0.65, 0.72) + band(x, 0.86, 0.93);
			wood *= band(UV.y, 0.42, 0.57);
			trim *= 1.0 - step(0.35, x);
		}
	} else if (model == 2490) {
		trim = smoothstep(0.54, 0.76, red) * smoothstep(0.04, 0.13, chroma);
		wood = smoothstep(0.06, 0.14, chroma) * (1.0 - smoothstep(0.43, 0.6, red));
	} else if (model == 2504) {
		wood = 1.0;
		trim = (1.0 - smoothstep(0.28, 0.51, red)) * smoothstep(0.38, 0.53, x);
		value = mix(min(1.0, 1.22 * light), 0.71 * light, trim);
	} else if (model == 1166) {
		// Warm planks and splinters have stronger chroma than the riveted rim.
		wood = smoothstep(0.22, 0.4, chroma / max(rgb.r, 0.01));
		value = min(1.0, 1.12 * light);
	} else if (model == 6176) {
		wood = 1.0 - smoothstep(0.56, 0.72, red);
	} else if (model == 35) {
		wood = 1.0;
		trim = smoothstep(0.0, 0.09, rgb.g - rgb.r);
	} else if (model == 3661 || model == 4938) {
		float binding = 1.0 - smoothstep(0.08, 0.22, chroma);
		wood = 1.0 - binding;
		trim = model == 3661 ? binding : 0.0;
		value = min(1.0, light * mix(1.0, 1.45, wood));
	}

	vec3 base = body.rgb;
	vec3 highlight = grain.rgb;
	if (mossy) {
		float growth = smoothstep(0.25, 0.65, UV.y + 0.17 * sin(19.0 * UV.x + 4.0 * UV.y) + chroma * 0.25);
		base = mix(vec3(0.39, 0.23, 0.12), base, growth);
		highlight = mix(vec3(0.86, 0.65, 0.39), highlight, growth);
	}
	vec3 timber = mix(base * min(value / 0.57, 1.0), highlight, pow(max((value - 0.57) / 0.43, 0.0), 1.55));
	if (model == 2504) {
		// Keep the string legible even on ebony bows.
		timber = mix(timber, rgb, (1.0 - smoothstep(0.36, 0.43, x)) * (1.0 - smoothstep(0.28, 0.48, red)));
	}
	vec3 surface = mix(shade(metal.rgb, light), timber, wood);
	COLOR.rgb = mix(surface, shade(accent.rgb, value), trim);
}
