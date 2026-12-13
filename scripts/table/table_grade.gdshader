shader_type canvas_item;

// Recolore o fundo com três tons (sombra, meio, luz), mantendo os veios e manchas da imagem.
uniform vec3 shadow_color = vec3(0.04, 0.07, 0.06);
uniform vec3 mid_color = vec3(0.2, 0.34, 0.31);
uniform vec3 high_color = vec3(0.7, 0.54, 0.37);
uniform float low = 0.04; // brilho da imagem que vira sombra pura
uniform float high = 0.22; // brilho da imagem que vira luz pura

varying vec4 modulation; // o `modulate` do nó: o tutorial usa para apagar a mesa

void vertex() {
	modulation = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	float tone = clamp((lum - low) / (high - low), 0.0, 1.0);
	vec3 graded = tone < 0.5 ? mix(shadow_color, mid_color, tone * 2.0) : mix(mid_color, high_color, (tone - 0.5) * 2.0);
	COLOR = vec4(graded * modulation.rgb, COLOR.a); // COLOR já traz a textura: dela fica só a transparência
}
