shader_type canvas_item;
// A mesa debaixo d'água: um rio visto de cima. A madeira aparece distorcida no fundo.

uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform vec2 area = vec2(1328.0, 768.0);
uniform vec2 origin = vec2(926.0, 322.0); // de onde a água se espalha
uniform float amount = 0.0;               // 0 = mesa seca, 1 = coberta
uniform vec4 drops[10];                   // x, y, idade (0 a 1), força

const vec3 DEEP = vec3(0.045, 0.125, 0.140);
const vec3 SHALLOW = vec3(0.130, 0.275, 0.270);
const vec3 GLINT = vec3(0.560, 0.720, 0.690);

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

// Altura da água: duas correntes que andam em velocidades diferentes, esticadas na horizontal.
float water(vec2 p, float t) {
	float big = noise(p * vec2(0.008, 0.020) + vec2(-t * 0.35, sin(p.x * 0.006 + t * 0.4) * 0.5));
	float mid = noise(p * vec2(0.019, 0.045) + vec2(-t * 0.80, t * 0.12));
	float fine = noise(p * vec2(0.050, 0.095) + vec2(-t * 1.30, -t * 0.25));
	return big * 0.55 + mid * 0.30 + fine * 0.15;
}

// Anéis das gotas que caíram.
float rings(vec2 p) {
	float sum = 0.0;
	for (int i = 0; i < 10; i++) {
		vec4 drop = drops[i];
		if (drop.w <= 0.0 || drop.z >= 1.0) {
			continue;
		}
		float d = length((p - drop.xy) * vec2(1.0, 1.25));
		float radius = drop.z * 95.0 * drop.w;
		float fade = (1.0 - drop.z) * (1.0 - drop.z);
		sum += (exp(-pow((d - radius) / 4.5, 2.0)) + 0.6 * exp(-pow((d - radius * 0.55) / 3.5, 2.0))) * fade * drop.w;
	}
	return sum;
}

void fragment() {
	vec2 p = UV * area;
	float t = TIME;
	float h = water(p, t);
	vec2 slope = vec2(water(p + vec2(6.0, 0.0), t) - h, water(p + vec2(0.0, 6.0), t) - h);
	float ring = rings(p);

	// A frente da água é irregular enquanto se espalha.
	float reach = amount * 1500.0;
	float edge = length(p - origin) + (noise(p * 0.025 + t * 0.5) - 0.5) * 90.0;
	float wet = (1.0 - smoothstep(reach - 40.0, reach, edge)) * step(0.001, amount);

	vec2 bend = slope * 0.16 + vec2(ring * 0.004);
	vec3 bottom = texture(screen, SCREEN_UV + bend * wet).rgb;
	vec3 body = mix(DEEP, SHALLOW, smoothstep(0.30, 0.72, h));
	vec3 color = mix(bottom * vec3(0.55, 0.85, 0.90), body, 0.66);

	// Reflexos: fios claros onde as cristas se encontram.
	float crest = 1.0 - abs(water(p * 1.35 + vec2(40.0, 90.0), t * 1.15) - 0.5) * 2.0;
	color += GLINT * pow(clamp(crest, 0.0, 1.0), 14.0) * 0.30 * smoothstep(0.40, 0.75, h);
	// Luz que atravessa e desenha no fundo.
	float caustic = abs(noise(p * 0.030 + vec2(t * 0.30, 0.0)) - noise(p * 0.030 + vec2(7.0, -t * 0.25)));
	color += GLINT * (1.0 - smoothstep(0.0, 0.07, caustic)) * 0.07;
	color += GLINT * ring * 0.85;

	// Espuma na beirada que avança.
	float foam = exp(-pow((edge - reach + 18.0) / 12.0, 2.0)) * (1.0 - step(1.0, amount));
	color = mix(color, GLINT, foam * 0.8);

	COLOR = vec4(color, wet);
}
