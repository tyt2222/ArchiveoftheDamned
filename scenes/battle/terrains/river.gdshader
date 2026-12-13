shader_type canvas_item;
// A mesa debaixo d'água. A água é um relevo: as correntes e as gotas mudam a altura da
// superfície, e é a inclinação dela que entorta a madeira no fundo e pega a luz.

uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform vec2 area = vec2(1328.0, 768.0);
uniform vec2 origin = vec2(926.0, 322.0); // de onde a água se espalha
uniform float amount = 0.0;               // 0 = mesa seca, 1 = coberta
uniform vec4 drops[10];                   // x, y, idade em segundos, força

const vec3 DEEP = vec3(0.040, 0.130, 0.150);
const vec3 SHALLOW = vec3(0.130, 0.290, 0.285);
const vec3 SKY = vec3(0.420, 0.580, 0.600);   // o que a água reflete
const vec3 CANDLE = vec3(1.000, 0.780, 0.480); // as velas ficam à esquerda
const vec3 FLAME_DIR = vec3(-0.62, 0.22, 0.75);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x),
			mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

// Altura das correntes, em pixels.
float current(vec2 p, float t) {
	vec2 warp = vec2(noise(p * 0.007 + t * 0.10), noise(p * 0.007 + vec2(31.0, -t * 0.12))) * 38.0;
	vec2 q = p + warp;
	float big = noise(q * vec2(0.009, 0.019) + vec2(-t * 0.35, t * 0.06));
	float mid = noise(mat2(vec2(0.94, 0.34), vec2(-0.34, 0.94)) * q * vec2(0.023, 0.040) + vec2(-t * 0.75, -t * 0.20));
	float fine = noise(mat2(vec2(0.87, -0.50), vec2(0.50, 0.87)) * q * 0.070 + vec2(-t * 0.90, t * 0.55));
	return big * 7.0 + mid * 3.2 + fine * 0.9;
}

// Altura das ondas que cada gota abre: um trem curto de cristas que anda e perde força.
float ripples(vec2 p) {
	float sum = 0.0;
	for (int i = 0; i < 10; i++) {
		float age = drops[i].z;
		float power = drops[i].w;
		if (power <= 0.0) {
			continue;
		}
		float d = length(p - drops[i].xy);
		float front = 8.0 + age * 85.0;
		float x = d - front;
		if (x > 14.0 || d > front + 14.0) {
			continue;
		}
		float train = sin(x * 0.36) * exp(-x * x / (x > 0.0 ? 40.0 : 700.0));
		float fade = exp(-age * 2.1) / (1.0 + front * 0.012);
		sum += train * fade * power * 6.5;
		// No ponto da queda a água afunda e volta num pingo erguido.
		sum -= cos(age * 17.0) * exp(-age * 6.0) * exp(-d * d / (45.0 * power)) * power * 7.0;
	}
	return sum;
}

float surface(vec2 p, float t) {
	return current(p, t) + ripples(p);
}

void fragment() {
	vec2 p = UV * area;
	float t = TIME;
	float h = surface(p, t);
	vec2 slope = vec2(surface(p + vec2(2.0, 0.0), t) - h, surface(p + vec2(0.0, 2.0), t) - h) * 0.5;
	vec3 normal = normalize(vec3(-slope * 1.5, 1.0));
	vec3 light = normalize(FLAME_DIR);

	// A frente da água é irregular enquanto se espalha.
	float reach = amount * 1500.0;
	float edge = length(p - origin) + (noise(p * 0.025 + t * 0.5) - 0.5) * 90.0;
	float wet = (1.0 - smoothstep(reach - 40.0, reach, edge)) * step(0.001, amount);

	// Refração: o fundo aparece deslocado conforme a inclinação.
	vec3 bottom = texture(screen, SCREEN_UV + normal.xy * 0.030 * wet).rgb;
	float depth = noise(p * 0.005 + vec2(-t * 0.08, 3.0));
	vec3 body = mix(DEEP, SHALLOW, depth);
	vec3 color = mix(bottom * vec3(0.52, 0.82, 0.88), body, 0.60);

	// A face virada para a vela clareia, a outra escurece.
	float facing = dot(normal, light) - light.z;
	color *= 1.0 + clamp(facing, -0.45, 0.6) * 1.5;
	// Reflexo do ambiente: aparece mais onde a água está inclinada.
	float tilt = 1.0 - normal.z;
	color = mix(color, SKY, clamp(tilt * 4.5 * smoothstep(-0.2, 0.4, -normal.y), 0.0, 0.60));
	// Brilho da chama nas cristas.
	vec3 halfway = normalize(light + vec3(0.0, 0.0, 1.0));
	float shine = pow(max(dot(normal, halfway), 0.0), 90.0);
	float near = 1.0 - smoothstep(100.0, 1100.0, distance(p, vec2(60.0, 470.0)));
	color += CANDLE * shine * (0.10 + near * 0.55);

	// Espuma na beirada que avança.
	float foam = exp(-pow((edge - reach + 18.0) / 12.0, 2.0)) * (1.0 - step(1.0, amount));
	color = mix(color, SKY * 1.5, foam * 0.8);

	COLOR = vec4(color, wet);
}
