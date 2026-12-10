class_name Ashes
extends Node2D

# O fim de uma carta derrubada: brasas que sobem, lascas de papel queimado que caem
# girando e uma fumaça escura que se alarga. Some sozinho.
const LIFE := 3.0


func _init(extents: Vector2) -> void:
	z_index = 3
	add_child(_smoke(extents))
	add_child(_flakes(extents))
	add_child(_embers(extents))
	var timer := Timer.new()
	timer.wait_time = LIFE
	timer.one_shot = true
	timer.autostart = true
	timer.timeout.connect(queue_free)
	add_child(timer)


func _base(extents: Vector2, amount: int, life: float, burst: float) -> CPUParticles2D:
	var particles := CPUParticles2D.new()
	particles.amount = amount
	particles.lifetime = life
	particles.one_shot = true
	particles.explosiveness = burst
	particles.randomness = 0.7
	particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	particles.emission_rect_extents = extents
	particles.emitting = true
	return particles


func _ramp(colors: Array, times: Array) -> Gradient:
	var gradient := Gradient.new()
	gradient.set_color(0, colors[0])
	for i in range(1, colors.size() - 1):
		gradient.add_point(times[i], colors[i])
	gradient.set_color(gradient.get_point_count() - 1, colors[colors.size() - 1])
	gradient.set_offset(gradient.get_point_count() - 1, 1.0)
	return gradient


func _embers(extents: Vector2) -> CPUParticles2D:
	var embers := _base(extents, 30, 1.1, 0.5)
	embers.texture = VfxTextures.ember()
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	embers.material = add
	embers.direction = Vector2.UP
	embers.spread = 55.0
	embers.initial_velocity_min = 30.0
	embers.initial_velocity_max = 100.0
	embers.damping_min = 20.0
	embers.damping_max = 40.0
	embers.gravity = Vector2(6, -45)
	embers.scale_amount_min = 0.1
	embers.scale_amount_max = 0.32
	embers.color_ramp = _ramp([Color(1.0, 0.9, 0.45, 1.0), Color(0.95, 0.4, 0.08, 0.9), Color(0.3, 0.05, 0.0, 0.0)], [0.0, 0.45, 1.0])
	return embers


func _flakes(extents: Vector2) -> CPUParticles2D:
	var flakes := _base(extents, 38, 2.0, 0.35)
	flakes.texture = VfxTextures.flake()
	flakes.direction = Vector2.UP
	flakes.spread = 170.0
	flakes.initial_velocity_min = 18.0
	flakes.initial_velocity_max = 80.0
	flakes.damping_min = 20.0
	flakes.damping_max = 34.0
	flakes.gravity = Vector2(14, 38)
	flakes.angle_min = -180.0
	flakes.angle_max = 180.0
	flakes.angular_velocity_min = -260.0
	flakes.angular_velocity_max = 260.0
	flakes.scale_amount_min = 0.45
	flakes.scale_amount_max = 1.1
	flakes.color_ramp = _ramp([Color(0.62, 0.55, 0.5, 1.0), Color(0.26, 0.23, 0.21, 0.95), Color(0.14, 0.12, 0.11, 0.0)], [0.0, 0.4, 1.0])
	return flakes


func _smoke(extents: Vector2) -> CPUParticles2D:
	var smoke := _base(extents * 0.7, 14, 2.2, 0.45)
	smoke.texture = VfxTextures.smoke()
	smoke.direction = Vector2.UP
	smoke.spread = 30.0
	smoke.initial_velocity_min = 14.0
	smoke.initial_velocity_max = 38.0
	smoke.damping_min = 9.0
	smoke.damping_max = 16.0
	smoke.gravity = Vector2(8, -12)
	smoke.angle_min = -180.0
	smoke.angle_max = 180.0
	smoke.angular_velocity_min = -30.0
	smoke.angular_velocity_max = 30.0
	smoke.scale_amount_min = 0.8
	smoke.scale_amount_max = 1.4
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.5))
	grow.add_point(Vector2(1.0, 2.3))
	smoke.scale_amount_curve = grow
	smoke.color_ramp = _ramp([Color(0.22, 0.2, 0.19, 0.0), Color(0.3, 0.27, 0.25, 0.55), Color(0.38, 0.35, 0.32, 0.0)], [0.0, 0.22, 1.0])
	return smoke
