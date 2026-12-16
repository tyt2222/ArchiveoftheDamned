shader_type canvas_item;
render_mode blend_mul;

// O acabamento da qualidade baixa: só o tom de pergaminho e os cantos escuros, sem ler a tela de volta.
uniform vec3 tint = vec3(1.0, 0.965, 0.89);
uniform float vignette = 0.24;

void fragment() {
	vec2 edge = (UV - 0.5) * 2.0;
	COLOR = vec4(tint * (1.0 - smoothstep(0.7, 1.5, length(edge)) * vignette), 1.0);
}
