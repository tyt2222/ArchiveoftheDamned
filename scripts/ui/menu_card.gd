class_name MenuCard
extends Button

# Pedaço de folha rasgada, usado como opção na tela de título (ver TornPage).
# Marcado (mouse ou teclado), ele desliza para fora da folha, como puxado do resto.
const PAPER := Color("e8d9b5")
const RULE := Color(0.44, 0.53, 0.64, 0.3)
const PAD := 24.0 # folga em volta do pedaço, para a sombra e o deslize caberem

var title_text: String
var note: String
var number: int
var sealed := false # leva um lacre de cera: a opção principal
var danger := false # título em vermelho
var slide := Vector2(-14.0, 0.0) # para onde o pedaço marcado desliza: sempre para fora da folha, nunca por cima de outro

var _poly: PackedVector2Array # o pedaço, em coordenadas do botão
var _origin: Vector2 # onde o canto de cima da folha cai, no botão
var _lift := 0.0
var _by_mouse := false # o foco veio do mouse


# `shape` vem de TornPage.layout, com a folha começando em (0, 0); `sheet_at` é onde a folha fica na tela.
func _init(title: String, note_text: String, index: int, shape: PackedVector2Array, sheet_at: Vector2) -> void:
	title_text = title
	note = note_text
	number = index
	text = ""
	var inset := Geometry2D.offset_polygon(shape, -4.5) # uma fresta entre os pedaços
	if not inset.is_empty():
		shape = inset[0]
	var box := Rect2(shape[0], Vector2.ZERO)
	for point in shape:
		box = box.expand(point)
	position = sheet_at + box.position - Vector2(PAD, PAD)
	size = box.size + Vector2(PAD, PAD) * 2
	custom_minimum_size = size
	_origin = box.position - Vector2(PAD, PAD)
	_poly = PackedVector2Array()
	for point in shape:
		_poly.append(point - _origin)
	pivot_offset = size / 2
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	# O mouse marca o pedaço ao passar e solta quando sai; o foco vindo do teclado fica até as setas o tirarem.
	mouse_entered.connect(func() -> void:
		if not disabled and not has_focus():
			_by_mouse = true
			grab_focus())
	mouse_exited.connect(func() -> void:
		if _by_mouse and has_focus():
			release_focus()
		_by_mouse = false)
	focus_exited.connect(func() -> void: _by_mouse = false)


# Só o papel recebe o mouse, não o retângulo em volta.
func _has_point(point: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(point, _poly)


func _process(delta: float) -> void:
	var goal := 1.0 if has_focus() else 0.0
	if _lift != goal:
		_lift = move_toward(_lift, goal, delta * 6.0)
		queue_redraw()


# Onde o papel de fato está: corta o pedaço com uma linha e devolve o trecho que cai dentro dele.
func _cut(from: Vector2, to: Vector2) -> Rect2:
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for part in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([from, to]), _poly):
		for point in part:
			low = low.min(point)
			high = high.max(point)
	return Rect2(low, high - low) if low.x != INF else Rect2()


# O espaço seguro para o título e a nota: começa onde a borda esquerda mais avança nas linhas do texto, para o texto
# não cair no rasgo, e acaba onde a borda direita mais recua. A linha de base fica abaixo da borda de cima mais baixa.
func _text_box(top: float, bottom: float) -> Rect2:
	var left := -INF
	var right := INF
	var y := top
	while y <= bottom:
		var cut := _cut(Vector2(-8, y), Vector2(size.x + 8, y))
		if cut.size.x > 0.0:
			left = maxf(left, cut.position.x)
			right = minf(right, cut.end.x)
		y += 5.0
	if left == -INF: # nenhuma linha do texto cai no papel: usa a caixa do pedaço
		return Rect2(PAD + 16.0, top + 4.0, size.x - PAD * 2 - 32.0, 0.0)
	var start := left + 16.0
	var ceiling := top
	var x := start
	while x <= minf(start + 120.0, right - 16.0):
		var cut := _cut(Vector2(x, -8), Vector2(x, size.y + 8))
		if cut.size.y > 0.0:
			ceiling = maxf(ceiling, cut.position.y)
		x += 6.0
	return Rect2(start, ceiling, right - 16.0 - start, 0.0)


