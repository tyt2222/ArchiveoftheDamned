class_name SealToggle
extends Control

# Caixa de marcar: ligada, recebe um lacre de cera.
signal changed(on: bool)

var on := false:
	set(value):
		on = value
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(48, 44)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_ALL
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		on = not on
		changed.emit(on)
		accept_event()
		return
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	on = not on
	changed.emit(on)
	accept_event()


func _draw() -> void:
	var center := Vector2(24, 22)
	if not on: # com o lacre, os cantos da caixa apareceriam por trás da cera
		draw_rect(Rect2(center - Vector2(15, 15), Vector2(30, 30)), UiStyle.INK, false, 3.0)
	if has_focus():
		UiStyle.draw_chevrons(self, center, 34)
	if not on:
		return
	var wax := PackedVector2Array()
	for i in 18:
		wax.append(center + Vector2.from_angle(i * TAU / 18) * (21 if i % 2 == 0 else 18))
	draw_colored_polygon(wax, UiStyle.WAX)
	draw_arc(center, 13, 0.0, TAU, 24, Color("c0654c"), 2.0, true)
	draw_polyline(PackedVector2Array([center + Vector2(-7, 0), center + Vector2(-2, 6), center + Vector2(8, -6)]), UiStyle.CHALK, 3.5, true)
