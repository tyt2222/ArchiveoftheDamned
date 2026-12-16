shader_type spatial;
render_mode cull_disabled;

// A folha do mapa: o papel (cor e relevo) com a tinta do MapSheet por cima. A mistura é feita com as cores da tela,
// antes de passar para as cores da luz, para a tinta ter o mesmo peso que teria num desenho 2D.
uniform sampler2D paper : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D ink : filter_linear, repeat_disable;

void fragment() {
	vec4 sheet = texture(paper, UV);
	vec4 drawn = texture(ink, UV); // já vem multiplicada pelo alfa
	vec3 color = sheet.rgb * (1.0 - drawn.a) + drawn.rgb;
	ALBEDO = pow(color, vec3(1.25)); // mais claro que o exato (2.2): o papel é o que mais precisa ser lido
	ALPHA = sheet.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	NORMAL_MAP = texture(relief, UV).xyz;
	NORMAL_MAP_DEPTH = 0.8;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}
