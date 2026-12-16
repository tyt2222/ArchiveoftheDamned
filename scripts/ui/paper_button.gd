class_name PaperButton
extends Button

# Botão em forma de etiqueta de papel: levanta ao passar o mouse e afunda ao clicar.
# Deslocamento do papel e do texto em cada estado.
const HOVER := Vector2(-1, -2)
const PRESSED := Vector2(3, 4)

var _tone: Color
var _back: PaperBack


func _init(label := "", tone := UiStyle.PAPER, ink := UiStyle.INK, font_size := 22) -> void:
	text = label
	_tone = tone
	focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var shift := Vector2.ZERO
		if state == "hover":
			shift = HOVER
		elif state.ends_with("pressed"):
			shift = PRESSED
		var style := StyleBoxEmpty.new()
		style.content_margin_left = 14 + shift.x
		style.content_margin_right = 14 - shift.x
		style.content_margin_top = 6 + shift.y
		style.content_margin_bottom = 6 - shift.y
		add_theme_stylebox_override(state, style)
	add_theme_font_override("font", UiStyle.title_font())
	add_theme_font_size_override("font_size", font_size)
	for kind in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		add_theme_color_override(kind, ink)
	add_theme_color_override("font_disabled_color", Color(0.12, 0.08, 0.05, 0.55))
	_back = UiStyle.back_with_paper(self, tone)
	_back.slim = true
	draw.connect(_update_paper)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	# Nos menus que aceitam teclado, o mouse e as setas marcam a mesma opção.
	mouse_entered.connect(func() -> void:
		if focus_mode != Control.FOCUS_NONE and not disabled:
			grab_focus())


func tone(color: Color) -> void:
	_tone = color
	queue_redraw()


func _update_paper() -> void:
	_back.color = _tone
	_back.offset = Vector2.ZERO
	_back.lift = 0.0
	_back.marked = has_focus() and not disabled
	match get_draw_mode():
		DRAW_NORMAL:
			if _back.marked:
				_back.color = _tone.lightened(0.08)
		DRAW_HOVER:
			_back.color = _tone.lightened(0.12)
			_back.offset = HOVER
			_back.lift = 1.0
			_back.marked = true
		DRAW_PRESSED, DRAW_HOVER_PRESSED:
			_back.color = _tone.darkened(0.12)
			_back.offset = PRESSED
		DRAW_DISABLED:
			_back.color = Color(_tone.lerp(Color("8a7d68"), 0.4), 0.6)
	_back.queue_redraw()
