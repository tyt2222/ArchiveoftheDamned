shader_type canvas_item;
// Uma pedra lapidada vista de cima: mesa no meio, duas voltas de facetas que pegam a luz
// de jeitos diferentes, a cor vazando para a madeira e a sombra embaixo.

uniform vec3 tone : source_color;
uniform float sides = 8.0;
uniform vec2 stretch = vec2(1.0, 1.0);
uniform float drop = 0.0;  // 1 = formato de gota
uniform float seed = 0.0;
uniform float glow = 0.0;  // o mouse em cima
uniform float body = 1.0;  // 0 = só a sombra e o reflexo; a pedra vem em 3D por cima

const float MARGIN = 1.7;  // sobra em volta para a sombra e o reflexo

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

// 1.0 é a borda da pedra.
float outline(vec2 p) {
	vec2 q = p / stretch;
	q.x *= 1.0 + drop * max(-q.y, 0.0) * 1.3;
	float step_angle = 6.28318 / sides;
	float a = atan(q.y, q.x);
	float local = a - (floor(a / step_angle) + 0.5) * step_angle;
	return length(q) * cos(local) / cos(step_angle * 0.5);
}

// Quanta luz uma faceta devolve: depende de para onde ela aponta, e treme um pouco.
float facet(float angle, float id, float t) {
	vec2 facing = vec2(cos(angle), sin(angle));
	float lit = dot(facing, vec2(-0.55, -0.83)) * 0.32 + 0.45;
	return lit + (hash(vec2(id, seed)) - 0.5) * 0.40 + sin(t * 0.7 + hash(vec2(seed, id)) * 6.28) * 0.03;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * MARGIN;
	float t = TIME;
	float d = outline(p);
	float step_angle = 6.28318 / sides;
	float a = atan(p.y / stretch.y, p.x / stretch.x);

	// Sombra deslocada e, dentro dela, a luz colorida que atravessa a pedra.
	float shadow = 1.0 - smoothstep(0.75, 1.25, outline(p - vec2(0.16, 0.24)));
	float caustic = exp(-dot(p - vec2(0.42, 0.66), p - vec2(0.42, 0.66)) * 7.0);
	float halo = exp(-max(d - 1.0, 0.0) * 5.0) * glow * 0.30;
	vec4 under = vec4(0.02, 0.0, 0.0, shadow * 0.6);
	under = mix(under, vec4(tone * 0.8, 1.0), clamp(caustic * 0.20, 0.0, 1.0));
	under = mix(under, vec4(mix(tone, vec3(1.0), 0.35), max(under.a, 0.8)), clamp(halo, 0.0, 1.0) * step(1.0, d));

	float ring = d > 0.78 ? 2.0 : (d > 0.52 ? 1.0 : 0.0);
	float index;
	float mid;
	if (ring == 2.0) {          // a volta de fora: facetas estreitas
		index = floor(a / (step_angle * 0.5));
		mid = (index + 0.5) * step_angle * 0.5;
	} else if (ring == 1.0) {   // a do meio, desencontrada
		index = floor(a / step_angle + 0.5);
		mid = index * step_angle;
	} else {                    // dentro da mesa aparece o fundo da pedra
		float turned = a + 1.3 * step_angle + d * 0.8;
		index = floor(turned / step_angle);
		mid = (index + 0.5) * step_angle + 3.14159;
	}
	float light = facet(mid, index + ring * 37.0, t);
	if (ring == 0.0) {
		light = light * 0.65 + 0.22 - p.y * 0.16;
	}
	light += (noise(p * 9.0 + seed) - 0.5) * 0.12;

	vec3 color = mix(tone * 0.28, tone, smoothstep(0.05, 0.65, light));
	color = mix(color, mix(tone, vec3(0.92, 0.86, 0.74), 0.38), smoothstep(0.68, 1.05, light));
	// Pedra antiga: turva por dentro e riscada pelo uso.
	float cloud = noise(p * 3.2 + seed * 11.0) * 0.65 + noise(p * 7.5 + seed) * 0.35;
	color *= 0.74 + 0.42 * cloud;
	color = mix(color, vec3(0.80, 0.74, 0.62), smoothstep(0.80, 0.92, noise(vec2(p.x * 3.0 + p.y * 2.0, p.y * 26.0) + seed * 5.0)) * 0.16);
	// As arestas entre as facetas pegam um fio de luz.
	float edge = exp(-pow((d - 0.52) / 0.018, 2.0)) + exp(-pow((d - 0.78) / 0.018, 2.0)) * 0.7;
	color += mix(tone, vec3(0.92, 0.86, 0.74), 0.5) * edge * 0.11;
	color = mix(color, tone * 0.20, smoothstep(0.90, 1.0, d));
	// Um único reflexo pequeno e parado, de onde vem a luz.
	color += vec3(0.30, 0.27, 0.20) * exp(-dot(p - vec2(-0.30, -0.38), p - vec2(-0.30, -0.38)) * 28.0);
	color *= 1.0 + glow * 0.16;

	float inside = 1.0 - smoothstep(0.97, 1.01, d);
	COLOR = mix(under, vec4(color, 1.0), inside * body);
}
