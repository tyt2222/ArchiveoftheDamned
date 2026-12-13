class_name ActionNote
extends Control

# Bilhete pequeno com as escolhas para uma carta. Clicar fora ou Esc desiste.
signal chosen(action: String) # "" = desistiu

const WIDTH := 200.0
const ROW := 50.0

var _title: String
var _sheet: Rect2


# `options`: [[ação, texto do botão], ...]. `at` é o meio da borda de baixo do bilhete.
func _init(title: String, options: Array, at: Vector2) -> void:
	_title = Idioma.t(title)
	size = Vector2(1280, 720)
	z_index = 8
	mouse_filter = Control.MOUSE_FILTER_STOP
	var height := 44.0 + options.size() * ROW
	var corner := Vector2(clampf(at.x - WIDTH / 2, 10.0, 1270.0 - WIDTH), clampf(at.y - height, 10.0, 710.0 - height))
	_sheet = Rect2(corner, Vector2(WIDTH, height))
	for i in options.size():
		_add_button(options[i][0], options[i][1], corner + Vector2(14, 38 + i * ROW))


func _add_button(action: String, text: String, at: Vector2) -> void:
	var button := PaperButton.new(text, Color("c08a3c"), UiStyle.INK, 18)
	button.focus_mode = Control.FOCUS_ALL
	button.position = at
	button.size = Vector2(WIDTH - 28, 42)
	button.pressed.connect(func() -> void: chosen.emit(action))
	add_child(button)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		chosen.emit("")


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and not _sheet.has_point(event.position):
		accept_event()
		chosen.emit("")


func _draw() -> void:
	UiStyle.draw_paper(self, _sheet, UiStyle.PAPER, 37, Vector2(5, 7))
	draw_string(UiStyle.title_font(0.7), _sheet.position + Vector2(0, 27), _title, HORIZONTAL_ALIGNMENT_CENTER, WIDTH, Idioma.fit(UiStyle.title_font(0.7), _title, WIDTH - 12, 19), UiStyle.INK)
