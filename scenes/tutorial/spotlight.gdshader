shader_type canvas_item;

// Escurece a tela, menos as áreas em foco.
uniform vec4 holes[8];
uniform int count = 0;
uniform float strength = 0.0;
uniform vec2 area = vec2(1280.0, 720.0);

float box(vec2 point, vec4 hole) {
	vec2 half_size = hole.zw * 0.5;
	vec2 q = abs(point - hole.xy - half_size) - half_size + vec2(14.0);
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - 14.0;
}

void fragment() {
	vec2 point = UV * area;
	float distance_to_light = 100000.0;
	for (int i = 0; i < count; i++) {
		distance_to_light = min(distance_to_light, box(point, holes[i]));
	}
	float dark = strength * smoothstep(0.0, 34.0, distance_to_light);
	COLOR = vec4(0.02, 0.01, 0.0, dark);
}
