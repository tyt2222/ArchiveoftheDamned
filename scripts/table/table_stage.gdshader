shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// A área de jogo: a imagem do duelo, que esmaece nas bordas para dar lugar ao resto da mesa.
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec2 size = vec2(1280.0, 720.0);
uniform float fade = 90.0;

void fragment() {
	ALBEDO = texture(tex, UV).rgb;
	vec2 edge = min(UV, 1.0 - UV) * size;
	ALPHA = smoothstep(0.0, fade, min(edge.x, edge.y));
}
