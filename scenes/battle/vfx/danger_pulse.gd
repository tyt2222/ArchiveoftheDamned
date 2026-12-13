class_name DangerPulse
extends ColorRect

# O monte está acabando: um coração batendo nas bordas da tela.
signal beat

const SHADER := preload("res://scenes/battle/vfx/danger_pulse.gdshader")

var level := 0.0 # 0 desliga; 1 é o aperto máximo
var period := 1.25 # segundos entre as batidas

var _shown := 0.0
var _since := 10.0
var _material := ShaderMaterial.new()


func _init() -> void:
	position = Vector2(-24, -24)
	size = Vector2(1328, 768)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 4
	visible = false
	_material.shader = SHADER
	material = _material


func _process(delta: float) -> void:
	_shown = move_toward(_shown, level, delta * 1.5)
	visible = _shown > 0.001
	_since += delta
	if level > 0.0 and _since >= period:
		_since = 0.0
		beat.emit()
	# Duas pancadas: a forte e, logo depois, a fraca.
	var pulse := exp(-_since * 7.0)
	if _since > 0.24:
		pulse += 0.6 * exp(-(_since - 0.24) * 8.0)
	_material.set_shader_parameter("strength", _shown)
	_material.set_shader_parameter("pulse", minf(pulse, 1.0))
