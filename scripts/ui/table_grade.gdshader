shader_type canvas_item;

// Recolore o fundo com três tons (sombra, meio, luz), mantendo os veios e manchas da imagem.
uniform vec3 shadow_color = vec3(0.04, 0.07, 0.06);
uniform vec3 mid_color = vec3(0.2, 0.34, 0.31);
uniform vec3 high_color = vec3(0.7, 0.54, 0.37);
uniform float low = 0.04; // brilho da imagem que vira sombra pura
uniform float high = 0.22; // brilho da imagem que vira luz pura
uniform float own_light = 0.0; // 1: a imagem faz a própria penumbra, quando está por cima da luz da mesa

varying vec4 modulation; // o `modulate` do nó: o tutorial usa para apagar a mesa

void vertex() {
	modulation = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	float tone = clamp((lum - low) / (high - low), 0.0, 1.0);
	vec3 graded = tone < 0.5 ? mix(shadow_color, mid_color, tone * 2.0) : mix(mid_color, high_color, (tone - 0.5) * 2.0);
	// Um foco quente no meio e as bordas no escuro, como a mesa do duelo.
	float far = length((UV - vec2(0.5, 0.48)) * vec2(1.6, 1.15));
	vec3 lamp = mix(vec3(0.72, 0.6, 0.52), vec3(0.13, 0.18, 0.18), smoothstep(0.05, 0.85, far));
	graded *= mix(vec3(1.0), lamp, own_light);
	COLOR = vec4(graded * modulation.rgb, COLOR.a); // COLOR já traz a textura: dela fica só a transparência
}
