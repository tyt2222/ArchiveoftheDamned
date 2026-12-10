class_name PaperButton
extends Button

# Botão em placa escura de madeira, com letra condensada: levanta ao passar o mouse e afunda ao clicar.
# `tone` escolhe o papel do botão: dourado = ação principal, vermelho = perigo, o resto = secundário.
# Deslocamento da placa e do texto em cada estado.
const HOVER := Vector2(-1, -2)
const PRESSED := Vector2(3, 4)
const PRIMARY := Color("c08a3c")
const DANGER := Color("b4705a")
# [filete, letra] de cada papel.
const LOOKS := {
	&"primary": [Color("d9a548"), Color("f3e4bd")],
	&"secondary": [Color("b9a57c"), Color("d9c8a0")],
	&"danger": [Color("c0654c"), Color("e8907a")],
}

var _accent: Color
var _back: PaperBack


func _init(label := "", tone := UiStyle.PAPER, ink := UiStyle.INK, font_size := 22) -> void:
	text = label.to_upper()
	var look := &"secondary"
	if tone == PRIMARY:
		look = &"primary"
	elif tone == DANGER or ink == UiStyle.WAX:
		look = &"danger"
	_accent = LOOKS[look][0]
	var letter: Color = LOOKS[look][1]
	focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var shift := Vector2.ZERO
		if state == "hover":
			shift = HOVER
		elif state.ends_with("pressed"):
			shift = PRESSED
		var style := StyleBoxEmpty.new()
		style.content_margin_left = 16 + shift.x
		style.content_margin_right = 16 - shift.x
		style.content_margin_top = 5 + shift.y
		style.content_margin_bottom = 7 - shift.y
		add_theme_stylebox_override(state, style)
	add_theme_font_override("font", UiStyle.button_font())
	add_theme_font_size_override("font_size", font_size)
	for kind in ["font_color", "font_pressed_color", "font_focus_color"]:
		add_theme_color_override(kind, letter)
	for kind in ["font_hover_color", "font_hover_pressed_color"]:
		add_theme_color_override(kind, letter.lightened(0.25))
	add_theme_color_override("font_disabled_color", Color(letter, 0.3))
	_back = UiStyle.back_with_paper(self, _accent)
	_back.plate = true
	draw.connect(_update_paper)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	# Nos menus que aceitam teclado, o mouse e as setas marcam a mesma opção.
	mouse_entered.connect(func() -> void:
		if focus_mode != Control.FOCUS_NONE and not disabled:
			grab_focus())


func _update_paper() -> void:
	_back.color = _accent
	_back.offset = Vector2.ZERO
	_back.lift = 0.0
	_back.dim = false
	_back.marked = has_focus() and not disabled
	match get_draw_mode():
		DRAW_HOVER:
			_back.offset = HOVER
			_back.lift = 1.0
			_back.marked = true
		DRAW_PRESSED, DRAW_HOVER_PRESSED:
			_back.offset = PRESSED
			_back.lift = -0.4
		DRAW_DISABLED:
			_back.dim = true
	_back.queue_redraw()
