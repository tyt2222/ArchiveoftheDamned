shader_type canvas_item;

// Chama de vela: gota que balança e tremula. A base fica no pavio (UV.y = 0.8).
uniform float seed = 0.0;
uniform float power = 1.0;
uniform float blue = 0.0;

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

void fragment() {
	float t = TIME + seed * 7.31;
	// 0 no pavio, 1 na ponta.
	float h = (0.8 - UV.y) / (0.7 * power * (0.92 + 0.16 * noise(vec2(t * 4.0, seed))));
	float sway = (noise(vec2(t * 2.3, seed)) - 0.5) * 0.28 + (noise(vec2(UV.y * 7.0, t * 6.0)) - 0.5) * 0.1;
	float x = UV.x - 0.5 - sway * clamp(h, 0.0, 1.0);
	float width = 0.23 * sqrt(clamp(h + 0.18, 0.0, 1.0)) * clamp(1.0 - h, 0.0, 1.0) * 1.35;
	float body = 1.0 - smoothstep(width * 0.55, width + 0.015, abs(x));
	body *= smoothstep(-0.18, 0.0, h) * (1.0 - smoothstep(0.85, 1.0, h));
	float core = (1.0 - smoothstep(0.0, width * 0.75 + 0.001, abs(x))) * (1.0 - smoothstep(0.1, 0.6, h));
	vec3 color = mix(vec3(1.0, 0.72, 0.18), vec3(0.88, 0.28, 0.05), smoothstep(0.2, 0.85, h));
	color = mix(color, vec3(1.0, 0.96, 0.78), core);
	// Um fio azulado bem na base.
	color = mix(color, vec3(0.35, 0.45, 0.9), (1.0 - smoothstep(-0.1, 0.12, h)) * 0.6);
	// Foco prestes a ser gasto: a chama inteira vira azul.
	vec3 cold = mix(vec3(0.25, 0.6, 1.0), vec3(0.1, 0.2, 0.85), smoothstep(0.2, 0.85, h));
	cold = mix(cold, vec3(0.85, 0.96, 1.0), core);
	color = mix(color, cold, blue);
	COLOR = vec4(color, body * 0.96);
}
