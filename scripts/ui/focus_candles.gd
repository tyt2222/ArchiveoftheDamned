class_name FocusCandles
extends Control

# O foco em velas vistas de cima: acesa = disponível. Segurando uma carta, a chama
# das que ela vai gastar fica azul.
const MAX := BattleManager.MAX_ESSENCE
const SHEET := preload("res://art/velas/velas.png")
const FRAME := 256.0
const FLAME := preload("res://scripts/ui/flame.gdshader")
const WICK := Vector2(0.0, -0.02) # onde o pavio fica, em fração do diâmetro
const TURN := [-0.1, 0.12]
const SPOTS := [Vector2(52, 85), Vector2(155, 202)] # em diagonal
const DIAMETER := 86.0
const SMOKE_SECONDS := 3.0
const MIN_GAP := DIAMETER * 1.04 # uma vela não fica em cima da outra
const BOUNDS := Rect2(50, 50, 1180, 620) # onde cabe o centro de uma vela, na tela

# Custo da carta que está sendo segurada; -1 quando não há nenhuma.
var preview_cost := -1
# O jogador pode arrastar as velas pela mesa.
var movable := false

var _focus := 0
var _spent_mark := 0 # acesas mais as gastas neste turno
var _time := 0.0
var _wake := 0.8 # no começo todas aparecem apagadas
var _flames: Array = []
var _glow: GradientTexture2D
var _light := Control.new() # somada por cima das velas
var _wisps: Array = [] # fio de fumaça das velas apagadas neste turno
var _puffs: Array = [] # baforada no instante em que a vela se apaga
var _was_lit: Array = []
var _spots: Array = SPOTS.duplicate()
var _drag := -1
var _grab := Vector2.ZERO
var _out_for: Array = [] # há quantos segundos cada vela está apagada


func _init() -> void:
	if RunState.candle_spots.size() == MAX:
		_spots = RunState.candle_spots.duplicate()
	size = Vector2(210, 255)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.34))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	_glow = GradientTexture2D.new()
	_glow.gradient = fade
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(0.5, 0.0)

	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_light.material = add
	_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_light.draw.connect(_draw_light)
	add_child(_light)

	for i in MAX:
		var flame := ColorRect.new()
		var material_ := ShaderMaterial.new()
		material_.shader = FLAME
		material_.set_shader_parameter("seed", float(i))
		flame.material = material_
		flame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		flame.size = Vector2.ONE * DIAMETER * 0.95
		flame.visible = false
		add_child(flame)
		_flames.append(flame)

	for i in MAX:
		var wick: Vector2 = _spots[i] + WICK * DIAMETER
		_wisps.append(_make_smoke(wick, true))
		_puffs.append(_make_smoke(wick, false))
		_was_lit.append(false)
		_out_for.append(0.0)


# Onde cada vela está, na tela, para as moedas darem lugar a elas.
func centers() -> Array:
	return _spots.map(func(spot: Vector2) -> Vector2: return position + spot)


# Fumaça de partículas moles que sobem, se alargam e somem. `wisp`: fio contínuo; senão, uma baforada.
func _make_smoke(at: Vector2, wisp: bool) -> CPUParticles2D:
	var smoke := CPUParticles2D.new()
	smoke.position = at
	smoke.texture = VfxTextures.smoke()
	smoke.emitting = false
	smoke.amount = 7 if wisp else 14
	smoke.lifetime = 2.0 if wisp else 1.7
	smoke.one_shot = not wisp
	smoke.explosiveness = 0.0 if wisp else 0.85
	smoke.randomness = 0.6
	smoke.direction = Vector2.UP
	smoke.spread = 16.0 if wisp else 38.0
	smoke.initial_velocity_min = 16.0 if wisp else 28.0
	smoke.initial_velocity_max = 26.0 if wisp else 52.0
	smoke.damping_min = 8.0
	smoke.damping_max = 14.0
	smoke.gravity = Vector2(9, -6)
	smoke.angle_min = -180.0
	smoke.angle_max = 180.0
	smoke.scale_amount_min = 0.35 if wisp else 0.5
	smoke.scale_amount_max = 0.6 if wisp else 0.9
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.4))
	grow.add_point(Vector2(1.0, 2.4))
	smoke.scale_amount_curve = grow
	var tone := Gradient.new()
	tone.set_color(0, Color(0.86, 0.82, 0.76, 0.0))
	tone.add_point(0.15, Color(0.74, 0.71, 0.68, 0.5 if wisp else 0.6))
	tone.set_color(tone.get_point_count() - 1, Color(0.7, 0.67, 0.64, 0.0))
	smoke.color_ramp = tone
	add_child(smoke)
	return smoke


func _unhandled_input(event: InputEvent) -> void:
	if not movable:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var local: Vector2 = make_input_local(event).position
			for i in range(MAX - 1, -1, -1):
				if local.distance_to(_spots[i]) < DIAMETER * 0.5:
					_drag = i
					_grab = _spots[i] - local
					get_viewport().set_input_as_handled()
					return
		elif _drag != -1:
			_drag = -1
			RunState.candle_spots = _spots.duplicate()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _drag != -1:
		var wanted: Vector2 = (make_input_local(event).position + _grab + global_position).clamp(BOUNDS.position, BOUNDS.end)
		_spots[_drag] = wanted - global_position
		_separate(_drag)
		get_viewport().set_input_as_handled()


