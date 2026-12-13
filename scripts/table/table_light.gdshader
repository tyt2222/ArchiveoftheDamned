shader_type canvas_item;
render_mode blend_mul;

// Escurece a mesa e deixa claro só o que as luzes alcançam.
const int MAX_LIGHTS = 8;
uniform vec3 ambient : source_color = vec3(0.3, 0.26, 0.24);
uniform float vignette = 0.38;
uniform int count = 0;
uniform vec4 lights[MAX_LIGHTS]; // x, y, raio, força
uniform vec4 tints[MAX_LIGHTS];
uniform float time = 0.0;

varying vec2 spot;

void vertex() {
	spot = VERTEX;
}

void fragment() {
	vec3 level = ambient;
	for (int i = 0; i < MAX_LIGHTS; i++) {
		if (i >= count) {
			break;
		}
		float flicker = 1.0 + sin(time * 7.0 + float(i) * 2.3) * 0.025 + sin(time * 12.7 + float(i)) * 0.015;
		float reach = lights[i].z * flicker;
		float falloff = 1.0 - smoothstep(0.0, reach, distance(spot, lights[i].xy));
		falloff *= falloff;
		level += tints[i].rgb * lights[i].w * falloff;
	}
	vec2 edge = abs(UV - 0.5) * 2.0;
	float dark = smoothstep(0.55, 1.35, length(edge));
	level *= 1.0 - dark * vignette;
	COLOR = vec4(min(level, vec3(1.0)), 1.0);
}
