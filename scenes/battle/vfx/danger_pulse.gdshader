shader_type canvas_item;

// As bordas da tela escurecem em sangue e apertam a cada batida.
uniform float strength = 0.0;
uniform float pulse = 0.0;

void fragment() {
	vec2 from_center = (UV - 0.5) * 2.0;
	float edge = smoothstep(0.6 - pulse * 0.16, 1.35, length(from_center));
	vec3 blood = mix(vec3(0.06, 0.0, 0.0), vec3(0.36, 0.03, 0.01), pulse);
	COLOR = vec4(blood, edge * (0.68 + 0.27 * pulse) * strength);
}
