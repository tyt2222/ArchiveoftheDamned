class_name PaperBack
extends Control

# Fundo de papel desenhado atrás do controle que o contém.
var color: Color
var offset := Vector2.ZERO


func _init(paper := UiStyle.PAPER) -> void:
	color = paper
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true
	set_anchors_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)


func _draw() -> void:
	UiStyle.draw_paper(self, Rect2(offset, size), color, int(size.x * 7 + size.y), Vector2(5, 7) - offset)
