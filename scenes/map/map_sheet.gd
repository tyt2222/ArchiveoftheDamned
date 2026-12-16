class_name MapSheet
extends SubViewport

# O que está desenhado na folha do mapa, só a tinta, o fio e os lacres; o papel é a textura da mesa 3D (MapTable).
# O caminho começa embaixo e sobe até o último rival. Cada combate é a marca da mão de alguém.
const SIZE := Vector2(1800, 3400)
const SHARPNESS := [0.5, 0.65, 0.75] # a folha é vista de longe: a imagem pode ser menor que o desenho; um valor por qualidade
const BREATH_EVERY := 1.0 / 30.0 # parada, a folha só respira: não precisa ser refeita a cada quadro
const START := Vector2(900, 3210)
const ROW_GAP := 400.0
const COL_GAP := 325.0
const FIRST_ROW := 2880.0
const BOSS := Vector2(900, 420)
const INK := Color(0.08, 0.047, 0.025)
const BLOOD := Color(0.40, 0.035, 0.018)
const DASHES := preload("res://art/mapa/riscos.png")
const DASH := Vector2(48, 24)
const DASH_STEP := 34.0
const THREAD := preload("res://art/mapa/fio.png")
const SEALS := [preload("res://art/mapa/lacre_1.png"), preload("res://art/mapa/lacre_2.png"), preload("res://art/mapa/lacre_3.png")]
const HANDS := {
	"menino": preload("res://art/mapa/mao_menino.png"), "gatuno": preload("res://art/mapa/mao_gatuno.png"),
	"faminto": preload("res://art/mapa/mao_faminto.png"), "desenterrado": preload("res://art/mapa/mao_desenterrado.png"),
	"marionetista": preload("res://art/mapa/mao_marionetista.png"), "generico": preload("res://art/mapa/mao_generico.png"),
}
const LAST_HAND := preload("res://art/mapa/mao_final.png")
const DRAWINGS := {
	MapGen.Kind.MEMORY: preload("res://art/mapa/olho.png"), MapGen.Kind.SHOP: preload("res://art/mapa/balanca.png"),
	MapGen.Kind.TREASURE: preload("res://art/mapa/bau.png"),
}
const WIDTHS := {MapGen.Kind.MEMORY: 215.0, MapGen.Kind.SHOP: 235.0, MapGen.Kind.TREASURE: 190.0}

var _spots: Array = []
var _trails := Control.new()
var _stamps: Array = [] # um Sprite2D por sala
var _sizes: Array = [] # a escala de cada carimbo em repouso
var _labels := Control.new()
var _thread := Node2D.new()
var _seals := Node2D.new()
var _open: Array = []
var _ahead := {} # salas a que ainda dá para chegar
var _swell: Array = [] # quanto cada carimbo cresceu com o mouse em cima
var _hovered := -1
var _time := 0.0
var _rivals := {} # número do rival -> EnemyData, para não ler do disco de novo
var _wait := 0.0
var _running := false # o fio está andando
var _fresh := 3 # quadros que ainda pedem um desenho novo


func _init() -> void:
	size_2d_override = Vector2i(SIZE)
	size_2d_override_stretch = true
	transparent_bg = true
	disable_3d = true
	fit_quality()
	canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func fit_quality() -> void:
	size = Vector2i(SIZE * (SHARPNESS[Quality.level] as float))
	_fresh = 3


func _ready() -> void:
	add_to_group(Quality.GROUP)
	for room in RunState.map:
		_spots.append(_spot_of(room))
	for layer: Control in [_trails, _labels]:
		layer.size = SIZE
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_trails)
	for room in RunState.map:
		var stamp := Sprite2D.new()
		stamp.position = _spots[room["id"]]
		add_child(stamp)
		_stamps.append(stamp)
		_sizes.append(1.0)
		_swell.append(0.0)
	add_child(_labels)
	add_child(_thread)
	add_child(_seals)
	_trails.draw.connect(_draw_trails)
	_labels.draw.connect(_draw_labels)
	refresh()


func spot(id: int) -> Vector2:
	return START if id < 0 else _spots[id]


# O raio em que o mouse pega a sala.
func reach(id: int) -> float:
	return 300.0 if RunState.map[id]["kind"] == MapGen.Kind.BOSS else 135.0


# Um pouco fora do prumo, como desenhado à mão; sempre igual para a mesma sala.
func _spot_of(room: Dictionary) -> Vector2:
	if room["kind"] == MapGen.Kind.BOSS:
		return BOSS
	var random := _random(int(room["id"]) * 7919)
	var wobble := Vector2(random.randf_range(-40.0, 40.0), random.randf_range(-42.0, 42.0))
	return Vector2(SIZE.x / 2 + (int(room["col"]) - MapGen.COLS / 2) * COL_GAP, FIRST_ROW - int(room["row"]) * ROW_GAP) + wobble


