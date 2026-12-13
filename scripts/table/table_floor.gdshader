shader_type spatial;
render_mode unshaded, cull_disabled;

// O resto da mesa, além da área de jogo: a mesma madeira, na penumbra e sumindo no escuro da sala.
uniform sampler2D wood : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 size = vec2(3600.0, 2200.0);
uniform vec2 play = vec2(1280.0, 720.0);
uniform vec3 level : source_color = vec3(0.3, 0.25, 0.22);
uniform float reach = 900.0;

void fragment() {
	vec2 at = (UV - 0.5) * size;
	vec3 color = texture(wood, UV * size / vec2(1280.0, 720.0) * 0.5).rgb;
	vec2 outside = max(abs(at) - play * 0.5, vec2(0.0));
	float away = length(outside) / reach;
	ALBEDO = color * level * (1.0 - smoothstep(0.0, 1.0, away));
}
