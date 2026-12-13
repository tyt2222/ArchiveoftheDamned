shader_type canvas_item;

// Carta com falsa perspectiva 3D, brilho foil, rasgo e queima.
uniform float tilt_x = 0.0;
uniform float tilt_y = 0.0;
uniform vec2 card_size = vec2(300.0, 420.0);
uniform float foil : hint_range(0.0, 1.0) = 0.0;
uniform float burn : hint_range(0.0, 1.0) = 0.0;
uniform vec2 burn_origin = vec2(0.5, 1.05); // de onde o fogo começa a andar
uniform float burn_seed = 0.0;
uniform float tear = 0.0; // quanto as duas metades estão afastadas
uniform float tear_cut = 0.0; // até onde a fenda já desceu (0 = carta inteira)
uniform float tear_slant = 0.5;
uniform float tear_seed = 0.0;
uniform float blur = 0.0; // 1 = lembrança ainda fora de foco
uniform float forget = 0.0; // 1 = a tinta já se desfez e a carta virou papel em branco
uniform float gold = 0.0; // quanto da carta já virou ouro, de baixo para cima
uniform float jewel = 0.0; // 1 = há uma pedra cravada na carta
uniform vec3 jewel_tone : source_color = vec3(0.5, 0.1, 0.15);

const float GROW = 1.3;
const float DISTANCE = 900.0;

// Luz dinâmica: o cursor e as velas acendem o relevo da arte (a tinta fica afundada no papel).
global uniform vec2 light_mouse;
global uniform vec2 light_candle;
uniform vec3 local_light = vec3(0.0); // luz própria (x, y da tela; z > 0 liga): a lupa fica longe do cursor de verdade
uniform float relief = 1.0; // 0 desliga a luz dinâmica
uniform float thickness = 16.0; // espessura do maço de papel, em pixels da carta; 0 = carta chata

varying vec4 tint;

