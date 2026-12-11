class_name Embers
extends RefCounted


# Brasas redondas que sobem e esfriam, e uma fumaça rala por cima da carta que queima.
static func burst(host: Node, at: Vector2, area: Vector2, tilt: float) -> void:
	var soft := Gradient.new()
	soft.set_color(0, Color.WHITE)
	soft.set_color(1, Color(1, 1, 1, 0))
	var dot := GradientTexture2D.new()
	dot.gradient = soft
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	dot.width = 32
	dot.height = 32

	var glow := CanvasItemMaterial.new()
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var sparks := CPUParticles2D.new()
	sparks.position = at
	sparks.rotation = tilt
	sparks.z_index = 3
	sparks.texture = dot
	sparks.material = glow
	sparks.amount = 45
	sparks.lifetime = 0.6
	sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	sparks.emission_rect_extents = area / 2
	sparks.direction = Vector2.UP
	sparks.spread = 50.0
	sparks.gravity = Vector2(0, -45)
	sparks.initial_velocity_min = 8.0
	sparks.initial_velocity_max = 55.0
	sparks.damping_min = 12.0
	sparks.damping_max = 30.0
	sparks.scale_amount_min = 0.06
	sparks.scale_amount_max = 0.2
	var scale_curve := Curve.new()
	scale_curve.add_point(Vector2(0, 1.0))
	scale_curve.add_point(Vector2(1, 0.15))
	sparks.scale_amount_curve = scale_curve
	var heat := Gradient.new()
	heat.set_color(0, Color(1.0, 0.92, 0.55))
	heat.add_point(0.3, Color(1.0, 0.5, 0.1))
	heat.add_point(0.7, Color(0.6, 0.1, 0.0, 0.0))
	heat.set_color(heat.get_point_count() - 1, Color(0.5, 0.06, 0.0, 0.0))
	sparks.color_ramp = heat
	host.add_child(sparks)
	sparks.emitting = true
	_stop_after(host, sparks, 1.0, 0.7)

	var smoke := CPUParticles2D.new()
	smoke.position = at
	smoke.rotation = tilt
	smoke.z_index = 3
	smoke.texture = dot
	smoke.amount = 9
	smoke.lifetime = 1.0
	smoke.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	smoke.emission_rect_extents = area / 2.4
	smoke.direction = Vector2.UP
	smoke.spread = 25.0
	smoke.gravity = Vector2(0, -12)
	smoke.initial_velocity_min = 8.0
	smoke.initial_velocity_max = 22.0
	smoke.scale_amount_min = 0.5
	smoke.scale_amount_max = 1.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.5))
	grow.add_point(Vector2(1, 1.5))
	smoke.scale_amount_curve = grow
	var haze := Gradient.new()
	haze.set_color(0, Color(0.1, 0.07, 0.05, 0.0))
	haze.add_point(0.25, Color(0.12, 0.09, 0.07, 0.3))
	haze.set_color(haze.get_point_count() - 1, Color(0.15, 0.12, 0.1, 0.0))
	smoke.color_ramp = haze
	host.add_child(smoke)
	smoke.emitting = true
	_stop_after(host, smoke, 0.9, 1.0)


# As brasas só saem enquanto a carta queima; depois o que restou esfria e some.
static func _stop_after(host: Node, particles: CPUParticles2D, emit_for: float, fade_for: float) -> void:
	await host.get_tree().create_timer(emit_for).timeout
	if not is_instance_valid(particles):
		return
	particles.emitting = false
	await host.get_tree().create_timer(fade_for).timeout
	if is_instance_valid(particles):
		particles.queue_free()
