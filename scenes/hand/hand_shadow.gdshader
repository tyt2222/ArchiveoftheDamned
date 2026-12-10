shader_type canvas_item;

// Silhueta escura e de borda macia da própria imagem.
uniform float radius = 16.0;
uniform float strength = 0.82;
uniform vec2 shift = vec2(0.0);

void vertex() {
	VERTEX += shift;
}

void fragment() {
	float alpha = texture(TEXTURE, UV).a;
	for (int i = 0; i < 12; i++) {
		float angle = float(i) * 0.5236;
		vec2 offset = vec2(cos(angle), sin(angle)) * radius * TEXTURE_PIXEL_SIZE;
		alpha += texture(TEXTURE, UV + offset).a + texture(TEXTURE, UV + offset * 0.5).a;
	}
	COLOR = vec4(0.0, 0.0, 0.0, alpha / 25.0 * strength);
}
