shader_type canvas_item;
// O que uma habilidade lança de uma carta até a outra: uma língua de fogo, tinta ou água,
// feita de ruído, que entorta o ar por onde passa e se desfaz no alvo.

uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform vec2 area = vec2(400.0, 400.0);
uniform vec2 from_at;
uniform vec2 to_at;
uniform float flight = 0.0;   // 0 a 1: a ponta indo até o alvo
uniform float burst = 0.0;    // 0 a 1: o estouro no alvo se desfazendo
uniform float age = 0.0;
uniform vec3 core : source_color;
uniform vec3 body : source_color;
uniform vec3 edge : source_color;
uniform float bend = 1.0;     // quanto o ar se deforma
uniform float weight = 1.0;   // grossura

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x),
			mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 17.0) * 0.30 + noise(p * 4.3 + 41.0) * 0.15;
}

void fragment() {
	vec2 p = UV * area;
	vec2 warp = vec2(fbm(p * 0.030 - vec2(age * 4.0, 0.0)), fbm(p * 0.030 + vec2(9.0, age * 4.5))) - 0.5;
	// Detalhe fino: é o que rasga as bordas em fiapos.
	vec2 fine = vec2(fbm(p * 0.085 + vec2(age * 2.0, -age * 7.0)), fbm(p * 0.085 + vec2(23.0 - age * 6.0, 0.0))) - 0.5;

	vec2 line = to_at - from_at;
	float len = max(length(line), 1.0);
	vec2 dir = line / len;
	vec2 rel = p + warp * 34.0 + fine * 16.0 - from_at;
	float s = dot(rel, dir) / len;
	float side = dot(rel, vec2(-dir.y, dir.x)) - sin(clamp(s, 0.0, 1.0) * 3.14159) * 30.0;

	// A língua: grossa na ponta, rasgando em fiapos na cauda. -1 é longe de tudo.
	float flame = -1.0;
	if (flight > 0.0 && burst < 0.6) {
		float head = flight * flight * (3.0 - 2.0 * flight);
		float tail = (head - s) / 0.65;           // 0 na ponta, 1 no fim da cauda
		float wide = mix(30.0, 5.0, clamp(tail, 0.0, 1.0)) * weight;
		float ahead = max(s - head, 0.0) * len;    // arredonda a ponta
		float d = length(vec2(side, ahead * 1.3));
		float streak = fbm(vec2(s * len * 0.026 - age * 9.0, side * 0.11));
		float shape = 1.0 - d / wide + (streak - 0.55) * 2.1;
		float keep = step(-0.05, s) * (1.0 - smoothstep(0.50, 1.0, tail)) * (1.0 - smoothstep(0.0, 0.6, burst));
		flame = mix(-1.0, max(shape, -1.0), keep);
	}

	// O estouro: labaredas que se abrem a partir do alvo e vão sendo comidas por dentro.
	vec2 hit = p - to_at;
	float r = length(hit);
	vec2 around = hit / max(r, 0.001);
	float blot = -1.0;
	float ripple = 0.0;
	if (burst > 0.0) {
		float grow = 1.0 - pow(1.0 - burst, 3.0);
		vec2 q = hit + warp * 60.0 + fine * 34.0;
		float radius = (34.0 + 68.0 * grow) * weight;
		// Ruído que escorre para fora, em vez de pontas iguais para todo lado.
		float smoke = fbm(q * 0.038 - around * age * 3.4);
		float wisps = fbm(q * 0.095 - around * age * 5.5 + 31.0);
		float shape = (1.0 - length(q) / radius) * 1.5 + 0.35 + (smoke - 0.52) * 2.2 + (wisps - 0.5) * 1.1 - burst * 1.1;
		float hollow = (1.0 - smoothstep(0.0, radius * 0.75, length(q))) * smoothstep(0.25, 0.8, burst);
		float keep = (1.0 - smoothstep(0.65, 1.0, burst)) * (1.0 - smoothstep(radius * 1.0, radius * 1.45, r));
		blot = mix(-1.0, max(shape - hollow, -1.0), keep);
		float front = 25.0 + 130.0 * grow;
		ripple = exp(-pow((r + warp.y * 30.0 - front) / 14.0, 2.0)) * (1.0 - burst);
	}

	float heat = clamp(max(flame, blot), 0.0, 1.4);
	vec3 color = mix(edge, body, smoothstep(0.10, 0.60, heat));
	color = mix(color, core, smoothstep(0.62, 1.30, heat));
	float cover = smoothstep(0.0, 0.55, heat);

	// O ar entortado: só rente à labareda e na onda do estouro.
	float haze = smoothstep(-0.65, 0.0, max(flame, blot)) * (1.0 - cover);
	vec2 shift = (warp * haze * 0.016 + around * ripple * 0.012) * bend;
	vec3 behind = texture(screen, SCREEN_UV - shift).rgb + body * (haze * 0.22 + ripple * 0.14);
	float bent = clamp(max(haze, ripple), 0.0, 1.0);

	COLOR = vec4(mix(behind, color, cover), max(cover, bent));
}
