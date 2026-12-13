shader_type canvas_item;

// Teste: a tela inteira vira pixel art. A imagem é lida em blocos grandes, as cores caem numa
// paleta curta (sépia e cinza de terror antigo), as sombras viram trama de pontos (dithering)
// e o vermelho continua vermelho.
uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform float block = 3.0; // tamanho do pixel, em pixels da tela de 1280x720
uniform float levels = 8.0; // degraus da rampa de tons
uniform float dither = 0.9; // força da trama
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float gain = 1.2; // claridade geral
uniform float tone_gamma = 0.72; // acima de 0.72 escurece os tons médios
uniform float edge_clean = 0.0; // 1 tira a trama das bordas: o degrau fica liso, como pixel desenhado à mão
uniform float color_back = 0.75; // quanto da cor original volta por cima da rampa
uniform float crisp_from = 0.035; // a partir de quanta diferença o pixel original volta
uniform float keep_text = 1.0; // quanto o texto e os traços finos ficam nítidos

// Rampa de seis tons, do breu ao pergaminho (e um vermelho escuro para as manchas de sangue).
const vec3 RAMP[8] = vec3[8](vec3(0.035, 0.02, 0.025), vec3(0.12, 0.07, 0.07), vec3(0.24, 0.15, 0.12), vec3(0.38, 0.26, 0.19), vec3(0.54, 0.4, 0.28), vec3(0.72, 0.58, 0.4), vec3(0.88, 0.76, 0.56), vec3(0.98, 0.92, 0.76));
const vec3 BLOOD[8] = vec3[8](vec3(0.06, 0.01, 0.02), vec3(0.2, 0.03, 0.04), vec3(0.34, 0.05, 0.05), vec3(0.5, 0.08, 0.07), vec3(0.65, 0.1, 0.08), vec3(0.8, 0.18, 0.12), vec3(0.92, 0.3, 0.2), vec3(1.0, 0.5, 0.35));

// Matriz de Bayer 4x4, a trama clássica.
float bayer(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int i = x + y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return m[i] / 16.0 - 0.5;
}

void fragment() {
	vec2 size = vec2(1280.0, 720.0);
	vec2 cell = floor(SCREEN_UV * size / block);
	vec2 uv = (cell + 0.5) * block / size;
	vec3 c = textureLod(screen, uv, 0.0).rgb;

	// Realce de contorno: o pixel ao lado mais claro e o mais escuro deixam o desenho mais firme.
	vec2 px = block / size;
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	float side = dot(textureLod(screen, uv + vec2(px.x, 0.0), 0.0).rgb, vec3(0.299, 0.587, 0.114));
	float below = dot(textureLod(screen, uv + vec2(0.0, px.y), 0.0).rgb, vec3(0.299, 0.587, 0.114));
	c *= 1.0 - clamp((max(side, below) - lum) * 1.6, 0.0, 0.4);

	// Quanto este bloco é uma borda: diferença de brilho para os quatro vizinhos.
	float left = dot(textureLod(screen, uv - vec2(px.x, 0.0), 0.0).rgb, vec3(0.299, 0.587, 0.114));
	float above = dot(textureLod(screen, uv - vec2(0.0, px.y), 0.0).rgb, vec3(0.299, 0.587, 0.114));
	float edge = smoothstep(0.03, 0.12, max(max(abs(side - lum), abs(below - lum)), max(abs(left - lum), abs(above - lum))));
	float grain = 1.0 - edge * edge_clean;
	float red = clamp(((c.r - max(c.g, c.b)) / (c.r + 0.05) - 0.45) * 4.0, 0.0, 1.0) * step(0.12, c.r);
	// A trama empurra o brilho para cima ou para baixo antes de ele cair num degrau da rampa.
	float level = pow(clamp(lum, 0.0, 1.0), tone_gamma) * gain + bayer(cell) * dither * grain / (levels - 1.0);
	int step_ = int(clamp(floor(level * (levels - 1.0) + 0.5), 0.0, levels - 1.0));
	vec3 tone = RAMP[step_];
	if (red > 0.4) {
		tone = BLOOD[step_];
	}
	// A cor volta: o tom da rampa dá o brilho e a cor original dá a cor.
	vec3 hue = pow(c / max(lum, 0.06), vec3(1.35)); // cor um pouco mais viva que a original
	vec3 tone_lum = tone;
	float tl = dot(tone, vec3(0.299, 0.587, 0.114));
	vec3 colored = clamp(hue * tl * 1.12, 0.0, 1.0);
	c = mix(tone_lum, colored, color_back);

	// Texto e traços finos: onde o pixel de verdade destoa muito do bloco, o original volta, nítido.
	vec3 sharp = textureLod(screen, SCREEN_UV, 0.0).rgb;
	float crisp = smoothstep(crisp_from, crisp_from + 0.06, abs(dot(sharp, vec3(0.299, 0.587, 0.114)) - lum));
	c = mix(c, sharp, crisp * keep_text);

	COLOR = vec4(mix(sharp, c, strength), 1.0);
}
