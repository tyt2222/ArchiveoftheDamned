shader_type canvas_item;
// Todas as moedas de uma vez. Cada uma manda no INSTANCE_CUSTOM: qual desenho, a altura
// na pilha e onde está. A luz e o reflexo que atravessa a sala são calculados aqui.

uniform vec2 area = vec2(1328.0, 768.0);
uniform vec2 origin = vec2(926.0, 322.0); // de onde o ouro se espalha
uniform float reach = 0.0;                // até onde já chegou
uniform float faces = 6.0;

varying vec3 tint;

void vertex() {
	vec2 at = INSTANCE_CUSTOM.zw;
	vec2 far = (at - vec2(area.x * 0.5, area.y * 0.40)) * vec2(0.75, 1.1) / 520.0;
	float light = (0.50 + 0.50 * exp(-dot(far, far))) * (0.74 + 0.26 * INSTANCE_CUSTOM.y);
	float glint = fract(TIME / 5.5) * 4200.0 - 700.0;
	float shine = exp(-pow((at.x + at.y * 0.8 - glint) / 90.0, 2.0)) * 0.38;
	tint = vec3(light + shine, light + shine * 0.92, light + shine * 0.6);
	UV.x = (UV.x + INSTANCE_CUSTOM.x) / faces;
	if (distance(at, origin) > reach - 20.0) {
		VERTEX = vec2(0.0); // o ouro ainda não chegou aqui
	}
}

void fragment() {
	vec4 coin = texture(TEXTURE, UV);
	COLOR = vec4(coin.rgb * tint, coin.a);
}
