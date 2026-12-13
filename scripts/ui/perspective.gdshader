shader_type canvas_item;

// Deita a mesa: a cena já desenhada (a tela inteira, abaixo desta camada) é reprojetada como um plano visto
// de câmera baixa. G leva um ponto da tela ao ponto correspondente da mesa original.
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform mat3 G;
uniform vec2 base = vec2(1280.0, 720.0);
uniform vec4 dark : source_color = vec4(0.012, 0.008, 0.006, 1.0);
uniform float fog : hint_range(0.0, 1.0) = 0.75; // o fundo da mesa some na escuridão
uniform float side_fog : hint_range(0.0, 1.0) = 0.5;

void fragment() {
	vec2 d = SCREEN_UV * base;
	vec3 h = G * vec3(d, 1.0);
	vec2 uv = (h.xy / h.z) / base;
	vec3 col = texture(screen_tex, clamp(uv, vec2(0.0), vec2(1.0))).rgb;
	float edge = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));
	float soft = max(fwidth(uv.x), fwidth(uv.y)) * 1.5 + 0.0005;
	float inside = smoothstep(0.0, soft, edge);
	float far_side = 1.0 - clamp(uv.y, 0.0, 1.0);
	float sides = pow(abs(uv.x - 0.5) * 2.0, 3.0);
	col = mix(col, dark.rgb, clamp(far_side * far_side * fog + sides * side_fog * far_side, 0.0, 1.0));
	COLOR = vec4(mix(dark.rgb, col, inside), 1.0);
}
