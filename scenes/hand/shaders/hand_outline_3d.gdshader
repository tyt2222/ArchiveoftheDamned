shader_type spatial;
render_mode cull_front, unshaded;

// Contorno de desenho animado no próprio modelo: o casco virado do avesso, empurrado para fora ao longo das normais.
uniform float width = 0.01; // em unidades do modelo
uniform vec4 line_color : source_color = vec4(0.05, 0.03, 0.03, 1.0);

void vertex() {
	VERTEX += NORMAL * width;
}

void fragment() {
	ALBEDO = line_color.rgb;
}
