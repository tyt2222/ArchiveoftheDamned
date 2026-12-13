shader_type canvas_item;
// A mesa vira o chão de um porão: lajes de pedra com relevo, umidade, escuro em volta
// e um lampião balançando por cima.

uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform vec2 area = vec2(1328.0, 768.0);
uniform vec2 origin = vec2(926.0, 322.0); // de onde o porão se fecha
uniform float amount = 0.0;               // 0 = mesa, 1 = porão
uniform vec2 lamp = vec2(664.0, 330.0);   // onde a luz do lampião bate no chão

const vec2 SLAB = vec2(158.0, 112.0);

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

// Altura da pedra: cada laje é abaulada nas bordas, áspera, e separada por uma fresta.
float stone(vec2 p, out float id, out float joint) {
	vec2 q = p + (vec2(noise(p * 0.035), noise(p * 0.035 + 13.0)) - 0.5) * 13.0;
	float row = floor(q.y / SLAB.y);
	float x = q.x + hash(vec2(row, 3.0)) * SLAB.x;
	vec2 cell = vec2(floor(x / SLAB.x), row);
	vec2 inside = vec2(fract(x / SLAB.x), fract(q.y / SLAB.y)) * SLAB;
	vec2 border = min(inside, SLAB - inside);
	float edge = min(border.x, border.y) - noise(p * 0.12) * 3.0;
	id = hash(cell);
	joint = 1.0 - smoothstep(1.0, 4.5, edge);
	return smoothstep(0.0, 17.0, edge) * 7.0 + fbm(p * 0.045 + id * 40.0) * 5.0 + noise(p * 0.30) * 0.9;
}

// Uma teia num canto: fios que saem da quina e arcos frouxos entre eles.
float web(vec2 p, vec2 corner, float reach_px) {
	vec2 d = abs(p - corner);
	float r = length(d);
	if (r > reach_px) {
		return 0.0;
	}
	float a = atan(d.y, d.x) / 1.5708 * 6.0;
	float spoke = 1.0 - smoothstep(0.0, 1.3, abs(fract(a + 0.5) - 0.5) * r * 0.262);
	float sag = sin(fract(a) * 3.14159) * 7.0;
	float ring = 1.0 - smoothstep(0.0, 1.2, abs(fract((r + sag) / 27.0) - 0.5) * 27.0);
	float torn = smoothstep(0.25, 0.55, noise(p * 0.045));
	return max(spoke, ring * torn) * (1.0 - r / reach_px);
}

void fragment() {
	vec2 p = UV * area;
	float t = TIME;

	float reach = amount * 1500.0;
	float edge = length(p - origin) + (fbm(p * 0.016) - 0.5) * 120.0;
	float closed = (1.0 - smoothstep(reach - 45.0, reach, edge)) * step(0.001, amount);

	float id;
	float joint;
	float other_id;
	float other_joint;
	float h = stone(p, id, joint);
	vec2 slope = vec2(stone(p + vec2(2.0, 0.0), other_id, other_joint) - h,
			stone(p + vec2(0.0, 2.0), other_id, other_joint) - h) * 0.5;
	vec3 normal = normalize(vec3(-slope, 1.0));

	vec3 rock = mix(vec3(0.215, 0.205, 0.195), vec3(0.335, 0.315, 0.285), id);
	rock *= 0.75 + 0.50 * fbm(p * 0.022 + 7.0);
	float moss = smoothstep(0.58, 0.78, fbm(p * 0.012 + 29.0));
	rock = mix(rock, vec3(0.135, 0.175, 0.110), moss * 0.65);
	rock = mix(rock, vec3(0.050, 0.042, 0.035), joint);

	// A luz do lampião: amarela, vinda de um ponto acima do chão.
	vec3 to_lamp = normalize(vec3(lamp - p, 190.0));
	float diffuse = max(dot(normal, to_lamp), 0.0);
	float far = length((p - lamp) * vec2(0.85, 1.15));
	float pool = exp(-pow(far / 390.0, 2.0));
	float flicker = 0.93 + 0.07 * noise(vec2(t * 8.0, 1.0));
	vec3 color = rock * (vec3(0.16, 0.19, 0.25) + vec3(1.45, 1.05, 0.62) * diffuse * pool * flicker);

	// Poças: a pedra molhada reflete o lampião.
	float wet = smoothstep(0.62, 0.72, fbm(p * 0.009 + 53.0)) * (1.0 - joint);
	vec3 halfway = normalize(to_lamp + vec3(0.0, 0.0, 1.0));
	float shine = pow(max(dot(mix(normal, vec3(0.0, 0.0, 1.0), wet), halfway), 0.0), 70.0);
	color = mix(color, color * 0.60, wet);
	color += vec3(1.0, 0.78, 0.45) * shine * (0.05 + wet * 0.45) * flicker;

	// Teias nos cantos.
	float silk = max(web(p, vec2(24.0, 24.0), 250.0), web(p, vec2(area.x - 24.0, 24.0), 340.0));
	silk = max(silk, web(p, vec2(area.x - 24.0, area.y - 24.0), 220.0));
	color = mix(color, vec3(0.80, 0.78, 0.72), clamp(silk * 1.25, 0.0, 0.80));

	// A mesa some no escuro antes de virar pedra.
	vec3 wood = texture(screen, SCREEN_UV).rgb;
	float shadow = exp(-pow((edge - reach + 30.0) / 34.0, 2.0)) * (1.0 - step(1.0, amount));
	color = mix(color, wood * 0.08, shadow);

	COLOR = vec4(color, closed);
}
