shader_type canvas_item;

// Acabamento da tela inteira, como uma estampa: traço a tinta nos contornos,
// sombras amarronzadas, luzes cor de pergaminho, vermelho em destaque e grão de papel.
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform sampler2D paper_grain : filter_nearest; // manchas e grão prontos (paper_grain.gdshader)
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float ink = 0.28; // quanto os contornos escurecem
uniform vec3 shadow_tint = vec3(0.022, 0.012, 0.006); // somado às sombras
uniform vec3 light_tint = vec3(1.035, 0.99, 0.9); // multiplica as luzes
uniform float muted = 0.84; // saturação do que não é vermelho
uniform float blotch = 0.07; // manchas largas de tinta
uniform float grain = 0.045; // grão do papel
uniform float vignette = 0.24;
uniform float contrast = 1.0; // 1 = como está; acima, afasta luzes e sombras

const vec3 LUMA = vec3(0.299, 0.587, 0.114);

float lum_at(vec2 uv) {
	return dot(textureLod(screen, uv, 0.0).rgb, LUMA);
}

void fragment() {
	vec3 original = textureLod(screen, SCREEN_UV, 0.0).rgb;
	vec3 color = original;
	float lum = dot(color, LUMA);

	// Traço: onde o brilho muda de repente, passa um pouco de tinta do lado escuro.
	vec2 step_ = SCREEN_PIXEL_SIZE * 1.4;
	float around = max(max(lum_at(SCREEN_UV + vec2(step_.x, 0.0)), lum_at(SCREEN_UV - vec2(step_.x, 0.0))),
			max(lum_at(SCREEN_UV + vec2(0.0, step_.y)), lum_at(SCREEN_UV - vec2(0.0, step_.y))));
	color *= 1.0 - smoothstep(0.1, 0.45, around - lum) * ink;

	// Paleta: tudo um pouco apagado, menos o vermelho.
	float red = clamp((color.r - max(color.g, color.b)) * 3.0, 0.0, 1.0);
	color = mix(vec3(dot(color, LUMA)), color, mix(muted, 1.14, red));
	color += shadow_tint * (1.0 - smoothstep(0.0, 0.45, lum));
	color *= mix(vec3(1.0), light_tint, smoothstep(0.35, 0.9, lum));
	color = mix(color, smoothstep(vec3(0.0), vec3(1.0), color), 0.16);

	// Papel: manchas largas e um grão fino, parados na tela.
	vec2 paper = textureLod(paper_grain, SCREEN_UV, 0.0).rg;
	color *= 1.0 + (paper.r - 0.5) * blotch * 2.0;
	color *= 1.0 + (paper.g - 0.5) * grain * 2.0;

	vec2 edge = (SCREEN_UV - 0.5) * 2.0;
	color *= 1.0 - smoothstep(0.7, 1.5, length(edge)) * vignette;

	color = (color - 0.5) * contrast + 0.5;

	COLOR = vec4(mix(original, color, strength), 1.0);
}
