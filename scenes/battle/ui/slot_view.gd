class_name SlotView
extends Control

# Espaço tracejado, com traço irregular, onde uma carta pode ser colocada.
const IDLE := Color("b39c74")
const VALID := Color("c8e06a")
const CORNER := 12.0
const WOBBLE := 1.8

var text := ""
var highlighted := false:
	set(value):
		highlighted = value
		queue_redraw()


func _init(label := "") -> void:
	text = label
	mouse_filter = Control.MOUSE_FILTER_IGNORE


# Contorno de cantos arredondados com um leve tremido, como desenhado à mão.
func _outline() -> PackedVector2Array:
	var random := RandomNumberGenerator.new()
	random.seed = hash(position)
	var inner := Rect2(Vector2(CORNER, CORNER), size - Vector2(CORNER, CORNER) * 2)
	var centers := [inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]
	var points := PackedVector2Array()
	for corner in 4:
		for step in 5:
			var angle := PI + corner * PI / 2 + step * PI / 8
			var jitter := Vector2(random.randf_range(-WOBBLE, WOBBLE), random.randf_range(-WOBBLE, WOBBLE))
			points.append(centers[corner] + Vector2.from_angle(angle) * CORNER + jitter)
	points.append(points[0])
	return points


func _draw() -> void:
	var color := VALID if highlighted else IDLE
	var points := _outline()
	for i in points.size() - 1:
		if highlighted and Settings.color_signs: # traço cheio e grosso, para não depender do verde
			draw_line(points[i], points[i + 1], color, 6.0)
		else:
			draw_dashed_line(points[i], points[i + 1], color, 3.0 if highlighted else 2.0, 9.0)
	var font := UiStyle.title_font(0.2)
	var lines := Idioma.t(text).split("\n")
	for i in lines.size():
		var y := size.y / 2 + (i - (lines.size() - 1) / 2.0) * 20 + 5
		var fitted := Idioma.fit(font, lines[i], size.x - 6, 19)
		# Um contorno de papel escuro por baixo: o nome continua legível sobre qualquer madeira, tecido ou terreno.
		draw_string_outline(font, Vector2(0, y), lines[i], HORIZONTAL_ALIGNMENT_CENTER, size.x, fitted, 5, Color(0.08, 0.05, 0.03, 0.85))
		draw_string(font, Vector2(0, y), lines[i], HORIZONTAL_ALIGNMENT_CENTER, size.x, fitted, color.lightened(0.12))
