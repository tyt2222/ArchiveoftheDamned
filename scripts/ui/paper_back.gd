class_name PaperBack
extends Control

# Fundo de papel desenhado atrás do controle que o contém.
var color: Color
var offset := Vector2.ZERO
var plate := false # estilo de botão: ver UiStyle.draw_plate
var lift := 0.0
var marked := false
var dim := false


func _init(paper := UiStyle.PAPER) -> void:
	color = paper
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true
	set_anchors_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)


func _draw() -> void:
	if plate:
		UiStyle.draw_plate(self, Rect2(offset, size), color, lift, marked, dim)
		return
	UiStyle.draw_paper(self, Rect2(offset, size), color, int(size.x * 7 + size.y), Vector2(5, 7) - offset)