# A vela arrastada empurra a outra para longe; se a outra já encostou na borda, a arrastada para.
func _separate(moving: int) -> void:
	for other in MAX:
		if other == moving:
			continue
		var gap: Vector2 = _spots[other] - _spots[moving]
		if gap.length() >= MIN_GAP:
			continue
		var direction := gap.normalized() if gap.length() > 0.01 else Vector2.RIGHT
		var pushed: Vector2 = (_spots[moving] + direction * MIN_GAP + global_position).clamp(BOUNDS.position, BOUNDS.end)
		_spots[other] = pushed - global_position
		if _spots[other].distance_to(_spots[moving]) < MIN_GAP:
			_spots[moving] = _spots[other] - direction * MIN_GAP


func set_focus(value: int) -> void:
	_focus = value
	_spent_mark = maxi(_spent_mark, value)


# As velas acesas como pontos de luz da mesa, na tela.
func light_points() -> Array:
	var points: Array = []
	for i in (0 if _wake > 0.0 else _focus):
		var tint := Color(0.35, 0.55, 1.0) if _spending(i) else Color(1.0, 0.7, 0.38)
		points.append({"at": global_position + (_spots[i] as Vector2) + Vector2(0, -6), "radius": 230.0, "strength": 0.62, "tint": tint})
	return points


# Turno novo: a fumaça das velas gastas some.
func new_turn(value: int) -> void:
	_focus = value
	_spent_mark = value


func _process(delta: float) -> void:
	_time += delta
	_wake = maxf(_wake - delta, 0.0)
	var lit_count := 0 if _wake > 0.0 else _focus
	for i in MAX:
		var lit := i < lit_count
		(_wisps[i] as CPUParticles2D).position = _spots[i] + WICK * DIAMETER
		(_puffs[i] as CPUParticles2D).position = _spots[i] + WICK * DIAMETER
		if _was_lit[i] and not lit:
			var puff: CPUParticles2D = _puffs[i]
			puff.restart()
			puff.emitting = true
			_out_for[i] = 0.0
		elif lit and not _was_lit[i]:
			_put_out_smoke(i) # a vela voltou: a fumaça some junto
		_was_lit[i] = lit
		_out_for[i] += delta
		# O fio de fumaça dura só alguns segundos depois que a vela apaga.
		(_wisps[i] as CPUParticles2D).emitting = not lit and _wake <= 0.0 and i < _spent_mark and _out_for[i] < SMOKE_SECONDS
	queue_redraw()
	_light.queue_redraw()


# A fumaça que ainda está no ar esmaece rápido e some.
func _put_out_smoke(i: int) -> void:
	for node: CPUParticles2D in [_wisps[i], _puffs[i]]:
		node.emitting = false
		var fade := create_tween()
		fade.tween_property(node, "modulate:a", 0.0, 0.25)
		fade.tween_callback(func() -> void:
			node.restart()
			node.emitting = false
			node.modulate.a = 1.0)


# Esta vela acesa seria consumida pela carta segurada?
func _spending(i: int) -> bool:
	return preview_cost > 0 and i < _focus and i >= _focus - preview_cost


func _draw_light() -> void:
	for i in (0 if _wake > 0.0 else _focus):
		var radius := DIAMETER * (0.74 + sin(_time * 7.0 + i * 1.9) * 0.03)
		var light := Color(0.25, 0.45, 0.9) if _spending(i) else Color(0.85, 0.5, 0.16)
		_light.draw_texture_rect(_glow, Rect2(_spots[i] - Vector2.ONE * radius, Vector2.ONE * radius * 2), false, light)


func _draw() -> void:
	var lit_count := 0 if _wake > 0.0 else _focus
	# Primeiro a luz de todas na madeira, para uma não cobrir a outra.
	for i in lit_count:
		var radius := DIAMETER * (1.0 + sin(_time * 7.0 + i * 1.9) * 0.04)
		var light := Color(0.3, 0.55, 1.0) if _spending(i) else Color(1.0, 0.6, 0.18)
		draw_texture_rect(_glow, Rect2(_spots[i] - Vector2.ONE * radius, Vector2.ONE * radius * 2), false, light)
	for i in MAX:
		var flame: ColorRect = _flames[i]
		var lit := i < lit_count
		flame.visible = lit
		var center: Vector2 = _spots[i]
		draw_circle(center + Vector2(0.07, 0.11) * DIAMETER, DIAMETER * 0.49, Color(0, 0, 0, 0.4))
		draw_set_transform(center, TURN[i % 2])
		var tone := Color.WHITE if lit else Color(0.55, 0.52, 0.5)
		draw_texture_rect_region(SHEET, Rect2(-Vector2.ONE * DIAMETER / 2, Vector2.ONE * DIAMETER),
				Rect2((i % 4) * FRAME, 0, FRAME, FRAME), tone)
		draw_set_transform(Vector2.ZERO)
		var wick: Vector2 = center + WICK * DIAMETER
		if lit:
			(flame.material as ShaderMaterial).set_shader_parameter("blue", 1.0 if _spending(i) else 0.0)
			flame.position = wick - flame.size * Vector2(0.5, 0.8)
			continue
		# Foco que falta para a carta segurada: aro vermelho.
		if i >= _focus and i < preview_cost:
			draw_arc(center, DIAMETER * 0.53 + sin(_time * 9.0) * 2.0, 0.0, TAU, 48, Color(0.9, 0.25, 0.15, 0.9), 3.0, true)
