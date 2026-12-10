class_name PaperBack
extends Control

# Fundo de papel desenhado atrás do controle que o contém.
var color: Color
var offset := Vector2.ZERO
var slim := false # estilo de botão: ver UiStyle.draw_tag
var lift := 0.0
var marked := false


func _init(paper := UiStyle.PAPER) -> void:
	color = paper
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true
	set_anchors_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)


func _draw() -> void:
	if slim:
		UiStyle.draw_tag(self, Rect2(offset, size), color, int(size.x * 7 + size.y), lift, marked)
		return
	UiStyle.draw_paper(self, Rect2(offset, size), color, int(size.x * 7 + size.y), Vector2(5, 7) - offset)
