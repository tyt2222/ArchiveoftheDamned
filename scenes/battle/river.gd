class_name River
extends ColorRect

# O rio que toma a mesa enquanto a Goteira está em jogo. Fica entre a madeira e as cartas.
const SHADER := preload("res://scenes/battle/river.gdshader")
const SPREAD_TIME := 1.6 # a água cobrindo ou deixando a mesa
const DROPS := 10 # igual ao tamanho da lista no shader
const DROP_EVERY := 0.35
const DROP_LIFE := 1.5
const FALL_TIME := 0.22 # a gota caindo antes de abrir o anel
const SCRAPS := 14 # pedaços de papel levados pela correnteza

var flooded := false
var amount := 0.0

var _material := ShaderMaterial.new()
var _drops: Array = [] # {at, age, power}
var _wait := 0.0
var _scraps: Array = [] # {at, speed, size, turn}
var _time := 0.0
var _falling := Control.new() # os riscos das gotas no ar


func _init(area: Rect2, origin: Vector2) -> void:
	position = area.position
	size = area.size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material.shader = SHADER
	_material.set_shader_parameter("area", area.size)
	_material.set_shader_parameter("origin", origin - area.position)
	material = _material
	visible = false
	_falling.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_falling.size = area.size # sem tamanho, o Godot não desenha a camada
	_falling.draw.connect(_draw_falling)
	add_child(_falling)
	for i in SCRAPS:
		_scraps.append({"at": Vector2(randf() * size.x, randf_range(40, size.y - 40)),
				"speed": randf_range(12.0, 34.0), "size": randf_range(5.0, 11.0), "turn": randf() * TAU})


# Uma gota (ou um respingo, com força maior) no ponto da tela.
func splash(at: Vector2, power := 1.0) -> void:
	if _drops.size() >= DROPS:
		_drops.pop_front()
	_drops.append({"at": at - position, "age": -FALL_TIME, "power": power})


func _process(delta: float) -> void:
	amount = move_toward(amount, 1.0 if flooded else 0.0, delta / SPREAD_TIME)
	visible = amount > 0.0
	if not visible:
		_drops.clear()
		return
	_wait -= delta
	if _wait <= 0.0 and flooded and amount >= 1.0:
		_wait = DROP_EVERY * randf_range(0.6, 1.6)
		splash(position + Vector2(randf_range(60, size.x - 60), randf_range(60, size.y - 60)), randf_range(0.5, 1.0))
	var data := PackedVector4Array()
	for drop in _drops:
		drop["age"] += delta
		var at: Vector2 = drop["at"]
		data.append(Vector4(at.x, at.y, clampf(drop["age"] / DROP_LIFE, 0.0, 1.0), drop["power"] if drop["age"] >= 0.0 else 0.0))
	_drops = _drops.filter(func(drop: Dictionary) -> bool: return drop["age"] < DROP_LIFE)
	data.resize(DROPS)
	_time += delta
	for scrap in _scraps:
		var at: Vector2 = scrap["at"]
		at.x = wrapf(at.x + scrap["speed"] * delta, -20.0, size.x + 20.0)
		scrap["at"] = at
	_material.set_shader_parameter("drops", data)
	_material.set_shader_parameter("amount", amount)
	_falling.queue_redraw()


func _draw_falling() -> void:
	_draw_scraps()
	for drop in _drops:
		if drop["age"] >= 0.0:
			continue
		var left: float = -drop["age"] / FALL_TIME
		var tip: Vector2 = drop["at"] - Vector2(0, 150.0 * left)
		_falling.draw_line(tip - Vector2(0, 22), tip, Color(0.72, 0.86, 0.85, 0.55), 2.0, true)
		_falling.draw_circle(tip, 2.2, Color(0.82, 0.93, 0.92, 0.75))


# Papel rasgado boiando: sobe e desce com a água e gira devagar.
func _draw_scraps() -> void:
	var shown := clampf((amount - 0.7) / 0.3, 0.0, 1.0)
	for scrap in _scraps:
		var half: float = scrap["size"]
		var bob := Vector2(0, sin(_time * 1.4 + scrap["turn"]) * 4.0)
		var turn: float = scrap["turn"] + sin(_time * 0.5 + scrap["turn"]) * 0.6
		var shape := PackedVector2Array()
		for corner in [Vector2(-1.0, -0.5), Vector2(0.4, -0.7), Vector2(1.0, 0.1), Vector2(0.2, 0.6), Vector2(-0.8, 0.4)]:
			shape.append(scrap["at"] + bob + (corner * half).rotated(turn))
		var shadow := PackedVector2Array()
		for point in shape:
			shadow.append(point + Vector2(3, 5))
		_falling.draw_colored_polygon(shadow, Color(0.0, 0.03, 0.03, 0.35 * shown))
		_falling.draw_colored_polygon(shape, Color(0.80, 0.72, 0.55, 0.75 * shown))