func _random(salt: int) -> RandomNumberGenerator:
	var random := RandomNumberGenerator.new()
	random.seed = RunState.map_seed + salt
	return random


# Redesenha tudo conforme o que já foi vencido.
func refresh() -> void:
	_fresh = 3
	_open = RunState.available()
	_ahead.clear()
	for id in _open:
		_reach_from(id)
	for room in RunState.map:
		_stamp(room)
	_trails.queue_redraw()
	_labels.queue_redraw()
	_labels.modulate.a = 1.0
	for old in _thread.get_children() + _seals.get_children():
		old.free()
	_press_seal(START, 0)
	var last := -1
	for id in RunState.trail:
		_lay_thread(spot(last), spot(id), 1.0)
		_press_seal(spot(id), int(id) + 1)
		last = id


func _reach_from(id: int) -> void:
	if _ahead.has(id):
		return
	_ahead[id] = true
	for next in RunState.map[id]["next"]:
		_reach_from(next)


func _stamp(room: Dictionary) -> void:
	var id: int = room["id"]
	var kind: int = room["kind"]
	var stamp: Sprite2D = _stamps[id]
	var random := _random(id * 211)
	var width := 215.0
	var ink := INK
	stamp.rotation = random.randf_range(-0.18, 0.18)
	if kind == MapGen.Kind.BOSS:
		stamp.texture = LAST_HAND
		stamp.rotation = 0.0
		width = 560.0
		ink = BLOOD
	elif DRAWINGS.has(kind):
		stamp.texture = DRAWINGS[kind]
		stamp.rotation *= 0.5
		width = WIDTHS[kind]
	else:
		# De longe, todo combate comum é a mão de um estranho; de perto se vê de quem é.
		var hard := kind == MapGen.Kind.HARD
		var rival: String = (RunState.ENEMIES[room["enemy"]] as String).get_file().get_basename()
		stamp.texture = HANDS[rival if hard or _open.has(id) or RunState.trail.has(id) else "generico"]
		if hard:
			ink = BLOOD
	var strength := 0.30
	if _open.has(id):
		strength = 1.0
		width *= 1.12 if kind != MapGen.Kind.BOSS else 1.0
	elif RunState.trail.has(id):
		strength = 0.85
	elif _ahead.has(id):
		strength = 0.74 if kind != MapGen.Kind.BOSS else 0.95
	stamp.modulate = Color(ink, strength * 0.95)
	_sizes[id] = width / stamp.texture.get_width()
	stamp.scale = Vector2.ONE * _sizes[id]


func hover(id: int) -> void:
	_hovered = id


func _process(delta: float) -> void:
	_time += delta
	_wait -= delta
	var breathes := Quality.level != Quality.LOW
	var moving := _running or _fresh > 0
	for id in _open:
		# As salas ao alcance respiram devagar; a do mouse cresce.
		var swell := move_toward(_swell[id], 1.0 if id == _hovered else 0.0, delta * 7.0)
		moving = moving or swell != _swell[id]
		_swell[id] = swell
		_stamps[id].scale = Vector2.ONE * _sizes[id] * (1.0 + (0.025 * sin(_time * 2.6 + id) if breathes else 0.0) + 0.13 * swell)
	if not moving and (not breathes or _wait > 0.0):
		return
	_fresh = maxi(_fresh - 1, 0)
	_wait = BREATH_EVERY
	render_target_update_mode = SubViewport.UPDATE_ONCE


# ---- caminhos ----


# A curva entre duas salas, com folga nas pontas para não passar por cima dos desenhos.
static func _curve(from: Vector2, to: Vector2, bow: float, gap_start: float, gap_end: float) -> Curve2D:
	var way := to - from
	var long := way.length()
	var middle := (from + to) / 2 + way.orthogonal() / long * bow
	var curve := Curve2D.new()
	for i in 25:
		var t := lerpf(gap_start / long, 1.0 - gap_end / long, i / 24.0)
		curve.add_point(from.lerp(middle, t).lerp(middle.lerp(to, t), t))
	return curve


func _draw_trails() -> void:
	for room in RunState.map:
		var id: int = room["id"]
		if int(room["row"]) == 0:
			_trail(-1, id)
		for next in room["next"]:
			_trail(id, next)