void vertex() {
	tint = COLOR;
	// Margem para os cantos que avançam quando a carta vira.
	VERTEX = (VERTEX - card_size * 0.5) * GROW + card_size * 0.5;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

// Onde a fenda passa em cada altura da carta: inclinada e serrilhada.
float tear_line(float y) {
	return 0.5 + (y - 0.5) * tear_slant + (noise(vec2(y * 7.0, tear_seed)) - 0.5) * 0.16 + (noise(vec2(y * 29.0, tear_seed + 3.0)) - 0.5) * 0.07;
}

void fragment() {
	// Lança um raio da câmera até o plano girado da carta.
	vec2 point = (UV - 0.5) * card_size * GROW;
	float cx = cos(tilt_x);
	float sx = sin(tilt_x);
	float cy = cos(tilt_y);
	float sy = sin(tilt_y);
	vec3 right = vec3(cy, 0.0, -sy);
	vec3 down = vec3(sy * sx, cx, cy * sx);
	vec3 normal = cross(right, down);
	vec3 eye = vec3(0.0, 0.0, -DISTANCE);
	vec3 ray = vec3(point, DISTANCE);
	vec3 hit = eye + ray * (-dot(eye, normal) / dot(ray, normal));
	vec2 uv = vec2(dot(hit, right), dot(hit, down)) / card_size + 0.5;
	// Rasgada, cada metade vai para um lado; mais em cima, onde o golpe entrou.
	if (tear_cut > 0.0) {
		float wide = tear * (1.0 - clamp(uv.y, 0.0, 1.0) * 0.65) * smoothstep(0.0, 0.15, tear_cut - uv.y);
		vec2 apart = vec2(28.0, 8.0) * wide / card_size;
		vec2 first = uv + apart;
		vec2 second = uv - apart;
		if (first.x < tear_line(first.y)) {
			uv = first;
		} else if (second.x >= tear_line(second.y)) {
			uv = second;
		} else {
			discard; // a fenda: aparece o que está embaixo
		}
	}
	bool side = false;
	vec3 side_color = vec3(0.0);
	bool inside = uv.x >= 0.0 && uv.x <= 1.0 && uv.y >= 0.0 && uv.y <= 1.0;
	// Espessura: o contorno da carta (inclusive a borda rasgada) é empurrado para dentro, em fatias.
	// Se a face não está aqui mas uma fatia mais funda está, o raio entrou pela lateral do maço.
	if (thickness > 0.0 && tear_cut <= 0.0 && burn <= 0.0 && gold <= 0.0 && (!inside || texture(TEXTURE, uv).a < 0.5)) {
		for (int k = 1; k <= 10; k++) {
			float depth = float(k) / 10.0;
			float t_k = (thickness * depth - dot(eye, normal)) / dot(ray, normal);
			vec3 hit_k = eye + ray * t_k;
			vec2 uv_k = vec2(dot(hit_k, right), dot(hit_k, down)) / card_size + 0.5;
			if (uv_k.x >= 0.0 && uv_k.x <= 1.0 && uv_k.y >= 0.0 && uv_k.y <= 1.0 && texture(TEXTURE, uv_k).a >= 0.5) {
				vec2 px = 2.0 / vec2(textureSize(TEXTURE, 0));
				// Para que lado a borda olha: de dentro do papel para fora.
				vec2 outward = -vec2(texture(TEXTURE, uv_k + vec2(px.x, 0.0)).a - texture(TEXTURE, uv_k - vec2(px.x, 0.0)).a, texture(TEXTURE, uv_k + vec2(0.0, px.y)).a - texture(TEXTURE, uv_k - vec2(0.0, px.y)).a);
				vec3 rim = texture(TEXTURE, clamp(uv_k + normalize(outward + 0.0001) * -px * 3.0, vec2(0.0), vec2(1.0))).rgb;
				float pages = 0.5 + 0.5 * sin(depth * 28.0 + noise(vec2(depth * 9.0, uv_k.x * 5.0 + uv_k.y * 5.0)) * 2.0);
				vec3 stack = mix(vec3(0.66, 0.58, 0.44), vec3(0.92, 0.86, 0.72), pages);
				vec3 edge_color = mix(rim * 0.8, stack, 0.5) * (1.0 - depth * 0.25);
				edge_color = mix(edge_color, jewel_tone * (0.55 + 0.45 * pages) + 0.05, jewel * 0.75);
				// A lateral que olha para a luz do cursor fica mais clara.
				vec2 to_light = normalize(light_mouse - SCREEN_UV * vec2(1280.0, 720.0) + 0.0001);
				float facing = 0.72 + 0.28 * dot(normalize(outward + 0.0001), to_light);
				side = true;
				side_color = edge_color * facing;
				uv = clamp(uv, 0.0, 1.0);
				break;
			}
		}
	}
	if (!inside && !side) {
		discard;
	}
	vec4 color = texture(TEXTURE, uv);
	// Fora de foco: média de pontos em espiral em volta de cada ponto.
	if (blur > 0.0) {
		vec4 sum = vec4(0.0);
		for (int i = 0; i < 32; i++) {
			float angle = float(i) * 2.39996;
			float reach = sqrt((float(i) + 0.5) / 32.0) * blur * 0.09;
			sum += texture(TEXTURE, uv + vec2(cos(angle), sin(angle) * 0.714) * reach);
		}
		color = sum / 32.0;
	}

	// Esquecida: a tinta borra, escorre e some de baixo para cima, deixando só o papel em branco.
	if (forget > 0.0) {
		float lum_f = dot(color.rgb, vec3(0.299, 0.587, 0.114));
		float sat_f = max(max(color.r, color.g), color.b) - min(min(color.r, color.g), color.b);
		float ink_f = clamp((1.0 - smoothstep(0.32, 0.64, lum_f)) + smoothstep(0.1, 0.4, sat_f), 0.0, 1.0);
		vec3 smear = vec3(0.0);
		for (int i = 0; i < 8; i++) {
			float a_f = float(i) * 0.7854;
			smear += texture(TEXTURE, uv + vec2(cos(a_f), sin(a_f) * 0.714 + 0.35) * 0.02 * forget).rgb;
		}
		smear /= 8.0;
		float spread = noise(uv * vec2(5.0, 7.0)) * 0.5 + noise(uv * vec2(19.0, 25.0)) * 0.22;
		float gone = smoothstep(0.0, 0.2, forget * 1.6 - spread - (1.0 - uv.y) * 0.25);
		vec3 paper_f = vec3(0.86, 0.78, 0.6) * (0.94 + 0.06 * noise(uv * vec2(90.0, 120.0)));
		vec3 bleed = mix(color.rgb, smear * 1.12, smoothstep(0.0, 0.35, forget));
		color.rgb = mix(color.rgb, mix(bleed, paper_f, gone), ink_f);
		color.rgb = mix(color.rgb, color.rgb * vec3(1.04, 1.0, 0.92) + 0.03, forget * 0.35);
	}

	// Virando ouro: o metal sobe pela carta com a borda derretida e incandescente.
	if (gold > 0.0) {
		float grain = noise(uv * vec2(6.0, 8.0)) * 0.22 + noise(uv * vec2(19.0, 27.0)) * 0.08;
		float level = (1.0 - uv.y) + grain - gold * 1.35;
		if (level < 0.0) {
			float ink = dot(color.rgb, vec3(0.299, 0.587, 0.114));
			// Relevo: o desenho da carta vira gravação no metal.
			float beside = dot(texture(TEXTURE, uv + vec2(0.0032, 0.0032)).rgb, vec3(0.299, 0.587, 0.114));
			float emboss = (ink - beside) * 0.65;
			float hammered = noise(uv * vec2(11.0, 15.0)) * 0.6 + noise(uv * vec2(34.0, 47.0)) * 0.4;
			float sheen = noise(vec2((uv.x + uv.y * 0.7) * 3.2 + tilt_x + tilt_y, 0.5));
			float tone = clamp(ink * 0.62 + sheen * 0.34 + hammered * 0.18 - 0.10, 0.0, 1.0);
			vec3 metal = mix(vec3(0.17, 0.085, 0.01), vec3(0.76, 0.52, 0.10), smoothstep(0.05, 0.55, tone));
			metal = mix(metal, vec3(1.0, 0.88, 0.48), smoothstep(0.58, 0.95, tone));
			metal += emboss;
			float sweep = fract(TIME * 0.22) * 2.6 - 0.5;
			metal += vec3(0.55, 0.48, 0.28) * exp(-pow((uv.x + uv.y * 0.6 - sweep) / 0.07, 2.0));
			color.rgb = metal;
		}
		float molten = exp(-pow(level / 0.045, 2.0)) * (1.0 - smoothstep(0.92, 1.0, gold));
		color.rgb = mix(color.rgb, vec3(1.0, 0.82, 0.30), molten);
	}

	// Pedra cravada: a borda vira lascas facetadas da cor dela e um brilho atravessa a carta.
	if (jewel > 0.0) {
		vec2 spot = uv * card_size;
		float edge = min(min(spot.x, card_size.x - spot.x), min(spot.y, card_size.y - spot.y));
		// A espessura é proporcional à carta, para a lupa mostrar o mesmo desenho.
		vec2 grid = uv * vec2(15.0, 21.0);
		grid.x += step(0.5, fract(grid.y * 0.5)) * 0.5;
		vec2 cell = floor(grid);
		vec2 local = fract(grid) - 0.5;
		float face = hash(cell + vec2(local.x > local.y ? 7.0 : 0.0, local.x > -local.y ? 13.0 : 0.0));
		vec3 bright = jewel_tone * 1.7 + 0.04;
		vec3 crystal = bright * (0.45 + face * 0.9);
		float glint = pow(max(sin(face * 40.0 + TIME * 2.2), 0.0), 24.0);
		crystal = mix(crystal, vec3(1.0), glint * 0.85);
		float rim = 1.0 - smoothstep(card_size.x * 0.065, card_size.x * 0.085, edge);
		float line = exp(-pow((edge - card_size.x * 0.09) / (card_size.x * 0.008), 2.0));
		float sweep = fract(TIME * 0.28) * 3.0 - 0.7;
		float shine = exp(-pow((uv.x + uv.y * 0.6 - sweep) / 0.1, 2.0));
		color.rgb = mix(color.rgb, color.rgb * (bright * 1.3 + 0.25), 0.22 * jewel);
		color.rgb = mix(color.rgb, crystal, rim * 0.95 * jewel);
		color.rgb = mix(color.rgb, bright, line * 0.8 * jewel);
		color.rgb += mix(bright, vec3(1.0), 0.45) * shine * 0.38 * jewel;
	}

	// Relevo: o brilho da arte vira altura, e a inclinação da carta gira as normais junto com ela.
	if (relief > 0.0) {
		vec2 texel = 1.0 / vec2(textureSize(TEXTURE, 0));
		float h_l = dot(texture(TEXTURE, uv - vec2(texel.x * 1.5, 0.0)).rgb, vec3(0.299, 0.587, 0.114));
		float h_r = dot(texture(TEXTURE, uv + vec2(texel.x * 1.5, 0.0)).rgb, vec3(0.299, 0.587, 0.114));
		float h_u = dot(texture(TEXTURE, uv - vec2(0.0, texel.y * 1.5)).rgb, vec3(0.299, 0.587, 0.114));
		float h_d = dot(texture(TEXTURE, uv + vec2(0.0, texel.y * 1.5)).rgb, vec3(0.299, 0.587, 0.114));
		vec2 fibre = vec2(noise(uv * vec2(180.0, 250.0)), noise(uv * vec2(180.0, 250.0) + 17.0)) - 0.5;
		vec3 bump = normalize(-normal + right * ((h_l - h_r) * 3.0 + fibre.x * 0.25) + down * ((h_u - h_d) * 3.0 + fibre.y * 0.25));
		vec2 here = SCREEN_UV * vec2(1280.0, 720.0);
		vec3 gain = vec3(0.0);
		// O cursor: uma luz branca fria, perto da mesa.
		vec3 to_mouse = vec3((local_light.z > 0.0 ? local_light.xy : light_mouse) - here, -95.0);
		float near_m = 1.0 / (1.0 + pow(length(to_mouse.xy) / 170.0, 2.0));
		vec3 lm = normalize(to_mouse);
		float diff_m = max(dot(bump, -lm * vec3(-1.0, -1.0, 1.0)), 0.0);
		gain += vec3(0.95, 0.97, 1.0) * (diff_m * 0.3 + pow(max(dot(reflect(lm, bump), vec3(0.0, 0.0, 1.0)), 0.0), 22.0) * (0.2 + 0.7 * jewel)) * near_m * 0.8;
		// As velas: calor alaranjado que tremula.
		vec3 to_candle = vec3(light_candle - here, -110.0);
		float flame = 0.85 + 0.15 * sin(TIME * 9.0 + sin(TIME * 23.0) * 2.0);
		float near_c = flame / (1.0 + pow(length(to_candle.xy) / 300.0, 2.0));
		vec3 lc = normalize(to_candle);
		float diff_c = max(dot(bump, -lc * vec3(-1.0, -1.0, 1.0)), 0.0);
		gain += vec3(1.0, 0.68, 0.38) * diff_c * 0.55 * near_c;
		// Sem luz por perto, a carta fica um pouco mais baixa; com ela, o relevo aparece sem clarear o papel.
		color.rgb = color.rgb * (0.9 + gain * 0.7 * relief) + gain * 0.05 * relief * color.a;
	}

	// A face que se afasta da luz escurece um pouco.
	color.rgb *= 1.0 - tilt_y * 0.25 + tilt_x * 0.2;

	float band = uv.x + uv.y * 0.6 + (tilt_x + tilt_y) * 2.0 + TIME * 0.12;
	vec3 rainbow = 0.5 + 0.5 * cos(6.2831 * (band + vec3(0.0, 0.33, 0.67)));
	color.rgb += rainbow * pow(0.5 + 0.5 * sin(band * 9.0), 5.0) * foil;

	// A borda rasgada mostra a fibra clara do papel, com uma sombra logo atrás.
	if (tear_cut > 0.0 && uv.y < tear_cut) {
		float away = abs(uv.x - tear_line(uv.y)) * card_size.x;
		float fibre = 4.0 + noise(uv * vec2(70.0, 100.0)) * 13.0;
		float shown = clamp(tear * 2.5, 0.35, 1.0);
		if (away < fibre) {
			color.rgb = mix(color.rgb, vec3(0.97, 0.93, 0.82), shown);
		} else {
			color.rgb *= 1.0 - (1.0 - smoothstep(fibre, fibre + 14.0, away)) * 0.45 * shown;
		}
	}

	// Queima: uma frente de fogo anda a partir de um ponto, de forma irregular. Atrás dela o
	// papel vira cinza e some; na frente fica uma faixa carbonizada com brasa viva no limite.
	if (burn > 0.0) {
		vec2 seed = vec2(burn_seed, burn_seed * 0.7);
		float wobble = noise(uv * vec2(3.0, 4.0) + seed) * 0.62 + noise(uv * vec2(8.0, 10.0) + seed) * 0.3 + noise(uv * vec2(19.0, 24.0) + seed) * 0.08;
		float reach = length((uv - burn_origin) * vec2(0.8, 1.0)) + (wobble - 0.5) * 0.5;
		float field = burn * 1.75 - reach; // > 0: já queimou
		float dist = -field; // distância até o fogo, na frente dele
		if (field > 0.0) {
			// O que sobrou de brasa onde o papel acabou de sumir.
			float afterglow = (1.0 - smoothstep(0.0, 0.1, field)) * (0.5 + 0.5 * noise(uv * vec2(60.0, 80.0) + TIME * 3.0));
			if (afterglow < 0.12) {
				discard;
			}
			color = vec4(mix(vec3(0.55, 0.08, 0.01), vec3(1.0, 0.55, 0.12), afterglow), afterglow * 0.85);
		} else {
			float char_band = 1.0 - smoothstep(0.0, 0.16, dist);
			float flicker = 0.7 + 0.3 * noise(uv * vec2(55.0, 70.0) + vec2(0.0, TIME * 6.0));
			// Escurece e amarela antes de pegar fogo.
			color.rgb = mix(color.rgb, color.rgb * vec3(0.55, 0.38, 0.22), smoothstep(0.34, 0.1, dist));
			color.rgb = mix(color.rgb, vec3(0.05, 0.03, 0.02), smoothstep(0.12, 0.035, dist));
			// Brasas escondidas na faixa preta.
			float hot = smoothstep(0.64, 0.8, noise(uv * vec2(38.0, 52.0) + seed + TIME * 0.6)) * smoothstep(0.13, 0.03, dist);
			color.rgb += vec3(1.0, 0.4, 0.05) * hot * flicker * 1.2;
			// A linha de fogo.
			float line = smoothstep(0.045, 0.0, dist);
			vec3 flame = mix(vec3(0.95, 0.24, 0.03), vec3(1.0, 0.88, 0.4), smoothstep(0.02, 0.0, dist));
			color.rgb = mix(color.rgb, flame * (0.85 + 0.35 * flicker), line);
			color.rgb += vec3(0.5, 0.17, 0.02) * char_band * 0.25 * flicker;
		}
	}
	COLOR = color * tint;
	if (side) {
		COLOR = vec4(side_color, 1.0) * tint;
	}
}
