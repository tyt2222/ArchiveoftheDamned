shader_type spatial;
render_mode skip_vertex_transform, unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;

// A chama de uma vela 3D: um plano sempre de frente para a câmera, em pé no pavio (a origem do nó).
uniform float seed = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f*f*(3.0-2.0*f);
	return mix(mix(hash(i), hash(i+vec2(1,0)), f.x), mix(hash(i+vec2(0,1)), hash(i+vec2(1,1)), f.x), f.y); }
void vertex() {
	vec3 up = normalize(vec3(0.0, 1.0, 0.0) + INV_VIEW_MATRIX[1].xyz * 0.7);
	vec3 side = INV_VIEW_MATRIX[0].xyz;
	vec3 toward = normalize(INV_VIEW_MATRIX[3].xyz - MODEL_MATRIX[3].xyz);
	VERTEX = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz + toward * 0.25 + side * VERTEX.x + up * (VERTEX.y + 0.80), 1.0)).xyz;
}
void fragment() {
	vec2 p = vec2(UV.x - 0.5, 1.0 - UV.y);
	float t = TIME + seed * 9.0;
	float h = (p.y - 0.30) / 0.46; // 0 no pavio, 1 na ponta
	float sway = (noise(vec2(t * 1.7, seed)) - 0.5) * 0.10 + (noise(vec2(p.y * 5.0 - t * 3.0, seed)) - 0.5) * 0.06;
	float tall = 0.90 + 0.16 * noise(vec2(t * 3.1, seed + 4.0));
	float k = h / tall;
	float x = abs(p.x - sway * max(k, 0.0));
	float w = 0.082 * pow(max(k + 0.10, 0.0), 0.45) * pow(max(1.0 - k, 0.0), 0.75) * 1.75;
	float body = smoothstep(w, w * 0.35, x) * step(-0.10, k) * step(k, 1.0);
	float core = smoothstep(w * 0.75, 0.0, x) * smoothstep(0.98, 0.35, k);
	float blue = smoothstep(0.22, -0.05, k) * body;
	vec3 c = mix(vec3(1.0, 0.42, 0.08), vec3(1.0, 0.86, 0.52), core) * body * (0.35 + 0.9 * smoothstep(-0.05, 0.4, k));
	c += vec3(0.10, 0.18, 0.55) * blue * 0.5;
	float halo = exp(-dot(vec2(p.x, (p.y - 0.46) * 0.9), vec2(p.x, (p.y - 0.46) * 0.9)) * 26.0);
	halo *= smoothstep(0.5, 0.25, length(UV - 0.5));
	c += vec3(1.0, 0.42, 0.10) * halo * 0.28;
	ALBEDO = c;
}
