shader_type canvas_item;
render_mode blend_add;
// O que as cartas exclusivas dos rivais fazem em cima da própria carta. Tudo é desenhado aqui, sem imagem:
// cada `mode` é uma habilidade, `t` vai de 0 a 1 durante o efeito.

uniform int mode = 0;
uniform float t = 0.0;
uniform float seed = 0.0;
uniform vec2 card_uv_size = vec2(0.66, 0.66); // o miolo ocupado pela carta dentro do retângulo do efeito

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	return noise(p) * 0.6 + noise(p * 2.3 + 11.0) * 0.28 + noise(p * 5.1 + 29.0) * 0.12;
}

// 0 fora da carta, 1 dentro, com borda macia.
float inside(vec2 p) {
	vec2 d = abs(p) - card_uv_size * 0.5;
	float out_d = length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
	return 1.0 - smoothstep(-0.02, 0.03, out_d);
}

void fragment() {
	vec2 p = UV - 0.5;
	float r = length(p);
	float ang = atan(p.y, p.x);
	float body = inside(p);
	float life = sin(t * 3.14159); // sobe e desce
	vec3 col = vec3(0.0);
	float a = 0.0;

	if (mode == 0) {
		// Giro: anéis e riscos de vento girando em volta da carta.
		float streak = smoothstep(0.55, 0.95, sin(ang * 8.0 - t * 40.0 + r * 6.0) * 0.5 + 0.5);
		float ring = smoothstep(0.03, 0.0, abs(r - (0.18 + t * 0.30)));
		a = (streak * smoothstep(0.1, 0.45, r) * smoothstep(0.62, 0.3, r) + ring) * life;
		col = vec3(1.0, 0.82, 0.32);
	} else if (mode == 1) {
		// Marca: um selo vermelho com um círculo e riscos aparece e se crava na carta.
		float rr = 0.24 * (1.4 - 0.4 * smoothstep(0.0, 0.35, t));
		float circle = smoothstep(0.012, 0.0, abs(r - rr)) + smoothstep(0.008, 0.0, abs(r - rr * 0.7));
		float ticks = step(0.5, fract(ang * 1.5915 * 3.0 + t * 0.5)) * smoothstep(0.02, 0.0, abs(r - rr * 0.85));
		float cross = smoothstep(0.012, 0.0, abs(p.x)) * step(r, rr) + smoothstep(0.012, 0.0, abs(p.y)) * step(r, rr);
		a = (circle + ticks + cross * 0.7) * smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.75, 1.0, t)) * 1.3;
		col = vec3(1.0, 0.15, 0.1);
	} else {
		// Munição: um brilho de latão corta a carta na diagonal.
		float d = (p.x + p.y) * 0.7071;
		float x = mix(-0.6, 0.6, t);
		float line = smoothstep(0.04, 0.0, abs(d - x));
		a = (line * 1.5 + smoothstep(0.2, 0.0, abs(d - x)) * 0.35) * life * body;
		col = vec3(1.0, 0.78, 0.3);
	}
	COLOR = vec4(col * a, a);
}
