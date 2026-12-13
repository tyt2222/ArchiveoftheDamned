shader_type canvas_item;
// Um risco de giz seco: borda comida, falhas onde os fios não encostam e o grão da mesa.

uniform vec4 ink : source_color;
uniform float length_px = 100.0;
uniform float width_px = 16.0;
uniform float drawn = 1.0;   // até onde o risco já foi feito
uniform float seed = 0.0;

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

void fragment() {
	vec2 p = vec2(UV.x * length_px + seed, UV.y * width_px);
	float edge = abs(UV.y - 0.5) * 2.0;
	float ragged = edge + (noise(p * 0.19) - 0.5) * 0.65 + (noise(p * 0.55) - 0.5) * 0.35;
	float body = 1.0 - smoothstep(0.68, 0.92, ragged);
	// Os fios: riscas compridas no sentido do traço.
	float bristle = noise(vec2(p.x * 0.035, p.y * 0.75 + seed));
	body *= mix(0.35, 1.0, smoothstep(0.22, 0.52, bristle + (1.0 - edge) * 0.22));
	// O grão: pontinhos onde o giz não pegou.
	body *= mix(0.45, 1.0, smoothstep(0.16, 0.42, noise(p * 0.85 + 7.0)));
	body *= 1.0 - smoothstep(drawn - 0.02, drawn, UV.x);
	COLOR = vec4(ink.rgb * (0.88 + noise(p * 0.3 + 3.0) * 0.24), ink.a * body);
}
