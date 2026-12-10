class_name UiStyle
extends RefCounted

# Fontes, cores e o desenho de papel usados em toda a interface.
const INK := Color("1f140e")
const PAPER := Color("d9bd8c")
const CHALK := Color("e6d3a8")
const WAX := Color("8a2b20")

# As fontes ficam guardadas aqui. Sem ninguém segurando, uma fonte usada só em _draw() seria
# liberada logo depois de desenhar, e o texto apareceria como blocos sólidos.
static var _fonts := {}


static func text_font() -> Font:
	return _font("text", func() -> Font: return load("res://art/fontes/fell.ttf"))


static func title_font(weight := 0.35) -> Font:
	return _font("title_%s" % weight, func() -> Font:
		var font := FontVariation.new()
		font.base_font = load("res://art/fontes/fell_sc.ttf")
		font.variation_embolden = weight
		return font)


# Letra dos botões: condensada e pesada.
static func button_font() -> Font:
	return _font("button", func() -> Font:
		var font := FontVariation.new()
		font.base_font = load("res://art/fontes/oswald.ttf")
		font.variation_opentype = {"wght": 600}
		font.spacing_glyph = 1
		return font)


static func typed_font() -> Font:
	return _font("typed", func() -> Font: return load("res://art/fontes/maquina.ttf"))


static func _font(key: String, make: Callable) -> Resource:
	if not _fonts.has(key):
		_fonts[key] = make.call()
	return _fonts[key]


static func theme() -> Theme:
	var result := Theme.new()
	result.default_font = text_font()
	result.default_font_size = 20
	result.set_color("font_color", "Label", CHALK)
	result.set_color("font_outline_color", "Label", Color("140c07"))
	result.set_constant("outline_size", "Label", 6)
	return result


# Texto a tinta, sem contorno, para ficar sobre papel.
static func ink_label(label: Label, font: Font, font_size: int, color := INK) -> void:
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", 0)


# Pedaço de papel rasgado com sombra, borda a tinta e manchas.
static func draw_paper(canvas: CanvasItem, rect: Rect2, color: Color, seed_value: int, shadow := Vector2(5, 7)) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	var edge := PackedVector2Array()
	for i in 4:
		var from: Vector2 = corners[i]
		var to: Vector2 = corners[(i + 1) % 4]
		var steps := maxi(int(from.distance_to(to) / 22.0), 2)
		for step in steps:
			edge.append(from.lerp(to, float(step) / steps) + Vector2(random.randf_range(-1.8, 1.8), random.randf_range(-1.8, 1.8)))
	canvas.draw_set_transform(shadow)
	canvas.draw_colored_polygon(edge, Color(0, 0, 0, 0.42))
	canvas.draw_set_transform(Vector2.ZERO)
	canvas.draw_colored_polygon(edge, color)
	edge.append(edge[0])
	canvas.draw_polyline(edge, Color(0.35, 0.18, 0.06, 0.22), 9.0, true)
	canvas.draw_polyline(edge, INK, 3.0, true)


# Placa escura de madeira para botões: a textura da própria mesa, bem escurecida, com filete por dentro.
# `marked` acende o filete e põe dois losangos nas pontas (opção selecionada).
static func draw_plate(canvas: CanvasItem, rect: Rect2, accent: Color, lift: float, marked: bool, dim: bool) -> void:
	canvas.draw_rect(Rect2(rect.position + Vector2(3, 4) + Vector2(2, 3) * lift, rect.size), Color(0, 0, 0, 0.5))
	var wood: Texture2D = _font("wood", func() -> Texture2D: return load("res://art/fundo/mesa.png"))
	var region := Rect2(Vector2(fposmod(rect.size.x * 37.0, 900.0), fposmod(rect.size.y * 53.0, 600.0)), rect.size * 1.6)
	var shade := 0.3 if dim else 0.5 + 0.18 * lift
	canvas.draw_texture_rect_region(wood, rect, region, Color(shade, shade * 0.93, shade * 0.86))
	canvas.draw_rect(rect, Color(0.02, 0.01, 0.0), false, 2.0)
	var rule := Color(accent, (0.75 if marked else 0.4) * (0.4 if dim else 1.0))
	canvas.draw_rect(rect.grow(-4), rule, false, 1.0)
	if marked and not dim:
		for x in [rect.position.x + 11, rect.end.x - 11]:
			var at := Vector2(x, rect.get_center().y)
			canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -4), at + Vector2(3.5, 0), at + Vector2(0, 4), at + Vector2(-3.5, 0)]), accent)


# Duas setas de cera dos lados de `center`: o controle que o teclado está ajustando.
static func draw_chevrons(canvas: CanvasItem, center: Vector2, gap: float) -> void:
	for side in [-1.0, 1.0]:
		var x: float = center.x + gap * side
		canvas.draw_polyline(PackedVector2Array([Vector2(x - 5 * side, center.y - 8), Vector2(x + 2 * side, center.y), Vector2(x - 5 * side, center.y + 8)]), WAX, 3.0, true)


# Vela de pé em `foot`, com `height` de cera; a chama treme conforme o tempo.
static func draw_candle(canvas: CanvasItem, foot: Vector2, height: float, lit: bool, time: float, index: int) -> void:
	var top := foot.y - height
	canvas.draw_rect(Rect2(foot.x - 8, top, 16, height), Color("efe3c0") if lit else Color("8f836c"))
	canvas.draw_rect(Rect2(foot.x - 8, top, 16, height), INK, false, 2.5)
	canvas.draw_line(Vector2(foot.x, top), Vector2(foot.x, top - 5), INK, 2.0)
	if not lit:
		return
	var flicker := sin(time * 9.0 + index * 1.7) * 1.6
	var base := Vector2(foot.x, top - 6)
	canvas.draw_circle(base + Vector2(0, -6), 14.0 + flicker, Color(1.0, 0.65, 0.15, 0.22))
	canvas.draw_colored_polygon(PackedVector2Array([base + Vector2(flicker, -17), base + Vector2(6, -4), base + Vector2(0, 2), base + Vector2(-6, -4)]), Color("d9591c"))
	canvas.draw_circle(base + Vector2(0, -3), 3.0, Color("ffd76a"))


# Coloca uma folha de papel atrás de um controle qualquer.
static func back_with_paper(control: Control, color := PAPER) -> PaperBack:
	var back := PaperBack.new(color)
	control.add_child(back, false, Node.INTERNAL_MODE_FRONT)
	return back
