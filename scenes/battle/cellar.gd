class_name Cellar
extends ColorRect

# O porão em volta da mesa enquanto o Porão está em jogo. Fica entre a madeira e as cartas.
const SHADER := preload("res://scenes/battle/cellar.gdshader")
const SPREAD_TIME := 1.8 # o porão se fechando ou abrindo
const SWING := Vector2(55.0, 18.0) # o balanço do lampião em repouso
const JOLT_TIME := 2.2 # quanto o lampião demora para sossegar depois de um golpe
const DUST_LIFE := 1.6
const DUST_PUFFS := 16
const AMBIENT := preload("res://audio/ambiente_porao.ogg")
const AMBIENT_DB := -18.0 # o vazio do porão, ao fundo

var closing := false
var amount := 0.0

var _material := ShaderMaterial.new()
var _center: Vector2
var _jolt := 0.0
var _phase := 0.0
var _dust: Array = [] # {at, speed, age, life, size}
var _air := Control.new() # a poeira no ar
var _puff := _make_puff()
var _ambient := AmbientLoop.new(AMBIENT, AMBIENT_DB)


func _init(area: Rect2, origin: Vector2) -> void:
	position = area.position
	size = area.size
	_center = Vector2(area.size.x * 0.5, area.size.y * 0.43)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material.shader = SHADER
	_material.set_shader_parameter("area", area.size)
	_material.set_shader_parameter("origin", origin - area.position)
	material = _material
	visible = false
	_air.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_air.size = area.size
	_air.z_index = 1 # a poeira cai do teto: passa por cima das cartas
	_air.draw.connect(_draw_dust)
	add_child(_air)
	add_child(_ambient)


# Um golpe sacode o porão: o lampião balança e cai poeira do teto sobre o ponto atingido.
func jolt(at: Vector2) -> void:
	if not closing:
		return
	_jolt = 1.0
	for i in DUST_PUFFS:
		_dust.append({"at": at - position + Vector2(randf_range(-75, 75), randf_range(-70, 20)),
				"speed": Vector2(randf_range(-14, 14), randf_range(14, 48)), "age": -randf() * 0.25,
				"life": DUST_LIFE * randf_range(0.7, 1.2), "size": randf_range(14.0, 38.0)})


func _process(delta: float) -> void:
	amount = move_toward(amount, 1.0 if closing else 0.0, delta / SPREAD_TIME)
	visible = amount > 0.0
	_ambient.follow(amount)
	if not visible:
		_dust.clear()
		return
	_jolt = move_toward(_jolt, 0.0, delta / JOLT_TIME)
	var force := 1.0 + _jolt * _jolt * 3.5
	_phase += delta * (1.1 + _jolt * 3.0)
	var lamp := _center + Vector2(sin(_phase) * SWING.x * force, sin(_phase * 2.0) * SWING.y * force * 0.6)
	for puff in _dust:
		puff["age"] += delta
		if puff["age"] > 0.0:
			puff["at"] += puff["speed"] * delta
	_dust = _dust.filter(func(puff: Dictionary) -> bool: return puff["age"] < puff["life"])
	_material.set_shader_parameter("amount", amount)
	_material.set_shader_parameter("lamp", lamp)
	_air.queue_redraw()


# Nuvens macias que crescem e somem.
func _draw_dust() -> void:
	for puff in _dust:
		var age: float = puff["age"]
		if age <= 0.0:
			continue
		var gone: float = age / puff["life"]
		var radius: float = puff["size"] * (0.5 + gone)
		var alpha := minf(age * 6.0, 1.0) * (1.0 - gone) * 0.55
		_air.draw_texture_rect(_puff, Rect2(puff["at"] - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false,
				Color(0.78, 0.72, 0.61, alpha))
		# Grãos de reboco que caem junto, mais depressa que a nuvem.
		for i in 3:
			var grain: Vector2 = puff["at"] + Vector2((i - 1) * radius * 0.6, age * age * (70.0 + i * 25.0))
			_air.draw_line(grain, grain + Vector2(0, 3.0 + age * 5.0), Color(0.82, 0.76, 0.64, (1.0 - gone) * 0.8), 1.6, true)


static func _make_puff() -> GradientTexture2D:
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = fade
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture
