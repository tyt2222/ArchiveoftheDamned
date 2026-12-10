class_name CandleRow
extends Control

# Volume em velas: quantas mais acesas, mais alto.
signal changed(level: int)

const COUNT := 5
const STEP := 40.0

var level := COUNT:
	set(value):
		level = value
		queue_redraw()

var _time := 0.0


func _init() -> void:
	custom_minimum_size = Vector2(STEP * COUNT, 58)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_ALL


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		level = clampi(level + (1 if event.is_action_pressed("ui_right") else -1), 0, COUNT)
		changed.emit(level)
		accept_event()
		return
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	var picked := clampi(int(click.position.x / STEP) + 1, 1, COUNT)
	# Clicar de novo na única vela acesa apaga tudo.
	level = 0 if picked == 1 and level == 1 else picked
	changed.emit(level)
	accept_event()


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_time += delta
		queue_redraw()


func _draw() -> void:
	if has_focus():
		UiStyle.draw_chevrons(self, Vector2(size.x / 2, 36), size.x / 2 + 10)
	for i in COUNT:
		var height := 22.0 + i * 4.0 # as velas crescem para a direita
		UiStyle.draw_candle(self, Vector2(STEP * i + STEP / 2, 56), height, i < level, _time, i)
