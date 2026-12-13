shader_type spatial;
render_mode cull_disabled;

// Unha de uma mão 3D com tom de pele próprio (ver hand_skin.gdshader): um pouco mais clara e rosada que a pele, e lisa, com
// brilho de unha. O jogo põe este material nas superfícies chamadas "unha" do modelo.
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap;
uniform vec3 tone : source_color = vec3(0.7, 0.5, 0.35); // a cor média da pele
uniform vec3 base_average : source_color = vec3(0.818, 0.507, 0.353); // a cor média da textura do modelo
uniform float pink : hint_range(0.0, 1.0) = 0.3; // quanto a unha se afasta do tom da pele, rumo ao rosado, sem mudar o brilho
uniform float rough : hint_range(0.0, 1.0) = 0.4;
uniform float specular : hint_range(0.0, 1.0) = 0.3;

void fragment() {
	vec3 t = texture(albedo_texture, UV).rgb;
	float shade = dot(t, vec3(0.2126, 0.7152, 0.0722)) / dot(base_average, vec3(0.2126, 0.7152, 0.0722));
	// A unha é a própria pele vista por baixo do plástico da unha: um pouco mais clara e rosada, na proporção do tom, para que
	// em pele escura continue marrom e não vire laranja.
	float luma = dot(tone, vec3(0.2126, 0.7152, 0.0722));
	vec3 rosy = vec3(1.0, 0.72, 0.68) * luma / dot(vec3(1.0, 0.72, 0.68), vec3(0.2126, 0.7152, 0.0722));
	vec3 color = mix(tone, rosy, pink) * 1.16;
	ALBEDO = color * pow(max(shade, 0.01), 0.5);
	ROUGHNESS = rough - 0.12;
	SPECULAR = specular + 0.1;
}
