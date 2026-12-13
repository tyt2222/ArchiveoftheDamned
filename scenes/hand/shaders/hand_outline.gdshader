shader_type canvas_item;

// Contorno de desenho animado, de leve: uma linha escura em volta da silhueta da mão.
uniform float width = 1.0; // em pixels da imagem da mão
uniform vec4 line_color : source_color = vec4(0.05, 0.03, 0.03, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.85;

void fragment() {
	vec4 hand = texture(TEXTURE, UV);
	float around = 0.0;
	for (int i = 0; i < 8; i++) {
		float angle = float(i) * 0.7854;
		vec2 step = vec2(cos(angle), sin(angle)) * TEXTURE_PIXEL_SIZE;
		around = max(around, texture(TEXTURE, UV + step * width).a);
		around = max(around, texture(TEXTURE, UV + step * width * 0.5).a);
	}
	float line = clamp(around - hand.a, 0.0, 1.0) * strength;
	float alpha = hand.a + line * (1.0 - hand.a);
	vec3 color = (hand.rgb * hand.a + line_color.rgb * line * (1.0 - hand.a)) / max(alpha, 0.0001);
	COLOR = vec4(color, alpha);
}
