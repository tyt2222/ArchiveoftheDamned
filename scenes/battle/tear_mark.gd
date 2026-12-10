class_name TearMark
extends Node2D

# Rasgo no papel onde o golpe acertou; some sozinho.
const LIFE := 0.7

var _points := PackedVector2Array()
var _age := 0.0


func _init(length: float) -> void:
	z_index = 3
	var from := Vector2(-0.38, -0.5) * length
	var to := Vector2(0.38, 0.5) * length
	var side := (to - from).normalized().orthogonal()
	for i in 9:
		var jag := 0.0 if i == 0 or i == 8 else randf_range(4.0, 9.0) * (1.0 if i % 2 == 0 else -1.0)
		_points.append(from.lerp(to, i / 8.0) + side * jag)


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFE:
		queue_free()
	queue_redraw()


func _draw() -> void:
	# O rasgo se abre rápido, fica um instante e desbota.
	var open := clampf(_age / 0.07, 0.0, 1.0)
	var fade := 1.0 - smoothstep(0.35, LIFE, _age)
	var shown := _points.slice(0, maxi(int(_points.size() * open), 2))
	draw_polyline(shown, Color(0.1, 0.05, 0.02, 0.9 * fade), 11.0, true)
	draw_polyline(shown, Color(0.96, 0.9, 0.76, fade), 5.0, true)
	draw_polyline(shown, Color(0.35, 0.08, 0.05, fade), 1.5, true)
