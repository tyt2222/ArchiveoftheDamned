shader_type canvas_item;
// A poeira que um golpe levanta do chão de pedra: abre a partir do ponto atingido,
// rasga em fiapos e assenta.

uniform float progress = 0.0;
uniform float seed = 0.0;
uniform vec3 tone : source_color = vec3(0.50, 0.42, 0.32);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float total = 0.0;
	float weight = 0.5;
	for (int i = 0; i < 4; i++) {
		total += noise(p) * weight;
		p = p * 2.03 + vec2(11.7, 5.3);
		weight *= 0.5;
	}
	return total;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float far = length(p * vec2(1.0, 1.12));
	vec2 out_way = p / max(length(p), 0.001);
	float grow = 1.0 - pow(1.0 - progress, 3.0);
	// O desenho é arrastado para fora junto com a nuvem.
	vec2 flow = p * 3.2 - out_way * grow * 1.3 + vec2(seed, seed * 1.7);
	float curl = fbm(flow * 1.4);
	float cloud = fbm(flow + vec2(curl, -curl) * 1.6);
	float front = mix(0.10, 0.78, grow);
	float edge = far + (cloud - 0.5) * 0.75;
	float body = smoothstep(front + 0.16, front - 0.14, edge);
	body *= smoothstep(front - 0.62, front - 0.05, edge) * 0.75 + 0.25 * (1.0 - grow);
	float strands = smoothstep(0.30, 0.68, cloud);
	float alpha = body * (0.2 + 0.8 * strands) * pow(1.0 - progress, 1.3) * 0.9;
	alpha *= smoothstep(1.0, 0.78, length(p)) * smoothstep(0.0, 0.08, progress);
	COLOR = vec4(tone * (0.75 + cloud * 0.6), clamp(alpha, 0.0, 1.0));
}
