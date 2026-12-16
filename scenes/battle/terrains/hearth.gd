class_name Hearth
extends ColorRect

# A mesa em brasa enquanto a Fogueira está em jogo. Fica entre a madeira e as cartas.
const SHADER := preload("res://scenes/battle/terrains/hearth.gdshader")
const SPREAD_TIME := 1.6 # o fogo tomando ou deixando a mesa
const FLARE_TIME := 0.7 # quanto dura o fogo alto depois de um golpe
const SPARK_EVERY := 0.07
const BURST := 26 # faíscas que um golpe levanta
const AMBIENT := preload("res://audio/ambiente_fogo.ogg")
const AMBIENT_DB := -20.0 # os estalos ao fundo, bem baixos

var burning := false
var amount := 0.0

var _material := ShaderMaterial.new()
var _sparks: Array = [] # {at, speed, age, life, size, phase}
var _flare := 0.0
var _wait := 0.0
var _air := Control.new() # as faíscas subindo
var _ambient := AmbientLoop.new(AMBIENT, AMBIENT_DB)


func _init(area: Rect2, origin: Vector2) -> void:
	position = area.position
	size = area.size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material.shader = SHADER
	_material.set_shader_parameter("area", area.size)
	_material.set_shader_parameter("origin", origin - area.position)
	material = _material
	visible = false
	_air.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_air.size = area.size
	var light := CanvasItemMaterial.new()
	light.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_air.material = light
	_air.draw.connect(_draw_sparks)
	add_child(_air)
	add_child(_ambient)
	TerrainPicture.new(self)


# Um golpe atiça o fogo: as chamas sobem e saltam faíscas do ponto atingido.
func flare(at: Vector2) -> void:
	if not burning:
		return
	_flare = 1.0
	for i in BURST:
		_add_spark(at - position, Vector2.from_angle(randf() * TAU) * randf_range(60.0, 230.0), randf_range(0.35, 0.8))


func _add_spark(at: Vector2, speed: Vector2, life: float) -> void:
	_sparks.append({"at": at, "speed": speed, "age": 0.0, "life": life,
			"size": randf_range(0.9, 2.2), "phase": randf() * TAU})


func _process(delta: float) -> void:
	amount = move_toward(amount, 1.0 if burning else 0.0, delta / SPREAD_TIME)
	visible = amount > 0.0
	_ambient.follow(amount)
	if not visible:
		_sparks.clear()
		return
	_flare = move_toward(_flare, 0.0, delta / FLARE_TIME)
	_wait -= delta
	if _wait <= 0.0 and burning and amount >= 1.0:
		_wait = SPARK_EVERY * randf_range(0.4, 1.8)
		_add_spark(Vector2(randf() * size.x, randf_range(size.y * 0.35, size.y)),
				Vector2(randf_range(-14.0, 14.0), randf_range(-75.0, -30.0)), randf_range(1.2, 2.8))
	for spark in _sparks:
		spark["age"] += delta
		var speed: Vector2 = spark["speed"]
		speed = speed.lerp(Vector2(0, -55.0), minf(delta * 2.0, 1.0)) # o calor puxa para cima
		speed.x += sin(spark["age"] * 5.0 + spark["phase"]) * 55.0 * delta
		spark["speed"] = speed
		spark["at"] += speed * delta
	_sparks = _sparks.filter(func(spark: Dictionary) -> bool: return spark["age"] < spark["life"])
	_material.set_shader_parameter("amount", amount)
	_material.set_shader_parameter("flare", _flare * _flare)
	_air.queue_redraw()


func _draw_sparks() -> void:
	for spark in _sparks:
		var left: float = 1.0 - spark["age"] / spark["life"]
		var at: Vector2 = spark["at"]
		var tail: Vector2 = at - spark["speed"] * 0.035
		var radius: float = spark["size"]
		_air.draw_circle(at, radius * 3.2, Color(1.0, 0.32, 0.03, 0.16 * left))
		_air.draw_line(tail, at, Color(1.0, 0.50, 0.10, 0.75 * left), radius, true)
		_air.draw_circle(at, radius * 0.7, Color(1.0, 0.82, 0.42, left))
