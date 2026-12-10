shader_type canvas_item;

// Carta com falsa perspectiva 3D, brilho foil e queima.
uniform float tilt_x = 0.0;
uniform float tilt_y = 0.0;
uniform vec2 card_size = vec2(300.0, 420.0);
uniform float foil : hint_range(0.0, 1.0) = 0.0;
uniform float burn : hint_range(0.0, 1.0) = 0.0;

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
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		discard;
	}
	vec4 color = texture(TEXTURE, uv);

	// A face que se afasta da luz escurece um pouco.
	color.rgb *= 1.0 - tilt_y * 0.25 + tilt_x * 0.2;

	float band = uv.x + uv.y * 0.6 + (tilt_x + tilt_y) * 2.0 + TIME * 0.12;
	vec3 rainbow = 0.5 + 0.5 * cos(6.2831 * (band + vec3(0.0, 0.33, 0.67)));
	color.rgb += rainbow * pow(0.5 + 0.5 * sin(band * 9.0), 5.0) * foil;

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
