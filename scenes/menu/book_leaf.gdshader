shader_type spatial;
render_mode cull_disabled;

// Uma folha presa na lombada. turn 0 = deitada à direita, 1 = deitada à esquerda.
// No meio do caminho a ponta fica para trás e a folha se curva.
uniform sampler2D paper : source_color, filter_linear_mipmap;
uniform float turn : hint_range(0.0, 1.0) = 0.0;
uniform float lift = 0.0;
uniform float skew = 0.0; // a ponta de baixo vai na frente da de cima (ou atrás, se negativo)
// Ao virar, a folha leva as duas páginas como estão na tela: a da frente e a do verso.
uniform bool captured = false;
// As fotos têm só o que está escrito, com transparência; o papel vem da própria folha.
uniform sampler2D front : filter_linear;
uniform sampler2D back : filter_linear;
uniform vec4 front_area = vec4(0.0, 0.0, 1.0, 1.0); // a parte da imagem que é desta página: canto e tamanho
uniform vec4 back_area = vec4(0.0, 0.0, 1.0, 1.0);
varying float tilt;

const float WIDE = 5.26;

// A mesma curva das páginas do modelo (tools/livro/modelo.py).
float resting(float u) {
	return 0.60 - 0.22 * exp(-u / 0.06) + 0.07 * exp(-pow((u - 0.2) / 0.18, 2.0)) - 0.03 * u;
}

void vertex() {
	float s = VERTEX.x + WIDE * 0.5;
	float u = s / WIDE;
	float here = clamp(turn + skew * (UV.y - 0.5) * sin(turn * PI), 0.0, 1.0);
	float swing = sin(here * PI);
	float start = here * PI + swing * 0.75;
	float bend = -swing * 1.5;
	float angle = start + bend * u;
	vec2 at = vec2(cos(start), sin(start)) * s;
	if (abs(bend) > 0.001) {
		at = vec2(sin(angle) - sin(start), cos(start) - cos(angle)) * WIDE / bend;
	}
	VERTEX.x = at.x;
	VERTEX.y = at.y + resting(u) + 0.012 + lift;
	NORMAL = vec3(-sin(angle), cos(angle), 0.0);
	tilt = angle;
}

void fragment() {
	ALBEDO = texture(paper, UV).rgb;
	ROUGHNESS = 0.95;
	if (captured) {
		// O papel é iluminado como o das páginas; a escrita brilha por cima, só um pouco
		// mais escura quando a folha se levanta.
		vec4 ink = FRONT_FACING ? texture(front, front_area.xy + UV * front_area.zw) : texture(back, back_area.xy + vec2(1.0 - UV.x, UV.y) * back_area.zw);
		float lit = abs(0.4 * sin(tilt) + 0.9 * cos(tilt)) / 0.9;
		ALBEDO *= 1.0 - ink.a;
		SPECULAR = 0.5 * (1.0 - ink.a);
		EMISSION = ink.rgb * (0.85 + 0.15 * clamp(lit, 0.0, 1.0));
	}
}