func _trail(from: int, to: int) -> void:
	var here := RunState.cleared
	var walked := RunState.trail.has(to) and (from == -1 or RunState.trail.has(from))
	if walked:
		return # ali vai o fio vermelho
	var near := from == here and _open.has(to)
	var start := spot(from)
	var goal := spot(to)
	var gap := 80.0
	if RunState.map[to]["kind"] == MapGen.Kind.BOSS:
		goal = BOSS + Vector2((start.x - BOSS.x) * 0.10, 290.0)
		gap = 30.0
	elif near:
		gap = 170.0 if DRAWINGS.has(RunState.map[to]["kind"]) else 205.0 # o nome fica embaixo do desenho
	var random := _random(from * 100 + to)
	var curve := _curve(start, goal, random.randf_range(-34.0, 34.0), 80.0, gap)
	var strength := 1.0 if near else (0.64 if _ahead.has(from) else 0.28)
	var thick := 1.12 if near else 0.86
	var at := 0.0
	while at < curve.get_baked_length() - 10.0:
		var spot_ := curve.sample_baked(at + 10.0)
		var turn := (curve.sample_baked(at + 20.0) - curve.sample_baked(at)).angle()
		_trails.draw_set_transform(spot_, turn + random.randf_range(-0.05, 0.05), Vector2(random.randf_range(0.62, 0.74), thick * random.randf_range(0.8, 0.95)))
		_trails.draw_texture_rect_region(DASHES, Rect2(-DASH / 2, DASH), Rect2(Vector2(random.randi_range(0, 7) * DASH.x, 0), DASH), Color(INK, strength))
		at += DASH_STEP
	_trails.draw_set_transform(Vector2.ZERO)


# O nome só aparece embaixo das salas ao alcance.
func _draw_labels() -> void:
	var font := UiStyle.title_font(0.7)
	for id in _open:
		var kind: int = RunState.map[id]["kind"]
		if kind == MapGen.Kind.BOSS:
			continue
		var text := title(id)
		var drop: float = {MapGen.Kind.SHOP: 120.0, MapGen.Kind.MEMORY: 122.0}.get(kind, 148.0)
		var fit := Idioma.fit(font, text, COL_GAP - 30.0, 46)
		_labels.draw_string(font, _spots[id] + Vector2(-COL_GAP / 2, drop + 14.0), text, HORIZONTAL_ALIGNMENT_CENTER, COL_GAP, fit, Color(INK, 0.92))


func rival_of(room: Dictionary) -> EnemyData:
	var number: int = room["enemy"]
	if not _rivals.has(number):
		_rivals[number] = load(RunState.ENEMIES[number])
	return _rivals[number]


# Um rival conhecido tem nome; os outros são só um combate.
func title(id: int) -> String:
	var room: Dictionary = RunState.map[id]
	var kind: int = room["kind"]
	if kind == MapGen.Kind.FIGHT or kind == MapGen.Kind.HARD or kind == MapGen.Kind.BOSS:
		var rival := rival_of(room)
		if RunState.knows(rival):
			return Idioma.t(rival.title)
	return Idioma.t(MapGen.KIND_NAMES[kind])


# ---- o fio e os lacres ----


# O fio corre da última sala até a escolhida e o lacre a prende.
func advance(from: int, to: int, sfx: Sfx) -> void:
	_running = true
	create_tween().tween_property(_labels, "modulate:a", 0.0, 0.2) # os nomes saem da frente do fio
	var lines := _lay_thread(spot(from), spot(to), 0.0)
	var run := create_tween()
	run.tween_method(func(done: float) -> void: _pull(lines, spot(from), spot(to), done), 0.0, 1.0, 0.55).set_trans(Tween.TRANS_SINE)
	await run.finished
	var seal := _press_seal(spot(to), to + 1)
	var rest := seal.scale
	seal.scale = rest * 1.7
	seal.modulate.a = 0.0
	var press := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	press.tween_property(seal, "scale", rest, 0.16)
	press.tween_property(seal, "modulate:a", 1.0, 0.1)
	await press.finished
	_running = false
	_fresh = 3
	sfx.play(&"carimbo")


# A sombra e o fio por cima dela.
func _lay_thread(from: Vector2, to: Vector2, done: float) -> Array:
	var lines: Array = []
	for look in [[Vector2(7, 10), 17.0, Color(0, 0, 0, 0.16)], [Vector2(5, 7), 11.0, Color(0, 0, 0, 0.26)], [Vector2.ZERO, 12.0, Color.WHITE]]:
		var line := Line2D.new()
		line.position = look[0]
		line.width = look[1]
		line.default_color = look[2]
		line.joint_mode = Line2D.LINE_JOINT_ROUND
		if look[0] == Vector2.ZERO:
			line.texture = THREAD
			line.texture_mode = Line2D.LINE_TEXTURE_TILE
			line.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		_thread.add_child(line)
		lines.append(line)
	_pull(lines, from, to, done)
	return lines


func _pull(lines: Array, from: Vector2, to: Vector2, done: float) -> void:
	var curve := _curve(from, to, 26.0, 0.0, 0.0)
	var points := PackedVector2Array()
	for i in 33:
		points.append(curve.sample_baked(curve.get_baked_length() * done * i / 32.0))
	for line: Line2D in lines:
		line.points = points


func _press_seal(at: Vector2, number: int) -> Sprite2D:
	var seal := Sprite2D.new()
	seal.texture = SEALS[number % SEALS.size()]
	seal.position = at
	seal.rotation = _random(number * 31).randf_range(-0.25, 0.25)
	seal.scale = Vector2.ONE * 1.02
	_seals.add_child(seal)
	return seal
