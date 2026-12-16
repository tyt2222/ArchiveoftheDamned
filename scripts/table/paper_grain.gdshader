shader_type canvas_item;
render_mode blend_disabled;

// As manchas largas (vermelho) e o grão fino (verde) do papel, desenhados uma vez só e guardados para o final_look.
float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

void fragment() {
	vec2 paper = SCREEN_UV * vec2(1280.0, 720.0);
	float stains = noise(paper / 140.0) * 0.65 + noise(paper / 47.0) * 0.35;
	float fibre = noise(paper / 1.6) * 0.7 + noise(paper * vec2(0.12, 0.7)) * 0.3;
	COLOR = vec4(stains, fibre, 0.0, 1.0);
}
