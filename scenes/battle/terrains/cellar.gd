class_name Cellar
extends ColorRect

# O porão em volta da mesa enquanto o Porão está em jogo. Fica entre a madeira e as cartas.
const SHADER := preload("res://scenes/battle/terrains/cellar.gdshader")
const SPREAD_TIME := 1.8 # o porão se fechando ou abrindo
const SWING := Vector2(55.0, 18.0) # o balanço do lampião em repouso
const JOLT_TIME := 2.2 # quanto o lampião demora para sossegar depois de um golpe
const DUST_SHADER := preload("res://scenes/battle/terrains/cellar_dust.gdshader")
const DUST_LIFE := 1.3
const DUST_AREA := Vector2(270, 240)
const AMBIENT := preload("res://audio/ambiente_porao.ogg")
const AMBIENT_DB := -18.0 # o vazio do porão, ao fundo

var closing := false
var amount := 0.0

var _material := ShaderMaterial.new()
var _center: Vector2
var _jolt := 0.0
var _phase := 0.0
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
	add_child(_ambient)
	TerrainPicture.new(self)


# Um golpe sacode o porão: o lampião balança e a poeira do chão levanta em volta do ponto atingido.
func jolt(at: Vector2) -> void:
	if not closing:
		return
	_jolt = 1.0
	_raise_dust(at - position)
	_throw_chips(at - position)


func _process(delta: float) -> void:
	amount = move_toward(amount, 1.0 if closing else 0.0, delta / SPREAD_TIME)
	visible = amount > 0.0
	_ambient.follow(amount)
	if not visible:
		return
	_jolt = move_toward(_jolt, 0.0, delta / JOLT_TIME)
	var force := 1.0 + _jolt * _jolt * 3.5
	_phase += delta * (1.1 + _jolt * 3.0)
	var lamp := _center + Vector2(sin(_phase) * SWING.x * force, sin(_phase * 2.0) * SWING.y * force * 0.6)
	_material.set_shader_parameter("amount", amount)
	_material.set_shader_parameter("lamp", lamp)


# Uma nuvem que abre a partir do golpe e assenta.
func _raise_dust(at: Vector2) -> void:
	var cloud := ColorRect.new()
	cloud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cloud.size = DUST_AREA
	cloud.position = at - DUST_AREA / 2
	cloud.z_index = 1 # passa por cima das cartas
	var look := ShaderMaterial.new()
	look.shader = DUST_SHADER
	look.set_shader_parameter("seed", randf() * 40.0)
	cloud.material = look
	add_child(cloud)
	var settle := cloud.create_tween()
	settle.tween_method(func(value: float) -> void: look.set_shader_parameter("progress", value), 0.0, 1.0, DUST_LIFE)
	settle.tween_callback(cloud.queue_free)


# Lascas de pedra que saltam e param no chão.
func _throw_chips(at: Vector2) -> void:
	var chips := CPUParticles2D.new()
	chips.texture = VfxTextures.flake()
	chips.position = at
	chips.z_index = 1
	chips.amount = 14
	chips.lifetime = 0.9
	chips.one_shot = true
	chips.explosiveness = 0.95
	chips.randomness = 0.8
	chips.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	chips.emission_sphere_radius = 34.0
	chips.spread = 180.0
	chips.gravity = Vector2.ZERO
	chips.initial_velocity_min = 60.0
	chips.initial_velocity_max = 190.0
	chips.damping_min = 240.0
	chips.damping_max = 320.0
	chips.angle_min = -180.0
	chips.angle_max = 180.0
	chips.scale_amount_min = 0.18
	chips.scale_amount_max = 0.5
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.65, 1.0])
	fade.colors = PackedColorArray([Color("8d7a5e"), Color("6f604a"), Color(0.35, 0.3, 0.23, 0.0)])
	chips.color_ramp = fade
	add_child(chips)
	chips.emitting = true
	chips.finished.connect(chips.queue_free)
