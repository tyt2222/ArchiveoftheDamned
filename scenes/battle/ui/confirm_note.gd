class_name ConfirmNote
extends Control

# Bilhete de confirmação sobre a mesa.
signal answered(yes: bool)

const SHEET := Rect2(380, 250, 520, 210)

var _title: String
var _text: String
var _cancel: PaperButton


func _init(title: String, text: String, yes: String) -> void:
	_title = Idioma.t(title)
	_text = Idioma.t(text)
	size = Vector2(1280, 720)
	z_index = 8
	mouse_filter = Control.MOUSE_FILTER_STOP
	_add_button(yes, Color("c08a3c"), 406, true)
	_cancel = _add_button("Cancelar", UiStyle.PAPER, 650, false)


# No teclado, a escolha segura vem marcada e Esc cancela.
func _ready() -> void:
	_cancel.grab_focus()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		answered.emit(false)


func _add_button(text: String, tone: Color, x: float, value: bool) -> PaperButton:
	var button := PaperButton.new(text, tone)
	button.focus_mode = Control.FOCUS_ALL
	button.position = Vector2(x, 386)
	button.size = Vector2(224, 52)
	button.pressed.connect(func() -> void: answered.emit(value))
	add_child(button)
	return button


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.01, 0.0, 0.6))
	UiStyle.draw_paper(self, SHEET, UiStyle.PAPER, 53, Vector2(8, 11))
	draw_string(UiStyle.title_font(0.7), Vector2(SHEET.position.x, 296), _title, HORIZONTAL_ALIGNMENT_CENTER, SHEET.size.x, Idioma.fit(UiStyle.title_font(0.7), _title, SHEET.size.x - 30, 30), UiStyle.INK)
	draw_multiline_string(UiStyle.text_font(), Vector2(SHEET.position.x + 30, 334), _text, HORIZONTAL_ALIGNMENT_CENTER, SHEET.size.x - 60, Idioma.fit_lines(UiStyle.text_font(), _text, SHEET.size.x - 60, 21, 2), 2, UiStyle.INK)
