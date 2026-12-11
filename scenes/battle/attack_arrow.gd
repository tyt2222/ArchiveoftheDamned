class_name AttackArrow
extends Control

# Seta puxada da carta que ataca até o mouse; sobre um alvo válido, fecha uma mira nele.
const INK := Color("1b120c")
const IDLE := Color("d9bd8c")
const LOCKED := Color("b8392a")
const STEPS := 24
const HEAD := 24.0

var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _locked := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 6
	visible = false


func point(from: Vector2, to: Vector2, locked: bool) -> void:
	_from = from
	_to = to
	_locked = locked
	visible = from.distance_to(to) > HEAD * 2
	queue_redraw()


func _draw() -> void:
	var color := LOCKED if _locked else IDLE
	# Um arco, como um golpe tomando impulso.
	var side := (_to - _from).orthogonal().normalized()
	if side.x > 0.0:
		side = -side
	var bend := (_from + _to) / 2 + side * _from.distance_to(_to) * 0.18
	var path := PackedVector2Array()
	for i in STEPS + 1:
		var t := float(i) / STEPS
		path.append(_from.lerp(bend, t).lerp(bend.lerp(_to, t), t))
	var along := (_to - bend).normalized()
	var base := _to - along * HEAD
	# O traço para onde a ponta começa.
	while path.size() > 2 and path[path.size() - 1].distance_to(_to) < HEAD:
		path.remove_at(path.size() - 1)
	path.append(base)
	var wing := along.orthogonal() * HEAD * 0.7
	var head := PackedVector2Array([_to, base + wing, base - wing])
	draw_polyline(path, INK, 13.0, true)
	draw_polyline(PackedVector2Array([_to, base + wing, base - wing, _to]), INK, 7.0, true)
	draw_polyline(path, color, 7.0, true)
	draw_colored_polygon(head, color)
	if not _locked:
		return
	for layer in [[INK, 9.0], [color, 4.0]]:
		draw_arc(_to, 36.0, 0.0, TAU, 40, layer[0], layer[1], true)
		for i in 4:
			var ray := Vector2.from_angle(i * PI / 2)
			draw_line(_to + ray * 28.0, _to + ray * 48.0, layer[0], layer[1], true)