func _draw() -> void:
	var eased := 1.0 - pow(1.0 - _lift, 3.0)
	var pull := slide * eased
	if get_draw_mode() == DRAW_PRESSED or get_draw_mode() == DRAW_HOVER_PRESSED:
		pull += Vector2(2, 3)
	draw_set_transform(pull)
	var shadow := PackedVector2Array()
	for point in _poly:
		shadow.append(point + Vector2(4, 6) + Vector2(4, 5) * eased)
	draw_colored_polygon(shadow, Color(0, 0, 0, 0.35 + 0.12 * eased))
	draw_colored_polygon(_poly, PAPER.lightened(0.05 * eased))
	# Manchas de tempo e a pauta azul, que continua de um pedaço para o outro (as linhas estão na folha, não no pedaço).
	var random := RandomNumberGenerator.new()
	random.seed = number * 977
	var box := Rect2(_poly[0], Vector2.ZERO)
	for point in _poly:
		box = box.expand(point)
	for i in 4:
		var at := box.position + Vector2(random.randf_range(0.1, 0.9) * box.size.x, random.randf_range(0.1, 0.9) * box.size.y)
		draw_circle(at, random.randf_range(10, 28), Color(0.55, 0.38, 0.15, 0.05))
	var line_y := ceilf((box.position.y + _origin.y) / 14.0) * 14.0 - _origin.y
	while line_y < box.end.y:
		for part in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([Vector2(box.position.x - 4, line_y), Vector2(box.end.x + 4, line_y)]), _poly):
			if part.size() == 2 and part[0].distance_to(part[1]) > 12.0:
				draw_line(part[0] + Vector2(4, 0), part[1] - Vector2(4, 0), RULE, 1.0)
		line_y += 14.0
	var outline := _poly.duplicate()
	outline.append(_poly[0])
	draw_polyline(outline, Color(UiStyle.INK, 0.5), 1.2, true)

	var ink := UiStyle.WAX if danger else UiStyle.INK
	var top_edge := box.position.y
	var area := _text_box(top_edge + 14.0, top_edge + 50.0)
	var text_x := area.position.x
	var base_y := area.position.y + 38.0
	var room := maxf(area.size.x, 40.0)
	var heading := Idioma.t(title_text)
	draw_string(UiStyle.title_font(0.5), Vector2(text_x, base_y), heading, HORIZONTAL_ALIGNMENT_LEFT, -1, Idioma.fit(UiStyle.title_font(0.5), heading, room - (30.0 if sealed else 12.0), 27), ink)
	if not note.is_empty():
		var small := Idioma.t(note)
		draw_string(UiStyle.typed_font(), Vector2(text_x, base_y + 26.0), small, HORIZONTAL_ALIGNMENT_LEFT, room, Idioma.fit(UiStyle.typed_font(), small, room, 14), Color(UiStyle.INK, 0.8))
	if sealed:
		_draw_seal(Vector2(area.end.x - 18.0, base_y - 8.0))
	elif eased > 0.01:
		# Seta de tinta apontando a opção marcada.
		var tip := Vector2(area.end.x + 6.0, base_y - 10.0)
		draw_colored_polygon(PackedVector2Array([tip + Vector2(-9, -7), tip, tip + Vector2(-9, 7)]), Color(UiStyle.WAX, eased))
	draw_set_transform(Vector2.ZERO)


func _draw_seal(at: Vector2) -> void:
	var wax := PackedVector2Array()
	for i in 20:
		wax.append(at + Vector2.from_angle(i * TAU / 20) * (19.0 if i % 2 == 0 else 16.0))
	draw_colored_polygon(PackedVector2Array(wax).duplicate(), UiStyle.WAX)
	draw_arc(at, 12, 0.0, TAU, 24, Color("c0654c"), 2.0, true)
	draw_circle(at + Vector2(0, -3), 3.5, UiStyle.CHALK)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-2, -2), at + Vector2(2, -2), at + Vector2(4, 7), at + Vector2(-4, 7)]), UiStyle.CHALK)
