shader_type spatial;

// A carta dentro do baú. Ela pode queimar, com a mesma frente de fogo da carta da mesa.
uniform sampler2D face : source_color, filter_linear_mipmap;
uniform float burn : hint_range(0.0, 1.0) = 0.0;
uniform vec2 burn_origin = vec2(0.5, 1.05);
uniform float burn_seed = 0.0;
uniform float glow : hint_range(0.0, 1.0) = 0.0;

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
	vec4 color = texture(face, UV);
	if (color.a < 0.05) {
		discard;
	}
	vec3 emit = color.rgb * (0.06 + 0.3 * glow);
	if (burn > 0.0) {
		vec2 seed = vec2(burn_seed, burn_seed * 0.7);
		float wobble = noise(UV * vec2(3.0, 4.0) + seed) * 0.62 + noise(UV * vec2(8.0, 10.0) + seed) * 0.3 + noise(UV * vec2(19.0, 24.0) + seed) * 0.08;
		float reach = length((UV - burn_origin) * vec2(0.8, 1.0)) + (wobble - 0.5) * 0.5;
		float field = burn * 1.75 - reach;
		if (field > 0.0) {
			discard;
		}
		float dist = -field;
		float flicker = 0.7 + 0.3 * noise(UV * vec2(55.0, 70.0) + vec2(0.0, TIME * 6.0));
		color.rgb = mix(color.rgb, color.rgb * vec3(0.55, 0.38, 0.22), smoothstep(0.34, 0.1, dist));
		color.rgb = mix(color.rgb, vec3(0.05, 0.03, 0.02), smoothstep(0.12, 0.035, dist));
		float hot = smoothstep(0.64, 0.8, noise(UV * vec2(38.0, 52.0) + seed + TIME * 0.6)) * smoothstep(0.13, 0.03, dist);
		float line = smoothstep(0.045, 0.0, dist);
		vec3 flame = mix(vec3(0.95, 0.24, 0.03), vec3(1.0, 0.88, 0.4), smoothstep(0.02, 0.0, dist));
		emit = color.rgb * 0.06 + vec3(1.0, 0.4, 0.05) * hot * flicker * 1.2 + flame * line * (1.2 + 0.4 * flicker);
	}
	ALBEDO = color.rgb * 0.8;
	EMISSION = emit;
	ROUGHNESS = 0.9;
}
