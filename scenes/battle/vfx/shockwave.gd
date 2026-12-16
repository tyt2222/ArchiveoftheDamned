class_name Shockwave
extends Node2D

# O que uma habilidade lança de uma carta até o alvo. O desenho todo é do shader.
signal arrived

const SHADER := preload("res://scenes/battle/vfx/shockwave.gdshader")
const FLIGHT := 0.32
const BURST := 0.55
const MARGIN := 190.0 # espaço em volta para o estouro caber
# Por habilidade: [miolo, corpo, borda, quanto entorta o ar, grossura]
const STYLES := {
	&"estrondo": [Color(1.0, 0.82, 0.42), Color(0.95, 0.33, 0.02), Color(0.22, 0.03, 0.0), 1.0, 1.0],
	&"emboscada": [Color(0.55, 0.30, 0.45), Color(0.16, 0.05, 0.13), Color(0.02, 0.0, 0.02), 0.8, 1.05],
	&"tiro": [Color(1.0, 0.9, 0.75), Color(0.75, 0.08, 0.06), Color(0.12, 0.0, 0.0), 0.35, 0.55],
	&"fio": [Color(1.0, 0.98, 0.92), Color(0.78, 0.74, 0.68), Color(0.14, 0.12, 0.12), 0.5, 0.6],
	&"susto": [Color(0.72, 0.86, 0.86), Color(0.17, 0.38, 0.45), Color(0.02, 0.07, 0.10), 1.2, 0.9],
	&"garoa": [Color(0.72, 0.86, 0.86), Color(0.17, 0.38, 0.45), Color(0.02, 0.07, 0.10), 1.2, 0.75],
	&"ouro": [Color(1.0, 0.97, 0.72), Color(0.90, 0.66, 0.12), Color(0.30, 0.17, 0.0), 0.5, 0.8],
	&"cura": [Color(0.93, 0.96, 0.62), Color(0.38, 0.56, 0.13), Color(0.08, 0.16, 0.02), 0.25, 0.62],
}

var _material := ShaderMaterial.new()
var _time := 0.0
var _landed := false


func _init(from: Vector2, to: Vector2, kind: StringName) -> void:
	z_index = 3
	var corner := from.min(to) - Vector2(MARGIN, MARGIN)
	var area := from.max(to) + Vector2(MARGIN, MARGIN) - corner
	var style: Array = STYLES.get(kind, STYLES[&"estrondo"])
	_material.shader = SHADER
	_material.set_shader_parameter("area", area)
	_material.set_shader_parameter("from_at", from - corner)
	_material.set_shader_parameter("to_at", to - corner)
	_material.set_shader_parameter("core", style[0])
	_material.set_shader_parameter("body", style[1])
	_material.set_shader_parameter("edge", style[2])
	_material.set_shader_parameter("bend", style[3])
	_material.set_shader_parameter("weight", style[4])
	# Copia a tela agora, com as cartas, para o shader poder entortá-las.
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)
	var canvas := ColorRect.new()
	canvas.position = corner
	canvas.size = area
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.material = _material
	add_child(canvas)


func _process(delta: float) -> void:
	_time += delta
	_material.set_shader_parameter("age", _time)
	_material.set_shader_parameter("flight", clampf(_time / FLIGHT, 0.0, 1.0))
	_material.set_shader_parameter("burst", clampf((_time - FLIGHT) / BURST, 0.0, 1.0))
	if not _landed and _time >= FLIGHT:
		_landed = true
		arrived.emit()
	if _time >= FLIGHT + BURST:
		queue_free()
