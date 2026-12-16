extends Control

# Cinco lacres ao lado de cada mão: um por dedo. O lacre vai sumindo conforme o dedo é ferido.
const GAP := 27.0
const RADIUS := 10.0

var resist := 3
var life := 15:
	set(value):
		life = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	for i in 5:
		var at := Vector2(i * GAP, 0.0)
		var part := clampf(float(life - i * resist) / resist, 0.0, 1.0)
		draw_circle(at + Vector2(2, 3), RADIUS + 1.0, Color(0, 0, 0, 0.45))
		draw_circle(at, RADIUS, Color("2a1c14"))
		if part >= 1.0:
			draw_circle(at, RADIUS, UiStyle.WAX)
		elif part > 0.0:
			var slice := PackedVector2Array([at])
			for step in 25:
				slice.append(at + Vector2.from_angle(-PI / 2 + TAU * part * step / 24.0) * RADIUS)
			draw_colored_polygon(slice, UiStyle.WAX)
		draw_arc(at, RADIUS, 0.0, TAU, 32, Color("e8c88a", 0.75), 1.6, true)
