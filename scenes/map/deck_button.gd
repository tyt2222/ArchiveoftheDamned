class_name DeckButton
extends Control

# O montinho no canto do mapa: abre o baralho.
signal pressed

const CARD := Vector2(44, 62)

var _back: Texture2D
var _over := false


func _init(back: Texture2D) -> void:
	_back = back
	size = Vector2(66, 82)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func() -> void:
		_over = true
		queue_redraw())
	mouse_exited.connect(func() -> void:
		_over = false
		queue_redraw())


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		pressed.emit()


func _draw() -> void:
	var raise := Vector2(0, -4) if _over else Vector2.ZERO
	for i in 3:
		var turn := (i - 1) * (0.2 if _over else 0.13)
		draw_set_transform(size / 2 + raise + Vector2((i - 1) * 6, 0), turn)
		draw_rect(Rect2(-CARD / 2 + Vector2(3, 4), CARD), Color(0, 0, 0, 0.45))
		draw_texture_rect(_back, Rect2(-CARD / 2, CARD), false, Color.WHITE if _over or i == 2 else Color(0.85, 0.82, 0.78))
	draw_set_transform(Vector2.ZERO)
