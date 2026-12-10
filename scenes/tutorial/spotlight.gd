class_name Spotlight
extends ColorRect

# Foco de luz do tutorial: só o que importa no passo atual fica aceso.
const SHADER := preload("res://scenes/tutorial/spotlight.gdshader")
const DARKNESS := 0.74
const MAX_HOLES := 8

var _targets: Array = []
var _holes: Array = []
var _strength := 0.0
var _material := ShaderMaterial.new()


func _init() -> void:
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material.shader = SHADER
	material = _material


# Cada área começa maior e se fecha sobre o alvo, puxando o olhar.
func focus(areas: Array) -> void:
	_targets = areas.slice(0, MAX_HOLES)
	_holes = []
	for target: Rect2 in _targets:
		_holes.append(target.grow(80))


func clear() -> void:
	_targets = []


func _process(delta: float) -> void:
	var weight := 1.0 - exp(-delta * 9.0)
	_strength = lerpf(_strength, 0.0 if _targets.is_empty() else DARKNESS, weight)
	var values := PackedVector4Array()
	for i in _holes.size():
		if i < _targets.size():
			var now: Rect2 = _holes[i]
			var goal: Rect2 = _targets[i]
			_holes[i] = Rect2(now.position.lerp(goal.position, weight), now.size.lerp(goal.size, weight))
		var hole: Rect2 = _holes[i]
		values.append(Vector4(hole.position.x, hole.position.y, hole.size.x, hole.size.y))
	var amount := values.size()
	values.resize(MAX_HOLES)
	_material.set_shader_parameter("holes", values)
	_material.set_shader_parameter("count", amount)
	_material.set_shader_parameter("strength", _strength if _strength > 0.01 else 0.0)
