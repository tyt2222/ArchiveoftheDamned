class_name TableLight
extends ColorRect

# A luz da mesa: tudo fica na penumbra, menos em volta das velas e dos pontos que a cena indica.
const SHADER := preload("res://scripts/table/table_light.gdshader")
const MAX_LIGHTS := 8
const WARM := Color(1.0, 0.72, 0.4)

var _material := ShaderMaterial.new()
var _time := 0.0
var _ambient := 0.3
var _warm := WARM # cor das luzes que não pedem outra


func _init(ambient := 0.3) -> void:
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = Color.WHITE
	_material.shader = SHADER
	_ambient = ambient
	_material.set_shader_parameter("ambient", Color(ambient * 1.05, ambient * 0.92, ambient * 0.85))
	material = _material
	set_lights([])


func _process(delta: float) -> void:
	_time += delta
	_material.set_shader_parameter("time", _time)


# Clima da tela (ver Mood): tom da penumbra e cor das luzes.
func set_mood(ambient_tint: Color, lamp: Color) -> void:
	_warm = lamp
	_material.set_shader_parameter("ambient", Color(_ambient * ambient_tint.r, _ambient * ambient_tint.g, _ambient * ambient_tint.b))


# Cada luz: {at: Vector2, radius: float, strength: float, tint: Color}.
func set_lights(points: Array) -> void:
	var spots := PackedVector4Array()
	var tints := PackedVector4Array()
	for i in MAX_LIGHTS:
		if i < points.size():
			var point: Dictionary = points[i]
			var at: Vector2 = point["at"]
			spots.append(Vector4(at.x, at.y, point["radius"], point.get("strength", 1.0)))
			var tint: Color = point.get("tint", _warm)
			tints.append(Vector4(tint.r, tint.g, tint.b, 1.0))
		else:
			spots.append(Vector4())
			tints.append(Vector4())
	_material.set_shader_parameter("count", mini(points.size(), MAX_LIGHTS))
	_material.set_shader_parameter("lights", spots)
	_material.set_shader_parameter("tints", tints)
