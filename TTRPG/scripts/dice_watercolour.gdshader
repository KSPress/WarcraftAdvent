shader_type canvas_item;
render_mode unshaded;

uniform vec4 first_ink : source_color;
uniform vec4 second_ink : source_color;
uniform float direction;
uniform float progress : hint_range(0.0, 1.0);

float grain(vec2 point) {
	vec3 seed = fract(point.xyx * 0.1031);
	seed += dot(seed, seed.yzx + 33.33);
	return fract((seed.x + seed.y) * seed.z);
}

float noise_field(vec2 point) {
	vec2 cell = floor(point);
	vec2 blend = fract(point);
	blend = blend * blend * (3.0 - 2.0 * blend);
	return mix(
		mix(grain(cell), grain(cell + vec2(1.0, 0.0)), blend.x),
		mix(grain(cell + vec2(0.0, 1.0)), grain(cell + vec2(1.0)), blend.x),
		blend.y
	);
}

float paper_noise(vec2 point) {
	return noise_field(point) * 0.59
		+ noise_field(point * 2.07 + 18.31) * 0.27
		+ noise_field(point * 4.31 - 5.11) * 0.14;
}

// Pigment gathers along the moving wet edge and in the grain of the paper.
float wash(vec2 point, vec2 spread, float radius, float texture, float tooth) {
	float edge = radius - length(point / spread) + 0.30 * (texture - 0.5);
	float wet = smoothstep(-0.04, 0.04, edge);
	float pool = smoothstep(-0.02, 0.025, edge) * (1.0 - smoothstep(0.025, 0.12, edge));
	return wet * (0.27 + texture * 0.46 + tooth * 0.14) + pool * 0.28;
}

void fragment() {
	vec2 pixel = UV * 2.0 - 1.0;
	float fade = smoothstep(0.0, 0.12, progress) * (1.0 - smoothstep(0.60, 1.0, progress));
	float flow = 1.0 - pow(1.0 - progress, 2.1);
	float cs = cos(direction);
	float sn = sin(direction);
	vec2 point = mat2(vec2(cs, sn), vec2(-sn, cs)) * pixel;
	float fibers = noise_field(pixel * vec2(150.0, 228.0));
	float rock = paper_noise(point * 5.2);
	float tint = paper_noise(point * 8.5 + vec2(19.2, 7.6));
	vec2 warp = vec2(rock - 0.5, tint - 0.5) * (0.20 + flow * 0.12);
	vec2 wet = point + warp;

	float first = wash(wet - vec2(-0.12, 0.09) * flow, vec2(1.05, 0.79),
		0.15 + flow * 0.53, rock, fibers);
	float second = wash(wet - vec2(0.27, -0.12) * flow, vec2(0.84, 1.12),
		0.11 + flow * 0.42, tint, fibers);
	float bleed = smoothstep(0.28, 0.63, paper_noise(wet * 12.4 - 13.0));
	second *= mix(0.60, 1.0, bleed);
	first *= mix(0.73, 1.07, 1.0 - bleed);

	// A few broken flecks travel ahead of the wet edge with the same paper grain.
	vec2 cells = wet * 12.0;
	vec2 cell = floor(cells);
	float pick = grain(cell + 83.0);
	vec2 drop = fract(cells) - vec2(0.28 + pick * 0.45, 0.30 + grain(cell - 3.0) * 0.4);
	float speck = (1.0 - smoothstep(0.06, 0.20, length(drop * vec2(1.0, 1.25))))
		* step(0.78, pick) * smoothstep(0.34, 0.61, length(pixel))
		* (1.0 - smoothstep(0.16 + flow * 0.61, 0.24 + flow * 0.69, length(pixel)));
	first += speck * step(pick, 0.89) * 0.55;
	second += speck * step(0.89, pick) * 0.7;

	float mix_ink = second / max(0.001, first + second);
	vec3 pigment = mix(first_ink.rgb, second_ink.rgb, mix_ink);
	pigment *= 0.81 + fibers * 0.21;
	float opacity = min(0.96, first + second * (1.0 - first * 0.44)) * fade;
	COLOR = vec4(pigment, opacity * (1.0 - smoothstep(0.85, 0.99, length(pixel))));
}
