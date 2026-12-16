class_name PaperChoice
extends Control

# Escolha entre opções numa tira de papel, com uma seta de cada lado. Setas do teclado, clique ou roda do mouse.
signal changed(index: int)

const ARROW := 30.0 # largura da área de cada seta

var options: Array = []
var translated := true # os nomes dos idiomas aparecem como são
var index := 0:
	set(value):
		index = value
		queue_redraw()
var enabled := true:
	set(value):
		enabled = value
		focus_mode = Control.FOCUS_ALL if value else Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if value else Control.CURSOR_ARROW
		modulate.a = 1.0 if value else 0.5
var _back: PaperBack
var _side := 0 # a seta sob o mouse: -1, 1 ou 0


func _init(names: Array, wide := 216.0) -> void:
	options = names
	custom_minimum_size = Vector2(wide, 36)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	enabled = true
	_back = UiStyle.back_with_paper(self, UiStyle.PAPER)
	_back.slim = true
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	mouse_exited.connect(func() -> void:
		_side = 0
		queue_redraw())


func _gui_input(event: InputEvent) -> void:
	if not enabled:
		return
	if event.is_action_pressed("ui_left"):
		_step(-1)
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("ui_accept"):
		_step(1)
	elif event is InputEventMouseMotion:
		var side := -1 if event.position.x < size.x / 2 else 1
		if side != _side:
			_side = side
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_step(-1 if event.position.x < size.x / 2 else 1)


func _step(by: int) -> void:
	accept_event()
	index = posmod(index + by, options.size())
	changed.emit(index)


func _draw() -> void:
	_back.color = UiStyle.PAPER.lightened(0.12 if has_focus() else 0.0)
	_back.queue_redraw()
	if options.is_empty():
		return
	var text: String = Idioma.t(options[index]) if translated else String(options[index])
	var font := UiStyle.title_font()
	var width := size.x - ARROW * 2
	var font_size := Idioma.fit(font, text, width, 19)
	draw_string(font, Vector2(ARROW, size.y / 2 + font_size * 0.34), text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, UiStyle.INK)
	for side: int in [-1, 1]:
		var tip := Vector2(size.x / 2 + side * (size.x / 2 - 11), size.y / 2)
		var tone := UiStyle.WAX if has_focus() or _side == side else Color(UiStyle.INK, 0.55)
		draw_polyline(PackedVector2Array([tip + Vector2(-7 * side, -7), tip, tip + Vector2(-7 * side, 7)]), tone, 3.0, true)
