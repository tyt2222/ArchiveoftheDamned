shader_type canvas_item;

// Gravura a nanquim: o sombreado da imagem vira hachuras sobre papel, no traço do logo.
uniform vec3 paper = vec3(0.89, 0.8, 0.62);
uniform vec3 ink = vec3(0.12, 0.07, 0.04);
uniform float spacing = 11.0; // distância entre hachuras, em pixels da imagem
uniform float low = 0.2; // brilho da imagem que vira tinta cheia
uniform float high = 0.7; // brilho da imagem que vira papel limpo
uniform float shade = 0.4; // quanto do tom original continua no papel
uniform float outline = 5.0; // contorno a tinta, em pixels da imagem
uniform float strength = 0.3; // quanto da gravura aparece por cima da imagem original

// 1 sobre a linha, 0 entre linhas; `amount` é a largura da linha (0 a 1).
float hatch(vec2 px, vec2 dir, float amount) {
	float along = dot(px, dir) / spacing;
	float d = abs(fract(along) - 0.5) * 2.0;
	float soft = fwidth(along) * 2.0 + 0.04;
	return smoothstep(1.0 - amount - soft, 1.0 - amount + soft, d) * step(0.01, amount);
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	float tone = clamp((lum - low) / (high - low), 0.0, 1.0);
	float dark = 1.0 - tone;
	vec2 px = UV / TEXTURE_PIXEL_SIZE;
	float lines = hatch(px, vec2(0.7071, 0.7071), clamp(dark * 0.5, 0.0, 1.0) * step(0.2, dark));
	lines = max(lines, hatch(px, vec2(0.7071, -0.7071), clamp((dark - 0.7) * 1.5, 0.0, 1.0)));
	lines = max(lines, smoothstep(0.94, 1.0, dark));
	float edge = 0.0;
	for (int i = 0; i < 8; i++) {
		float angle = float(i) * 0.7854;
		edge = max(edge, 1.0 - texture(TEXTURE, UV + vec2(cos(angle), sin(angle)) * outline * TEXTURE_PIXEL_SIZE).a);
	}
	lines = max(lines, smoothstep(0.3, 0.8, edge));
	vec3 base = paper * mix(1.0, 0.6 + 0.4 * tone, shade);
	COLOR = vec4(mix(COLOR.rgb, mix(base, ink, lines), strength), COLOR.a); // COLOR já traz a textura
}
