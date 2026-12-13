class_name AttackArrow
extends Control

# Seta de giz puxada da carta que ataca até o mouse; sobre um alvo válido, circula ele.
const CHALK := preload("res://scenes/battle/vfx/chalk.gdshader")
const SHADOW := Color(0.05, 0.02, 0.01, 0.75)
const IDLE := Color("e6d5ae")
const LOCKED := Color("ff7038")
const STEPS := 30
const HEAD := 30.0
const RING := Vector2(57, 74) # raios do círculo em volta da carta
const RING_SECONDS := 0.22

var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _locked := false
var _strokes: Array = [] # [sombra, giz] de cada risco: haste, duas farpas e círculo
var _ringed := 0.0 # quanto do círculo já foi riscado


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 6
	visible = false
	var dot := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	dot.fill(Color.WHITE)
	var white := ImageTexture.create_from_image(dot) # sem textura a linha não tem UV
	# Largura e como ela varia do começo ao fim de cada risco.
	var shapes := [[22.0, 0.35, 1.0], [19.0, 0.5, 1.0], [19.0, 0.5, 1.0], [15.0, 1.0, 0.55]]
	for i in shapes.size():
		var taper := Curve.new()
		taper.add_point(Vector2(0.0, shapes[i][1]))
		taper.add_point(Vector2(1.0, shapes[i][2]))
		var pair: Array = []
		for layer in 2:
			var line := Line2D.new()
			line.texture = white
			line.texture_mode = Line2D.LINE_TEXTURE_STRETCH
			line.width = shapes[i][0] + (4.0 if layer == 0 else 0.0)
			line.width_curve = taper
			line.joint_mode = Line2D.LINE_JOINT_ROUND
			if layer == 0:
				line.position = Vector2(2, 4)
			var ink := ShaderMaterial.new()
			ink.shader = CHALK
			ink.set_shader_parameter("seed", i * 37.0)
			line.material = ink
			pair.append(line)
		_strokes.append(pair)
	for layer in 2: # todas as sombras por baixo de todo o giz
		for pair: Array in _strokes:
			add_child(pair[layer])


func point(from: Vector2, to: Vector2, locked: bool) -> void:
	if not locked or not _locked or to != _to:
		_ringed = 0.0
	_from = from
	_to = to
	_locked = locked
	visible = from.distance_to(to) > HEAD * 2
	_trace()


func _process(delta: float) -> void:
	if visible and _locked and _ringed < 1.0:
		_ringed = minf(_ringed + delta / RING_SECONDS, 1.0)
		for line: Line2D in _strokes[3]:
			line.material.set_shader_parameter("drawn", _ringed * 1.02)


func _trace() -> void:
	var color := LOCKED if _locked else IDLE
	# Com o alvo circulado, a ponta para na borda do círculo.
	var tip := _to
	if _locked:
		tip = _to + (_from - _to).normalized() * (RING.y + 4.0)
	# Um arco, como um golpe tomando impulso.
	var side := (tip - _from).orthogonal().normalized()
	if side.x > 0.0:
		side = -side
	var bend := (_from + tip) / 2 + side * _from.distance_to(tip) * 0.18
	var shaft := PackedVector2Array()
	for i in STEPS + 1:
		var t := float(i) / STEPS
		shaft.append(_from.lerp(bend, t).lerp(bend.lerp(tip, t), t))
	_stroke(0, shaft, color, 1.0)
	# A ponta: dois riscos rápidos que passam um pouco um do outro.
	var along := (tip - bend).normalized()
	for i in 2:
		var turn := 0.62 if i == 0 else -0.55
		var start := tip - along.rotated(turn) * (HEAD * (1.25 if i == 0 else 1.1))
		var end := tip + along.rotated(turn) * 5.0
		var barb := PackedVector2Array()
		for step in 7:
			barb.append(start.lerp(end, step / 6.0))
		_stroke(1 + i, barb, color, 1.0)
	# O círculo à mão: passa da volta e não fecha no mesmo lugar.
	var ring := PackedVector2Array()
	if _locked:
		for i in 49:
			var t := i / 48.0
			var angle := -2.3 + t * TAU * 1.13
			var wobble := 1.0 + sin(angle * 2.0 + 0.8) * 0.045 + (t - 0.5) * 0.11
			ring.append(_to + (Vector2(cos(angle), sin(angle)) * RING * wobble).rotated(-0.09))
	_stroke(3, ring, color, _ringed * 1.02)


func _stroke(index: int, points: PackedVector2Array, color: Color, drawn: float) -> void:
	var total := 0.0
	for i in range(1, points.size()):
		total += points[i - 1].distance_to(points[i])
	for layer in 2:
		var line: Line2D = _strokes[index][layer]
		line.points = points
		line.material.set_shader_parameter("ink", SHADOW if layer == 0 else color)
		line.material.set_shader_parameter("length_px", total)
		line.material.set_shader_parameter("width_px", line.width)
		line.material.set_shader_parameter("drawn", drawn)
