shader_type spatial;
render_mode cull_disabled;

// Pele de uma mão 3D com tom próprio. Multiplicar a cor do modelo só escurece ou esfria a pele laranja, e uma mão
// escura parece mal iluminada. Aqui o modelo dá só o relevo de luz e sombra (a textura sem a cor), e o tom entra como cor
// de verdade: pele escura mantém o contraste e ganha brilho nos pontos altos, pele amarela fica amarela e não laranja.
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap;
uniform vec3 tone : source_color = vec3(0.7, 0.5, 0.35); // a cor média da pele
uniform vec3 base_average : source_color = vec3(0.818, 0.507, 0.353); // a cor média da textura do modelo
uniform float contrast : hint_range(0.5, 2.0) = 1.0; // quanto do relevo da textura se mantém
uniform float natural : hint_range(0.0, 1.0) = 0.15; // quanto da variação de cor da textura (rubor, veias) se mantém
uniform float rough : hint_range(0.0, 1.0) = 0.5; // menor, mais brilho nos pontos altos
uniform float specular : hint_range(0.0, 1.0) = 0.3;

void fragment() {
	vec3 t = texture(albedo_texture, UV).rgb;
	float shade = dot(t, vec3(0.2126, 0.7152, 0.0722)) / dot(base_average, vec3(0.2126, 0.7152, 0.0722));
	vec3 flat_color = tone * pow(max(shade, 0.01), contrast);
	vec3 varied = tone * t / base_average;
	vec3 skin = mix(flat_color, varied, natural);
	ALBEDO = skin;
	ROUGHNESS = rough;
	SPECULAR = specular;
}
