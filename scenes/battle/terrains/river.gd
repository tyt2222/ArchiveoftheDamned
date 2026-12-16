class_name River
extends ColorRect

# O rio que toma a mesa enquanto a Goteira está em jogo. Fica entre a madeira e as cartas.
signal landed # uma gota tocou a água (só as que devem soar)

const SHADER := preload("res://scenes/battle/terrains/river.gdshader")
const SPREAD_TIME := 1.6 # a água cobrindo ou deixando a mesa
const DROPS := 10 # igual ao tamanho da lista no shader
const DROP_EVERY := 0.55
const DROP_LIFE := 2.0
const FALL_TIME := 0.38 # a gota caindo antes de tocar a água
const FALL_HEIGHT := 90.0
const AMBIENT := preload("res://audio/ambiente_agua.ogg")
const AMBIENT_DB := -30.0 # a correnteza ao fundo, bem baixa
const SOUND_GAP := 1.4 # nem toda gota faz som, para não virar barulho

var flooded := false
var amount := 0.0

var _material := ShaderMaterial.new()
var _drops: Array = [] # {at, age, power}
var _wait := 0.0
var _quiet := 0.0 # quanto falta para uma gota poder soar de novo
var _falling := Control.new() # as gotas no ar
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
	_falling.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_falling.size = area.size # sem tamanho, o Godot não desenha a camada
	_falling.draw.connect(_draw_falling)
	add_child(_falling)
	add_child(_ambient)
	TerrainPicture.new(self)


# Uma gota (ou um respingo, com força maior) no ponto da tela.
func splash(at: Vector2, power := 1.0) -> void:
	if _drops.size() >= DROPS:
		_drops.pop_front()
	_drops.append({"at": at - position, "age": -FALL_TIME, "power": power})


func _process(delta: float) -> void:
	amount = move_toward(amount, 1.0 if flooded else 0.0, delta / SPREAD_TIME)
	visible = amount > 0.0
	_ambient.follow(amount)
	if not visible:
		_drops.clear()
		return
	_wait -= delta
	_quiet -= delta
	if _wait <= 0.0 and flooded and amount >= 1.0:
		_wait = DROP_EVERY * randf_range(0.5, 1.8)
		splash(position + Vector2(randf_range(60, size.x - 60), randf_range(60, size.y - 60)), randf_range(0.45, 1.0))
	var data := PackedVector4Array()
	for drop in _drops:
		if drop["age"] < 0.0 and drop["age"] + delta >= 0.0 and _quiet <= 0.0:
			_quiet = SOUND_GAP * randf_range(0.8, 1.6)
			landed.emit()
		drop["age"] += delta
		var at: Vector2 = drop["at"]
		data.append(Vector4(at.x, at.y, maxf(drop["age"], 0.0), drop["power"] if drop["age"] >= 0.0 else 0.0))
	_drops = _drops.filter(func(drop: Dictionary) -> bool: return drop["age"] < DROP_LIFE)
	data.resize(DROPS)
	_material.set_shader_parameter("drops", data)
	_material.set_shader_parameter("amount", amount)
	_falling.queue_redraw()


# Vista de cima, a gota que cai vai ficando menor e se junta à própria sombra.
func _draw_falling() -> void:
	for drop in _drops:
		if drop["age"] >= 0.0:
			continue
		var left: float = -drop["age"] / FALL_TIME
		var height := left * left
		var at: Vector2 = drop["at"]
		var high := at + Vector2(0, -FALL_HEIGHT * height)
		var radius: float = (2.2 + 3.0 * height) * sqrt(drop["power"])
		_falling.draw_circle(at + Vector2(14, 6) * height, radius * 0.9, Color(0.0, 0.03, 0.04, 0.45 * (1.0 - left * 0.7)))
		_falling.draw_circle(high, radius, Color(0.50, 0.68, 0.70, 0.55 * (1.0 - left * 0.5)))
		_falling.draw_circle(high + Vector2(-0.35, -0.35) * radius, radius * 0.35, Color(1.0, 0.92, 0.78, 0.9 * (1.0 - left * 0.5)))
