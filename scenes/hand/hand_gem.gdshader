shader_type spatial;

// Joia de um anel da mão 3D: cor da textura com brilho de borda e um clarão suave que acende de tempos em tempos
// (cada joia no seu momento). O jogo põe este material nas superfícies chamadas "gema" do modelo.
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap;
uniform float glow : hint_range(0.0, 3.0) = 0.7; // quanto a joia brilha por dentro
uniform float edge_glow : hint_range(0.0, 3.0) = 1.2; // brilho na borda, de onde se vê em ângulo
uniform float flash_period = 3.4; // segundos entre um clarão e outro
uniform float flash_strength : hint_range(0.0, 4.0) = 1.4;

void fragment() {
	vec3 normal = normalize(NORMAL);
	vec3 view = normalize(VIEW);
	float facing = clamp(dot(normal, view), 0.0, 1.0);
	vec3 tint = texture(albedo_texture, UV).rgb;
	float peak = max(max(tint.r, tint.g), tint.b);
	vec3 vivid = mix(vec3(peak), tint, 1.35);
	float rim = pow(1.0 - facing, 2.2);
	// Clarão: um pulso suave, no tom da própria pedra (não vira branco), com momento diferente por joia.
	float beat = fract(TIME / flash_period + fract(UV.x * 5.0 + UV.y * 3.0));
	float flash = pow(max(sin(beat * 6.28318), 0.0), 4.0) * (1.0 - smoothstep(0.4, 0.5, beat));
	ALBEDO = vivid * 0.5;
	EMISSION = vivid * (glow + rim * edge_glow + flash * flash_strength);
	ROUGHNESS = 0.1;
	METALLIC = 0.25;
	SPECULAR = 0.6;
}
