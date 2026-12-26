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
	float keep = 0.0;
	float warm = smoothstep(0.16, 0.33, (rgb.r - rgb.b) / max(rgb.r, 0.01));
	float cool = smoothstep(0.01, 0.08, rgb.b - rgb.r);
	float y = UV.y;
	if (model == 15807 || model == 2508 || model == 3293 || model == 2754) {
		// Separate the stock or grip from the metal fittings and rivets.
		wood = warm;
	} else if (model == 2509) {
		wood = smoothstep(0.57, 0.78, red);
		trim = cool;
	} else if (model == 2506) {
		trim = band(x, 0.45, 0.55);
		wood = 1.0;
		keep = max(band(x, 0.105, 0.895) * (1.0 - step(0.347, y)), band(abs(x - 0.5), 0.05, 0.074));
	} else if (model == 2787) {
		wood = 1.0 - step(0.57, x);
		trim = smoothstep(0.002, 0.035, rgb.b - rgb.r);
	} else if (model == 2139 || model == 3267 || model == 4560 || model == 2048) {
		if (model == 2139) wood = band(x, 0.117, 0.365);
		if (model == 3267) wood = band(x, 0.07, 0.262);
		if (model == 4560) wood = band(x, 0.073, 0.195);
		if (model == 2048) wood = band(x, 0.154, 0.65);
		value = min(1.0, light * 1.32);
	} else if (model == 37) {
		wood = max(1.0 - step(0.145, x), band(x, 0.36, 0.763));
		trim = cool * band(x, 0.15, 0.32);
	} else if (model == 2493) {
		wood = smoothstep(0.32, 0.55, chroma / max(rgb.r, 0.01));
		trim = band(x, 0.094, 0.29) * smoothstep(0.42, 0.61, red);
	} else if (model == 15810) {
		wood = band(x, 0.2, 0.773);
		trim = cool * band(x, 0.05, 0.18);
	} else if (model == 5200) {
		wood = 1.0 - step(0.608, x);
		trim = band(x, 0.05, 0.21);
	} else if (model == 1485 || model == 1195) {
		wood = 1.0 - step(model == 1485 ? 0.715 : 0.68, x);
	} else if (model == 5776) {
		wood = 1.0;
	} else if (model == 2479 || model == 1386 || model == 2480) {
		wood = warm;
		if (model == 2479) wood *= step(0.32, x) * (1.0 - band(x, 0.69, 0.73));
		trim = model == 1386 ? band(x, 0.1, 0.28) * smoothstep(0.08, 0.24, chroma) : cool * band(x, 0.07, model == 2480 ? 0.365 : 0.29);
	} else if (model == 2491) {
		wood = warm * band(y, 0.4, 0.6);
		trim = band(x, 0.12, 0.31) * smoothstep(0.5, 0.73, red);
	} else if (model == 3190) {
		wood = band(x, 0.1, 0.68) * smoothstep(0.35, 0.53, red);
		keep = warm * (1.0 - wood);
	} else if (model == 1194 || model == 2489) {
		trim = model == 1194 ? band(x, 0.097, 0.28) : smoothstep(0.005, 0.055, rgb.g - rgb.r);
		keep = warm * (1.0 - trim) * (1.0 - step(0.31, x)) * 0.65;
	} else if (model == 1200) {
		wood = smoothstep(0.45, 0.68, red);
		value = min(1.0, light * 1.24);
	} else if (model == 2129 || model == 2217 || model == 6078) {
		float dx = abs(x - 0.512);
		if (model == 2129) {
			wood = 1.0 - smoothstep(0.306, 0.315, length((UV - vec2(0.497, 0.502)) * vec2(1.0, 0.97)));
		} else {
			wood = (1.0 - smoothstep(0.54, 0.64, red)) * smoothstep(0.06, 0.2, chroma);
			if (model == 2217) {
				float edge = min(0.34 - 0.092 * y, min(0.94*y + 0.056, 2.13 - 2.39*y));
				wood = band(y, 0.184, 0.855) * (1.0 - smoothstep(edge - 0.012, edge, dx));
			}
		}
	} else if (model == 2133) {
		wood = 0.0;
	} else if (model == 2410) {
		keep = 1.0 - smoothstep(0.46, 0.49, y);
		trim = band(y, 0.47, 0.555);
		wood = step(0.555, y);
	} else if (model == 5323) {
		keep = warm;
	} else if (model == 7507) {
		trim = 1.0;
		value = pow(light, 1.45);
	} else if (model == 3386) {
		trim = smoothstep(0.01, 0.05, rgb.g - rgb.b) * step(0.49, y);
		keep = 1.0 - trim;
		value = light * 0.83;
	} else if (model == 4496) {
		trim = 1.0;
		keep = 0.72 * (1.0 - smoothstep(0.57, 0.8, chroma / max(rgb.r, 0.01)));
	} else if (model == 11287) {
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
	COLOR.rgb = mix(mix(surface, shade(accent.rgb, value), trim), rgb, keep);
}
