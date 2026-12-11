shader_type canvas_item;
// A mesa em brasa: a madeira carboniza, racha e as bordas pegam fogo.

uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform vec2 area = vec2(1328.0, 768.0);
uniform vec2 origin = vec2(926.0, 322.0); // de onde o fogo se espalha
uniform float amount = 0.0;               // 0 = mesa fria, 1 = tomada
uniform float flare = 0.0;                // o fogo subindo depois de um golpe

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x),
			mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 17.0) * 0.30 + noise(p * 4.3 + 41.0) * 0.15;
}

// Distância até a rachadura mais próxima: as bordas entre pedaços de carvão.
float cracks(vec2 p) {
	vec2 cell = floor(p);
	float first = 8.0;
	float second = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 next = cell + vec2(float(x), float(y));
			float d = distance(p, next + vec2(hash(next), hash(next + 57.0)));
			if (d < first) {
				second = first;
				first = d;
			} else if (d < second) {
				second = d;
			}
		}
	}
	return second - first;
}

vec3 ember(float heat) {
	vec3 color = mix(vec3(0.42, 0.02, 0.0), vec3(1.0, 0.28, 0.0), smoothstep(0.15, 0.65, heat));
	return mix(color, vec3(1.0, 0.55, 0.04), smoothstep(0.65, 1.0, heat));
}

// Línguas de fogo numa borda: `along` corre pela borda, `inward` entra na mesa.
float tongue(float along, float inward, float height, float t) {
	if (inward > height * 1.6) {
		return 0.0;
	}
	float sway = (noise(vec2(along * 0.012, inward * 0.018 - t * 1.1)) - 0.5) * 55.0;
	float shape = fbm(vec2((along + sway) * 0.024, inward * 0.015 - t * 1.9));
	return clamp(shape * 2.3 - 0.45 - inward / height, 0.0, 1.0);
}

void fragment() {
	vec2 p = UV * area;
	float t = TIME;

	float reach = amount * 1500.0;
	float edge = length(p - origin) + (fbm(p * 0.020) - 0.5) * 130.0;
	float lit = (1.0 - smoothstep(reach - 30.0, reach, edge)) * step(0.001, amount);

	// O ar quente treme.
	vec2 haze = vec2(noise(p * 0.030 + vec2(0.0, t * 2.4)), noise(p * 0.030 + vec2(19.0, t * 2.1))) - 0.5;
	vec3 wood = texture(screen, SCREEN_UV + haze * 0.0045 * lit).rgb;

	float rim = smoothstep(90.0, 620.0, length((p - area * 0.5) * vec2(0.80, 1.20)));
	float burnt = smoothstep(0.30, 0.70, fbm(p * 0.008 + 5.0));
	vec3 color = wood * mix(vec3(0.82, 0.68, 0.60), vec3(0.34, 0.24, 0.20), burnt);

	// Brasa nas rachaduras, esticadas no sentido das tábuas; pulsa como quem respira.
	vec2 warp = vec2(fbm(p * 0.030), fbm(p * 0.030 + 9.0)) * 0.9;
	float gap = cracks(p * vec2(0.034, 0.019) + warp);
	float breath = fbm(p * 0.011 + vec2(t * 0.22, -t * 0.35));
	float heat = smoothstep(0.36, 0.74, breath) * (0.45 + rim * 0.75) * (0.35 + burnt * 0.65) + flare * 0.35;
	float line = 1.0 - smoothstep(0.0, 0.10, gap);
	float glow = 1.0 - smoothstep(0.0, 0.45, gap);
	color += ember(heat) * (line * heat * 1.15 + glow * heat * heat * 0.30);

	// Luz da fogueira, tremulando.
	float flicker = 0.75 + 0.25 * noise(vec2(t * 7.0, 0.0)) + flare * 1.3;
	color += vec3(1.0, 0.42, 0.10) * exp(-distance(p, origin) / 230.0) * 0.13 * flicker;
	color += vec3(0.55, 0.16, 0.02) * rim * 0.16 * flicker;

	// As bordas da mesa em chamas.
	vec2 in_screen = p - 24.0;
	vec2 far_side = area - 48.0 - in_screen;
	float rise = 1.0 + flare * 0.9;
	float fire = tongue(in_screen.x, far_side.y, 115.0 * rise, t);
	fire = max(fire, tongue(in_screen.y + 300.0, in_screen.x, 80.0 * rise, t));
	fire = max(fire, tongue(in_screen.y + 900.0, far_side.x, 80.0 * rise, t));
	fire = max(fire, tongue(in_screen.x + 1500.0, in_screen.y, 45.0 * rise, t));
	color = mix(color, ember(fire), smoothstep(0.0, 0.65, fire) * 0.92);

	// A frente que avança queima como papel.
	float front = exp(-pow((edge - reach + 14.0) / 11.0, 2.0)) * (1.0 - step(1.0, amount));
	color = mix(color, ember(0.9), front);

	COLOR = vec4(color, lit);
}
