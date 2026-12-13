shader_type canvas_item;
// A mesa vira a sala do tesouro da Nobre: veludo vinho sob uma luz quente.
// As moedas são desenhadas por cima, em treasury.gd.

uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform vec2 area = vec2(1328.0, 768.0);
uniform vec2 origin = vec2(926.0, 322.0); // de onde o ouro se espalha
uniform float amount = 0.0;               // 0 = mesa, 1 = sala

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
	float t = TIME;

	float reach = amount * 1500.0;
	float edge = length(p - origin) + (fbm(p * 0.016) - 0.5) * 120.0;
	float shown = (1.0 - smoothstep(reach - 45.0, reach, edge)) * step(0.001, amount);

	// Veludo: trama fina e dobras largas.
	float fold = fbm(p * vec2(0.006, 0.010) + fbm(p * 0.004) * 2.5);
	vec3 color = mix(vec3(0.115, 0.018, 0.030), vec3(0.285, 0.055, 0.062), fold);
	color *= 0.88 + 0.24 * noise(p * 0.55);

	// Luz quente caindo no meio; o resto da sala fica na penumbra.
	float far = length((p - vec2(area.x * 0.5, area.y * 0.40)) * vec2(0.75, 1.10));
	color *= 0.50 + 0.62 * exp(-pow(far / 520.0, 2.0));
	color += vec3(0.10, 0.065, 0.015) * exp(-pow(far / 300.0, 2.0)) * (0.9 + 0.1 * noise(vec2(t * 5.0, 2.0)));

	// A borda que avança é de ouro derretido.
	vec3 wood = texture(screen, SCREEN_UV).rgb;
	float front = exp(-pow((edge - reach + 30.0) / 22.0, 2.0)) * (1.0 - step(1.0, amount));
	color = mix(color, wood + vec3(0.85, 0.62, 0.18), front);

	COLOR = vec4(color, shown);
}
