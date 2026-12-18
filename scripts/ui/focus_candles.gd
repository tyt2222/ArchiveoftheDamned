class_name FocusCandles
extends Control

# O foco em velas vistas de cima: acesa = disponível. Segurando uma carta, a chama
# das que ela vai gastar fica azul.
const MAX := BattleManager.MAX_ESSENCE
const SHEET := preload("res://art/velas/velas.png")
const FRAME := 256.0
const FLAME := preload("res://scripts/ui/flame.gdshader")
const WICK := Vector2(0.0, -0.02) # onde o pavio fica, em fração do diâmetro
const USE_3D := true # a vela do modelo 3D, no lugar da imagem vista de cima
const MODEL := preload("res://art/velas/vela.glb")
const MODEL_BASE := 0.493 # do meio do modelo ao fundo do pires
const MODEL_WICK := Vector3(0.009, 0.398, -0.011)
const PICTURE := 384 # lado da imagem renderizada
const PICTURE_SCALE := 1.7 # a imagem é maior que o pires, para caber a vela inteira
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
var _wisps: Array = [] # fio de fumaça das velas apagadas neste turno
var _puffs: Array = [] # baforada no instante em que a vela se apaga
var _was_lit: Array = []
var _spots: Array = SPOTS.duplicate()
var _drag := -1
var _grab := Vector2.ZERO
var _out_for: Array = [] # há quantos segundos cada vela está apagada
var _wick := WICK
var _view: SubViewport # a vela 3D, renderizada uma vez
var _shift := Vector2.ZERO # onde o centro do pires cai na imagem, a partir do meio
var _shadow: GradientTexture2D


func _init() -> void:
	if RunState.candle_spots.size() == MAX:
		_spots = RunState.candle_spots.duplicate()
	size = Vector2(210, 255)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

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
		var wick: Vector2 = _spots[i] + _wick * DIAMETER
		_wisps.append(_make_smoke(wick, true))
		_puffs.append(_make_smoke(wick, false))
		_was_lit.append(false)
		_out_for.append(0.0)


func _ready() -> void:
	if USE_3D: # mesmo na qualidade baixa: o modelo é desenhado uma vez só
		_build_model()


# Renderiza o modelo da vela uma única vez, de cima e de lado como no mapa, e acha onde o pavio cai na imagem.
func _build_model() -> void:
	var view := SubViewport.new()
	view.size = Vector2i.ONE * PICTURE
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Quality.msaa(Viewport.MSAA_4X)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var scene := Node3D.new()
	view.add_child(scene)
	var candle := MODEL.instantiate() as Node3D
	candle.position = Vector3(0, MODEL_BASE, 0)
	var mesh: MeshInstance3D = candle.find_children("*", "MeshInstance3D", true, false)[0]
	var wax: StandardMaterial3D = mesh.mesh.surface_get_material(0).duplicate()
	wax.emission_enabled = true # a cera deixa passar um pouco da luz
	wax.emission_texture = wax.albedo_texture
	wax.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	wax.emission = Color(0.30, 0.17, 0.09)
	mesh.material_override = wax
	scene.add_child(candle)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.82, 0.62)
	sun.light_energy = 1.5
	sun.rotation_degrees = Vector3(-50, -35, 0)
	scene.add_child(sun)
	var room := Environment.new()
	room.background_mode = Environment.BG_COLOR
	room.background_color = Color(0, 0, 0, 0)
	room.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	room.ambient_light_color = Color(0.75, 0.66, 0.62)
	room.ambient_light_energy = 0.45
	var camera := Camera3D.new()
	camera.environment = room
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.6
	camera.position = Vector3(0, 5.0, 3.0)
	scene.add_child(camera)
	add_child(view)
	camera.look_at(Vector3(0, 0.45, 0))
	_view = view
	_shadow = GradientTexture2D.new()
	_shadow.gradient = Gradient.new()
	_shadow.gradient.set_color(0, Color(0, 0, 0, 0.85))
	_shadow.gradient.set_color(1, Color(0, 0, 0, 0))
	_shadow.gradient.set_offset(0, 0.3)
	_shadow.fill = GradientTexture2D.FILL_RADIAL
	_shadow.fill_from = Vector2(0.5, 0.5)
	_shadow.fill_to = Vector2(1.0, 0.5)
	# O centro do pires e o pavio, vistos pela câmera, em fração da imagem.
	var saucer := camera.unproject_position(Vector3.ZERO) / PICTURE
	var flame := camera.unproject_position(candle.transform * MODEL_WICK) / PICTURE
	_shift = (saucer - Vector2(0.5, 0.5)) * DIAMETER * PICTURE_SCALE
	_wick = (flame - saucer) * PICTURE_SCALE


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
		(_wisps[i] as CPUParticles2D).position = _spots[i] + _wick * DIAMETER
		(_puffs[i] as CPUParticles2D).position = _spots[i] + _wick * DIAMETER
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


func _draw() -> void:
	var lit_count := 0 if _wake > 0.0 else _focus
	for i in MAX:
		var flame: ColorRect = _flames[i]
		var lit := i < lit_count
		flame.visible = lit
		var center: Vector2 = _spots[i]
		if _view != null: # a sombra mole do pires, maior que ele e um pouco para baixo
			var cast := Vector2(1.45, 1.1) * DIAMETER
			draw_texture_rect(_shadow, Rect2(center + Vector2(0.04, 0.12) * DIAMETER - cast / 2, cast), false)
		else:
			draw_circle(center + Vector2(0.07, 0.11) * DIAMETER, DIAMETER * 0.49, Color(0, 0, 0, 0.4))
		draw_set_transform(center, TURN[i % 2])
		var tone := Color.WHITE if lit else Color(0.55, 0.52, 0.5)
		if _view != null:
			var span := Vector2.ONE * DIAMETER * PICTURE_SCALE
			draw_texture_rect(_view.get_texture(), Rect2(-span / 2 - _shift, span), false, tone)
		else:
			draw_texture_rect_region(SHEET, Rect2(-Vector2.ONE * DIAMETER / 2, Vector2.ONE * DIAMETER),
					Rect2((i % 4) * FRAME, 0, FRAME, FRAME), tone)
		draw_set_transform(Vector2.ZERO)
		var wick: Vector2 = center + _wick * DIAMETER
		if lit:
			(flame.material as ShaderMaterial).set_shader_parameter("blue", 1.0 if _spending(i) else 0.0)
			flame.position = wick - flame.size * Vector2(0.5, 0.8)
			continue
		# Foco que falta para a carta segurada: aro vermelho.
		if i >= _focus and i < preview_cost:
			draw_arc(center, DIAMETER * 0.53 + sin(_time * 9.0) * 2.0, 0.0, TAU, 48, Color(0.9, 0.25, 0.15, 0.9), 3.0, true)
