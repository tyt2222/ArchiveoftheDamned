shader_type spatial;
render_mode unshaded, depth_draw_never, blend_mix;

// A sombra da mão sobre a mesa: cada vértice é projetado no tampo ao longo da direção da luz.
uniform vec3 light_direction = vec3(0.35, -1.0, 0.45); // para onde a luz anda, no mundo da mesa
uniform float table_height = 0.6;
uniform float darkness : hint_range(0.0, 1.0) = 0.42;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 direction = normalize(light_direction);
	float run = (table_height - world.y) / direction.y;
	vec3 onto = world + direction * max(run, 0.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(onto, 1.0)).xyz;
}

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = darkness;
}
