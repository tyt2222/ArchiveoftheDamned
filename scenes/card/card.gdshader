shader_type canvas_item;

// Carta com falsa perspectiva 3D, brilho foil, rasgo e queima.
uniform float tilt_x = 0.0;
uniform float tilt_y = 0.0;
uniform vec2 card_size = vec2(300.0, 420.0);
uniform float foil : hint_range(0.0, 1.0) = 0.0;
uniform float burn : hint_range(0.0, 1.0) = 0.0;
uniform float tear = 0.0; // quanto as duas metades estão afastadas
uniform float tear_cut = 0.0; // até onde a fenda já desceu (0 = carta inteira)
uniform float tear_slant = 0.5;
uniform float tear_seed = 0.0;
uniform float blur = 0.0; // 1 = lembrança ainda fora de foco
uniform float wear : hint_range(0.0, 1.0) = 0.0; // quanto da vida já se foi
uniform float wear_seed = 0.0;

const float GROW = 1.3;
const float DISTANCE = 900.0;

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
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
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

	// Carta machucada: rasgos que entram pelas laterais e papel amassado, até ela morrer.
	if (wear > 0.0) {
		float crumple = noise(uv * vec2(5.0, 7.0) + wear_seed) - noise(uv * vec2(5.0, 7.0) + wear_seed + vec2(0.12));
		color.rgb *= 1.0 + crumple * wear * 1.3;
		for (int i = 0; i < 3; i++) {
			if (float(i) >= wear * 4.0) {
				break;
			}
			float r = hash(vec2(wear_seed, float(i) + 1.0));
			float inward = i == 1 ? 1.0 - uv.x : uv.x; // o segundo vem pela direita
			float reach = (0.18 + wear * 0.36) * (0.8 + 0.4 * r);
			if (inward < reach) {
				float line = 0.24 + float(i) * 0.25 + inward * (r - 0.5) * 0.6 + (noise(vec2(inward * 24.0, wear_seed + float(i) * 7.0)) - 0.5) * 0.06;
				float away = abs(uv.y - line);
				float taper = 1.0 - inward / reach;
				float gap = taper * (0.014 + wear * 0.032);
				if (away < gap) {
					discard;
				}
				if (away < gap + 0.004 + taper * 0.012) {
					color.rgb = vec3(0.97, 0.93, 0.82);
				} else if (away < gap + 0.04) {
					color.rgb *= 0.72;
				}
			}
		}
	}

	if (burn > 0.0) {
		float grain = noise(uv * vec2(7.0, 10.0)) * 0.6 + noise(uv * vec2(23.0, 31.0)) * 0.25 + (1.0 - uv.y) * 0.15;
		float front = grain - burn * 1.15;
		if (front < 0.0) {
			discard;
		}
		color.rgb *= smoothstep(0.02, 0.22, front) * 0.85 + 0.15;
		float ember = 1.0 - smoothstep(0.0, 0.07, front);
		color.rgb = mix(color.rgb, mix(vec3(0.9, 0.2, 0.02), vec3(1.0, 0.85, 0.3), ember * ember), ember);
	}
	COLOR = color * tint;
}
