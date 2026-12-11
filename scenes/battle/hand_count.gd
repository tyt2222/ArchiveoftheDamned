class_name HandCount
extends Control

# Etiqueta ao lado do nome do rival: um leque de cartas e quantas ele tem na mão.
const SIZE := Vector2(70, 34)
const CARD := Rect2(-6, -18, 12, 17)
const FAN := [-0.38, 0.0, 0.38]

var _source: Callable
var _count := -1


func _init(source: Callable) -> void:
	_source = source
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	var now: int = _source.call()
	if now != _count:
		_count = now
		queue_redraw()


func _draw() -> void:
	UiStyle.draw_paper(self, Rect2(Vector2.ZERO, SIZE), UiStyle.PAPER, 23, Vector2(3, 5))
	for turn: float in FAN:
		draw_set_transform(Vector2(22, 28), turn)
		draw_rect(CARD, UiStyle.PAPER)
		draw_rect(CARD, UiStyle.INK, false, 1.5)
	draw_set_transform(Vector2.ZERO)
	draw_string(UiStyle.title_font(0.6), Vector2(38, 25), str(_count), HORIZONTAL_ALIGNMENT_CENTER, 26, 22, UiStyle.INK)
