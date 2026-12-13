shader_type spatial;
render_mode unshaded, cull_disabled;

// Uma pedra lapidada sem depender das luzes da cena: cada faceta devolve um pouco da luz
// de dentro, as que pegam a luz de cima brilham, e a borda clareia de lado.
uniform vec3 tone : source_color;
uniform float seed = 0.0;
uniform float glow = 0.0;

varying vec3 facing_local;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

void vertex() {
	facing_local = NORMAL;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	vec3 key = normalize(vec3(-0.45, 0.75, 0.55)); // a luz vem de cima e da esquerda
	float id = hash(floor(facing_local * 6.0 + 0.5) + seed);
	float lit = clamp(dot(n, key) * 0.5 + 0.5, 0.0, 1.0);
	// A luz que entra e volta por dentro: cada faceta com seu tom, mudando devagar.
	float inner = 0.12 + 0.88 * id * id;
	// O fundo da pedra visto através dela: um mosaico de facetas que muda ao girar.
	vec3 through = refract(-v, n, 0.62);
	float deep = hash(floor(through * 4.0 + 0.5) + seed * 3.0);
	inner = mix(inner, deep, 0.55);
	inner *= 0.85 + 0.15 * sin(TIME * 0.9 + id * 6.28);
	vec3 color = tone * mix(0.1, 2.5, inner * inner * mix(0.4, 1.0, lit));
	float side = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 2.5);
	color = mix(color, tone * 1.8, side * 0.3);
	vec3 bounce = reflect(-v, n);
	float spark = pow(max(dot(bounce, key), 0.0), 36.0);
	color += vec3(1.0, 0.96, 0.88) * spark * 0.75;
	color += mix(tone, vec3(1.0), 0.4) * glow * 0.22;
	ALBEDO = color;
}
