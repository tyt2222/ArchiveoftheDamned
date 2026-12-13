shader_type spatial;

// Ouro (e prata, com outros parâmetros) de um anel da mão 3D: metal que reflete o céu do quadro da mão (ver HandRig3D), com a cor da textura puxada
// para um ouro mais rico. Sem faíscas: o brilho é só o reflexo da luz do quadro, que muda com o giro da mão. O jogo põe este material nas
// superfícies chamadas "ouro" e "prata" do modelo.
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap;
uniform vec3 gold : source_color = vec3(1.0, 0.76, 0.3);
uniform float richness : hint_range(0.0, 1.0) = 0.55; // quanto a cor da textura vai para o ouro puro
uniform float roughness : hint_range(0.0, 1.0) = 0.3;
uniform vec3 glint : source_color = vec3(1.0, 0.86, 0.5);
uniform float sheen : hint_range(0.0, 1.0) = 0.12; // clarão suave de borda, de onde a peça pega a luz em ângulo

void fragment() {
	vec3 base = texture(albedo_texture, UV).rgb;
	// O metal tem a cor de ouro (ou prata); a textura só deixa os relevos do anel aparecerem.
	float luma = dot(base, vec3(0.3, 0.59, 0.11));
	ALBEDO = gold * mix(0.7, 0.3 + luma * 1.0, richness);
	METALLIC = 0.95;
	ROUGHNESS = roughness;
	SPECULAR = 0.9;
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.5);
	EMISSION = glint * rim * sheen;
}
