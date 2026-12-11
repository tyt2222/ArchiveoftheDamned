class_name MenuCard
extends Button

# Ficha de arquivo pautada, usada como opção na tela de título.
# Marcada (mouse ou teclado), ela desliza para fora da pilha, como puxada de uma gaveta.
const WIDTH := 360.0
const PAPER := Color("e8d9b5")
const RULE := Color(0.44, 0.53, 0.64, 0.3)

var title_text: String
var note: String
var number: int
var sealed := false # leva um lacre de cera: a opção principal
var danger := false # título em vermelho

var _lift := 0.0


func _init(title: String, note_text := "", index := 1) -> void:
	title_text = title
	note = note_text
	number = index
	text = ""
	custom_minimum_size = Vector2(WIDTH, 88.0 if not note.is_empty() else 62.0)
	size = custom_minimum_size
	pivot_offset = size / 2
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	mouse_entered.connect(func() -> void:
		if not disabled:
			grab_focus())


func _process(delta: float) -> void:
	var goal := 1.0 if has_focus() else 0.0
	if _lift != goal:
		_lift = move_toward(_lift, goal, delta * 6.0)
		queue_redraw()


func _draw() -> void:
	var eased := 1.0 - pow(1.0 - _lift, 3.0)
	var pull := Vector2(-16.0, -2.0) * eased
	if get_draw_mode() == DRAW_PRESSED or get_draw_mode() == DRAW_HOVER_PRESSED:
		pull += Vector2(2, 3)
	var rect := Rect2(pull, size)
	draw_rect(Rect2(pull + Vector2(4, 6) + Vector2(4, 5) * eased, size), Color(0, 0, 0, 0.35 + 0.12 * eased))
	draw_rect(rect, PAPER.lightened(0.05 * eased))
	# Manchas de tempo, sempre as mesmas para a mesma ficha.
	var random := RandomNumberGenerator.new()
	random.seed = number * 977
	for i in 5:
		var at := rect.position + Vector2(random.randf_range(20, size.x - 20), random.randf_range(8, size.y - 8))
		draw_circle(at, random.randf_range(8, 26), Color(0.55, 0.38, 0.15, 0.05))
	# Cabeçalho acima da linha vermelha; pauta azul embaixo; margem à esquerda.
	var header := 38.0
	draw_line(rect.position + Vector2(4, header), rect.position + Vector2(size.x - 4, header), Color(UiStyle.WAX, 0.55), 1.5)
	var y := header + 14.0
	while y < size.y - 4.0:
		draw_line(rect.position + Vector2(4, y), rect.position + Vector2(size.x - 4, y), RULE, 1.0)
		y += 14.0
	draw_line(rect.position + Vector2(40, 4), rect.position + Vector2(40, size.y - 4), Color(UiStyle.WAX, 0.3), 1.0)
	draw_rect(rect, Color(UiStyle.INK, 0.55), false, 1.2)

	var ink := UiStyle.WAX if danger else UiStyle.INK
	draw_string(UiStyle.typed_font(), rect.position + Vector2(9, 29), "%02d" % number, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(UiStyle.INK, 0.5))
	var heading := Idioma.t(title_text)
	draw_string(UiStyle.title_font(0.5), rect.position + Vector2(52, 30), heading, HORIZONTAL_ALIGNMENT_LEFT, -1, Idioma.fit(UiStyle.title_font(0.5), heading, size.x - 96, 27), ink)
	if not note.is_empty():
		var small := Idioma.t(note)
		draw_string(UiStyle.typed_font(), rect.position + Vector2(52, header + 37), small, HORIZONTAL_ALIGNMENT_LEFT, size.x - 96, Idioma.fit(UiStyle.typed_font(), small, size.x - 96, 14), Color(UiStyle.INK, 0.8))
	if sealed:
		_draw_seal(rect.position + Vector2(size.x - 34, size.y / 2))
	elif eased > 0.01:
		# Seta de tinta apontando a opção marcada.
		var tip := rect.position + Vector2(size.x - 24, 20)
		draw_colored_polygon(PackedVector2Array([tip + Vector2(-9, -7), tip, tip + Vector2(-9, 7)]), Color(UiStyle.WAX, eased))


func _draw_seal(at: Vector2) -> void:
	var wax := PackedVector2Array()
	for i in 20:
		wax.append(at + Vector2.from_angle(i * TAU / 20) * (19.0 if i % 2 == 0 else 16.0))
	draw_set_transform(Vector2(2, 3))
	draw_colored_polygon(wax, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2.ZERO)
	draw_colored_polygon(wax, UiStyle.WAX)
	draw_arc(at, 12, 0.0, TAU, 24, Color("c0654c"), 2.0, true)
	draw_circle(at + Vector2(0, -3), 3.5, UiStyle.CHALK)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-2, -2), at + Vector2(2, -2), at + Vector2(4, 7), at + Vector2(-4, 7)]), UiStyle.CHALK)
