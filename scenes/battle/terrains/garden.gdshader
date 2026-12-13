shader_type canvas_item;
// A mesa tomada pelo jardim: musgo com relevo sobre a madeira e folhas em camadas,
// mais cheias nas bordas para o meio continuar legível.

uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform vec2 area = vec2(1328.0, 768.0);
uniform vec2 origin = vec2(926.0, 322.0); // de onde o jardim cresce
uniform float amount = 0.0;               // 0 = mesa nua, 1 = tomada

const vec3 FLAME_DIR = vec3(-0.62, 0.22, 0.75); // as velas ficam à esquerda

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

float moss_height(vec2 p) {
	return fbm(p * 0.045) * 5.0 + noise(p * 0.22) * 1.6;
}

// Uma camada de folhas, uma por casa de uma grade. Devolve a cor e quanto cobre.
// `shade` é a sombra que a folha joga no que está embaixo.
vec4 leaves(vec2 p, float cell_size, float density, float seed, float t, out float shade) {
	vec2 grid = p / cell_size;
	vec2 base = floor(grid);
	vec4 result = vec4(0.0);
	shade = 0.0;
	if (density <= 0.0) { // no meio da mesa não há folhas: nem procura
		return result;
	}
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 cell = base + vec2(float(x), float(y));
			float pick = hash(cell + seed);
			if (pick > density) {
				continue;
			}
			vec2 center = cell + vec2(hash(cell + seed + 3.1), hash(cell + seed + 7.7));
			float turn = hash(cell + seed + 11.0) * 6.283 + sin(t * 0.9 + pick * 40.0) * 0.10;
			mat2 spin = mat2(vec2(cos(turn), -sin(turn)), vec2(sin(turn), cos(turn)));
			float size = 0.55 + hash(cell + seed + 23.0) * 0.30;
			vec2 q = spin * (grid - center) / size;
			// Folha: duas curvas que se encontram em ponta.
			float width = 0.46 * (1.0 - q.x * q.x);
			float inside = smoothstep(0.0, 0.06, width - abs(q.y)) * step(abs(q.x), 1.0);
			vec2 s = spin * (grid - center - vec2(0.16, 0.12)) / size;
			shade = max(shade, smoothstep(-0.12, 0.12, 0.46 * (1.0 - s.x * s.x) - abs(s.y)) * step(abs(s.x), 1.1));
			if (inside > 0.0) {
				vec3 green = mix(vec3(0.085, 0.165, 0.055), vec3(0.240, 0.330, 0.095), hash(cell + seed + 31.0));
				green *= 0.82 + 0.36 * smoothstep(-0.4, 0.4, q.y); // um lado dobrado pega mais luz
				green += vec3(0.09, 0.11, 0.03) * (1.0 - smoothstep(0.015, 0.06, abs(q.y))) * (1.0 - abs(q.x)); // nervura
				green *= 0.80 + 0.30 * smoothstep(-1.0, 0.8, q.x);
				result = vec4(mix(result.rgb, green, inside), max(result.a, inside));
			}
		}
	}
	return result;
}

void fragment() {
	vec2 p = UV * area;
	float t = TIME;

	float reach = amount * 1500.0;
	float edge = length(p - origin) + (fbm(p * 0.022) - 0.5) * 170.0;
	float grown = (1.0 - smoothstep(reach - 50.0, reach, edge)) * step(0.001, amount);

	vec3 wood = texture(screen, SCREEN_UV).rgb;
	vec3 color = wood * vec3(0.72, 0.86, 0.62);
	float rim = smoothstep(180.0, 640.0, length((p - area * 0.5) * vec2(0.82, 1.30)));

	// Musgo em manchas, com volume.
	float patch = smoothstep(0.50, 0.66, fbm(p * 0.0095 + 3.0) + rim * 0.22);
	float h = moss_height(p);
	vec2 slope = vec2(moss_height(p + vec2(2.0, 0.0)) - h, moss_height(p + vec2(0.0, 2.0)) - h) * 0.5;
	float lit = dot(normalize(vec3(-slope * 1.4, 1.0)), normalize(FLAME_DIR));
	vec3 moss = mix(vec3(0.070, 0.115, 0.030), vec3(0.215, 0.275, 0.070), noise(p * 0.11)) * (0.35 + lit * 0.95);
	color = mix(color, moss, patch * 0.93);

	// Folhas: uma camada miúda e outra graúda por cima.
	vec2 breeze = vec2(sin(t * 0.8 + p.y * 0.011), cos(t * 0.6 + p.x * 0.009)) * 2.2;
	float thick = smoothstep(0.38, 0.75, fbm(p * 0.013 + 21.0));
	float low_shade;
	vec4 low = leaves(p + breeze * 0.5, 24.0, rim * (0.35 + thick * 0.75), 5.0, t, low_shade);
	color *= 1.0 - low_shade * 0.40;
	color = mix(color, low.rgb * 0.82, low.a);
	float high_shade;
	vec4 high = leaves(p + breeze, 40.0, smoothstep(0.35, 1.0, rim) * (0.25 + thick * 0.70), 61.0, t, high_shade);
	color *= 1.0 - high_shade * 0.45;
	color = mix(color, high.rgb, high.a);

	// Sol filtrado pelas copas, passando devagar.
	float sun = smoothstep(0.52, 0.80, fbm(p * 0.0075 + vec2(t * 0.055, t * 0.025)));
	color += vec3(0.20, 0.17, 0.06) * sun * (0.35 + color.g * 1.4);

	// O broto novo, na frente que avança, é mais claro.
	float sprout = exp(-pow((edge - reach + 22.0) / 16.0, 2.0)) * (1.0 - step(1.0, amount));
	color = mix(color, vec3(0.42, 0.56, 0.16), sprout * 0.75);

	COLOR = vec4(color, grown);
}
