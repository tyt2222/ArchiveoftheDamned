extends Control

# Mapa de salas: cartas deitadas na mesa, à luz de uma vela. O jogador escolhe o caminho; começa à esquerda e vai para a direita.
const TABLE := preload("res://art/fundo/mesa.png")
const BATTLE := "res://scenes/battle/battle.tscn"
const SHOP := "res://scenes/shop/shop.tscn"
const TREASURE := "res://scenes/treasure/treasure.tscn"
const SHARDS := preload("res://art/loja/fragmentos.png")
const START := Vector2(150, 360)
const LEFT := 262.0 # x da primeira fileira
const ROW_GAP := 146.0
const COL_GAP := 122.0
const CARD := Vector2(72, 100)
const PAPER := Color("d9bd8c")
const TOKEN_OFFSET := Vector2(30, -44) # o lacre fica no canto da carta, sem cobrir o desenho
const LIGHT_REACH := 420.0
const REVEAL_ROWS := 7.0
const AMBER := Color(0.82, 0.5, 0.1, 0.95)

var _faces := CardFaces.new()
var _sfx := Sfx.new()
var _hovered := -1
var _time := 0.0
var _token_at := START
var _moving := false
var _locked := false # uma escolha de lembrança aberta
var _spots: Array = []
var _back: Texture2D
var _edges := {} # chave da aresta -> pontos do traço
var _glyphs: Array = []
var _tilt: Array = [] # cada carta caiu um pouco torta na mesa
var _flip: Array = [] # 0 = de costas, 1 = virada para cima
var _lift: Array = [] # quanto a carta está levantada pelo mouse
var _dealt_rows := {} # fileiras cujo som de distribuir já tocou
var _reveal := 0.0 # as cartas são distribuídas fileira por fileira ao abrir
var _light := TableLight.new(0.17)
var _hud := Control.new() # o que fica por cima da luz: rótulo, semente, fragmentos


func _ready() -> void:
	theme = UiStyle.theme()
	add_child(_faces)
	add_child(_sfx)
	for room in RunState.map:
		_spots.append(_spot_of(room))
	_token_at = START if RunState.cleared == -1 else _spots[RunState.cleared]
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_back = _faces.texture(null)
	_build_ink()
	add_child(Mood.backdrop(TABLE, &"mapa"))
	add_child(_light)
	Mood.light(_light, &"mapa")
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.size = Vector2(1280, 720)
	_hud.draw.connect(_draw_hud)
	add_child(_hud)
	var pack := DeckButton.new(_back)
	pack.position = Vector2(1190, 570)
	pack.pressed.connect(_open_deck)
	add_child(pack)
	# Na primeira vez o mapa se desenha devagar; ao voltar de um combate, depressa.
	var draw_time := 2.8 if RunState.cleared == -1 else 1.1
	create_tween().tween_property(self, "_reveal", REVEAL_ROWS, draw_time)


func _build_ink() -> void:
	for room in RunState.map:
		var id: int = room["id"]
		_glyphs.append(MapInk.glyph(room["kind"], RunState.map_seed + id * 57))
		var random := RandomNumberGenerator.new()
		random.seed = RunState.map_seed + id * 211
		_tilt.append(random.randf_range(-0.07, 0.07))
		_flip.append(0.0)
		_lift.append(0.0)
		for next in room["next"]:
			_edges[id * 100 + next] = MapInk.path(_spots[id], _spots[next], RunState.map_seed + id * 13 + next)
		if int(room["row"]) == 0:
			_edges[-(id + 1)] = MapInk.path(START, _spots[id], RunState.map_seed + id * 17, 22.0, 26.0)


# Um pouco fora do prumo, como desenhado à mão; sempre igual para a mesma sala.
func _spot_of(room: Dictionary) -> Vector2:
	var random := RandomNumberGenerator.new()
	random.seed = RunState.map_seed + int(room["id"]) * 7919
	var wobble := Vector2(random.randf_range(-7.0, 7.0), random.randf_range(-6.0, 6.0))
	return Vector2(LEFT + int(room["row"]) * ROW_GAP, 360 + (int(room["col"]) - MapGen.COLS / 2) * COL_GAP) + wobble


func _process(delta: float) -> void:
	_time += delta
	var open := RunState.available()
	var passed := _passed()
	for room in RunState.map:
		var id: int = room["id"]
		var face_up := open.has(id) or passed.has(id)
		var ready := _arrived(room) >= 1.0
		var row: int = room["row"]
		if _arrived(room) > 0.5 and not _dealt_rows.has(row):
			_dealt_rows[row] = true
			_sfx.play(&"comprar", 0.12)
		var before: float = _flip[id]
		_flip[id] = move_toward(_flip[id], 1.0 if face_up and ready else 0.0, delta * 2.6)
		if before < 0.5 and _flip[id] >= 0.5:
			_sfx.play(&"virar", 0.1)
		_lift[id] = move_toward(_lift[id], 1.0 if id == _hovered else 0.0, delta * 7.0)
	# A vela acompanha o lacre; o que fica longe some no escuro.
	var held := _token_at + TOKEN_OFFSET
	_light.set_lights([
		{"at": held, "radius": LIGHT_REACH, "strength": 0.95},
		{"at": Vector2(640, 360), "radius": 760.0, "strength": 0.16},
	])
	queue_redraw()
	_hud.queue_redraw()


func _room_at(at: Vector2) -> int:
	if _moving or _locked or _reveal < REVEAL_ROWS:
		return -1
	for id in RunState.available():
		var offset: Vector2 = (at - _spots[id]).abs()
		if offset.x <= CARD.x / 2 + 4 and offset.y <= CARD.y / 2 + 4:
			return id
	return -1


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var over := _room_at(event.position)
		if over != _hovered:
			_hovered = over
			if over >= 0:
				_sfx.play(&"passar", 0.15)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var chosen := _room_at(event.position)
		if chosen >= 0:
			_enter(chosen)


func _enter(id: int) -> void:
	_moving = true
	_sfx.play(&"carimbo")
	RunState.enter(id)
	# A marca anda até a sala antes de a porta se abrir.
	var walk := create_tween()
	walk.tween_property(self, "_token_at", _spots[id], 0.45).set_trans(Tween.TRANS_SINE)
	await walk.finished
	var kind: int = RunState.room()["kind"]
	if kind == MapGen.Kind.MEMORY:
		_moving = false
		_open_memory()
	elif kind == MapGen.Kind.SHOP:
		Transition.to(SHOP)
	elif kind == MapGen.Kind.TREASURE:
		Transition.to(TREASURE)
	else:
		Transition.to(BATTLE)


func _open_deck() -> void:
	if _locked or _moving:
		return
	_locked = true
	_hovered = -1
	_sfx.play(&"comprar")
	var view := DeckView.new(_faces, _sfx)
	add_child(view)
	view.closed.connect(func() -> void:
		view.queue_free()
		_locked = false)


func _open_memory() -> void:
	_locked = true
	var screen := ResultScreen.new(_sfx)
	add_child(screen)
	screen.show_reward("Uma lembrança", "Escolha uma para recuperar. Ela toma o lugar de um Husk.", "", RunState.reward_choices(), _faces, "Continuar")
	screen.next_fight.connect(func(reward: CardData) -> void:
		RunState.take_reward(reward)
		screen.queue_free()
		_token_at = _spots[RunState.cleared]
		_locked = false)


# ---- desenho ----


# 0 = ainda no monte; 1 = no lugar. As fileiras chegam uma depois da outra.
func _arrived(room: Dictionary) -> float:
	return clampf((_reveal - int(room["row"]) + 0.4) / 0.4, 0.0, 1.0)


func _draw() -> void:
	var open := RunState.available()
	var passed := _passed()
	for room in RunState.map:
		var id: int = room["id"]
		var row := int(room["row"])
		for next in room["next"]:
			_trace(_edges[id * 100 + next], _edge_style(id, next, open, passed), clampf(_reveal - row - 0.5, 0.0, 1.0))
	if RunState.cleared == -1:
		for id in open:
			_trace(_edges[-(id + 1)], {"color": Color(UiStyle.CHALK, 0.5), "width": 2.4, "solid": true}, clampf(_reveal / 0.6, 0.0, 1.0))
		_draw_stack()
	for room in RunState.map:
		_draw_room(room, open, passed)
	_draw_token()


func _passed() -> Dictionary:
	var done := {}
	var id := RunState.cleared
	# As salas vencidas formam um caminho só; refaz de trás para a frente.
	for room in RunState.map:
		if room["row"] <= (RunState.map[id]["row"] if id >= 0 else -1) and _leads_to(room["id"], id):
			done[room["id"]] = true
	return done


func _leads_to(from: int, target: int) -> bool:
	if from == target:
		return true
	for next in RunState.map[from]["next"]:
		if RunState.map[next]["row"] <= RunState.map[target]["row"] and _leads_to(next, target):
			return true
	return false


func _edge_style(from: int, to: int, open: Array, passed: Dictionary) -> Dictionary:
	if from == RunState.cleared and open.has(to):
		return {"color": AMBER, "width": 3.4, "solid": false}
	if passed.has(from) and passed.has(to):
		return {"color": Color(UiStyle.WAX, 0.95), "width": 3.8, "solid": true} # trajeto feito: fio vermelho
	return {"color": Color(UiStyle.CHALK, 0.34), "width": 2.2, "solid": false}


# Traça uma linha de giz até `progress` do comprimento; as que ainda não foram feitas são pontilhadas.
func _trace(points: PackedVector2Array, style: Dictionary, progress: float) -> void:
	var count := int(points.size() * progress)
	if count < 2:
		return
	var color: Color = style["color"]
	var width: float = style["width"]
	if style["solid"]:
		var shown := points.slice(0, count)
		draw_polyline(shown, Color(0, 0, 0, 0.35), width + 2.0, true)
		draw_polyline(shown, color, width, true)
		return
	var i := 0
	while i < count - 1:
		var piece := points.slice(i, mini(i + 3, count))
		if piece.size() >= 2:
			draw_polyline(piece, color, width, true)
		i += 4


# O monte de onde as cartas saem, no começo do caminho.
func _draw_stack() -> void:
	for layer in 4:
		_draw_back(START + Vector2(-layer * 1.5, -layer * 2.0), 0.0, 1.0, 0.0, Color.WHITE, 1.0)


func _draw_back(at: Vector2, tilt: float, size: float, lift: float, tint: Color, squash: float) -> void:
	draw_set_transform(at + Vector2(5, 7) * (1.0 + lift), tilt, Vector2(size * squash, size))
	draw_rect(Rect2(-CARD / 2, CARD), Color(0, 0, 0, 0.45))
	draw_set_transform(at, tilt, Vector2(size * squash, size))
	draw_texture_rect(_back, Rect2(-CARD / 2, CARD), false, tint)
	draw_set_transform(Vector2.ZERO)


func _draw_room(room: Dictionary, open: Array, passed: Dictionary) -> void:
	var id: int = room["id"]
	var kind: int = room["kind"]
	var arrived := _arrived(room)
	if arrived <= 0.0:
		return
	var eased := 1.0 - pow(1.0 - arrived, 3.0)
	var at := START.lerp(_spots[id], eased) + Vector2(0, -sin(arrived * PI) * 26.0)
	var tilt: float = _tilt[id] * eased + (1.0 - eased) * 0.5
	var lift: float = _lift[id]
	var size := (1.0 if kind != MapGen.Kind.BOSS else 1.16) + 0.12 * lift
	var reachable := open.has(id)
	var done := passed.has(id)
	var hard := kind == MapGen.Kind.HARD or kind == MapGen.Kind.BOSS
	at.y -= 7.0 * lift
	if reachable and arrived >= 1.0:
		var glow := 0.5 + sin(_time * 4.0) * 0.18
		draw_set_transform(at, tilt, Vector2.ONE * (size + 0.08))
		draw_rect(Rect2(-CARD / 2 - Vector2(3, 3), CARD + Vector2(6, 6)), Color(0.95, 0.62, 0.18, glow), false, 3.0)
		draw_set_transform(Vector2.ZERO)
	var flip: float = _flip[id]
	if flip < 0.5:
		var tint := Color(1.0, 0.72, 0.66) if hard else Color.WHITE
		_draw_back(at, tilt, size, lift, tint, maxf(absf(1.0 - 2.0 * flip), 0.02))
		return
	var squash := maxf(absf(2.0 * flip - 1.0), 0.02)
	draw_set_transform(at + Vector2(5, 7) * (1.0 + lift), tilt, Vector2(size * squash, size))
	draw_rect(Rect2(-CARD / 2, CARD), Color(0, 0, 0, 0.45))
	draw_set_transform(at, tilt, Vector2(size * squash, size))
	var paper := PAPER if not done else PAPER.darkened(0.2)
	draw_rect(Rect2(-CARD / 2, CARD), paper)
	draw_rect(Rect2(-CARD / 2, CARD), Color(UiStyle.INK, 0.8), false, 2.0)
	draw_rect(Rect2(-CARD / 2 + Vector2(5, 5), CARD - Vector2(10, 10)), Color(UiStyle.INK, 0.35), false, 1.0)
	draw_rect(Rect2(-CARD / 2, Vector2(CARD.x, CARD.y * 0.35)), Color(1, 0.95, 0.8, 0.12))
	draw_rect(Rect2(Vector2(-CARD.x / 2, CARD.y * 0.18), Vector2(CARD.x, CARD.y * 0.32)), Color(0.45, 0.3, 0.12, 0.1))
	var ink := UiStyle.WAX if (hard or done) else UiStyle.INK
	draw_string(UiStyle.title_font(0.7), Vector2(-CARD.x / 2, CARD.y / 2 - 11), Idioma.t(MapGen.KIND_NAMES[kind]), HORIZONTAL_ALIGNMENT_CENTER, CARD.x, Idioma.fit(UiStyle.title_font(0.7), Idioma.t(MapGen.KIND_NAMES[kind]), CARD.x - 6, 13), Color(ink, 0.9))
	draw_set_transform(at + Vector2(0, -7) * size, tilt, Vector2(size * squash * 1.7, size * 1.7))
	var glyph_scale := 1.7
	for stroke: PackedVector2Array in _glyphs[id]:
		draw_polyline(stroke, Color(ink, 0.3), 5.6 / glyph_scale, true)
		draw_polyline(stroke, ink, 3.0 / glyph_scale, true)
	if done:
		# Sala vencida: um risco de cera por cima.
		draw_set_transform(at, tilt, Vector2(size * squash, size))
		draw_polyline(PackedVector2Array([Vector2(-28, 38), Vector2(-8, 14), Vector2(10, -12), Vector2(28, -36)]), Color(UiStyle.WAX, 0.7), 3.4, true)
	draw_set_transform(Vector2.ZERO)


# A marca do jogador: o lacre com a fechadura.
func _draw_token() -> void:
	var at := _token_at + TOKEN_OFFSET + Vector2(0, -2 + sin(_time * 2.2) * 1.6)
	var wax := PackedVector2Array()
	for i in 20:
		wax.append(at + Vector2.from_angle(i * TAU / 20) * (17 if i % 2 == 0 else 14.5))
	draw_set_transform(Vector2(2, 3))
	draw_colored_polygon(wax, Color(0, 0, 0, 0.4))
	draw_set_transform(Vector2.ZERO)
	draw_colored_polygon(wax, UiStyle.WAX)
	draw_circle(at + Vector2(0, -3), 3.8, UiStyle.CHALK)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-2, -2), at + Vector2(2, -2), at + Vector2(4, 7), at + Vector2(-4, 7)]), UiStyle.CHALK)


# Por cima da luz: legível mesmo no escuro.
func _draw_hud() -> void:
	var seed_text := Idioma.t("Semente %d") % RunState.map_seed
	if RunState.loop > 0:
		seed_text = Idioma.t("Modo infinito · volta %d") % RunState.loop
	_hud.draw_string_outline(UiStyle.title_font(0.7), Vector2(24, 700), seed_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 5, Color("140c07"))
	_hud.draw_string(UiStyle.title_font(0.7), Vector2(24, 700), seed_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UiStyle.CHALK)
	_draw_label()
	_draw_fragments()


func _draw_label() -> void:
	var text := ""
	var rule := ""
	if _hovered >= 0:
		var room: Dictionary = RunState.map[_hovered]
		text = Idioma.t(MapGen.KIND_NAMES[room["kind"]])
		if room["kind"] == MapGen.Kind.FIGHT or room["kind"] == MapGen.Kind.HARD or room["kind"] == MapGen.Kind.BOSS:
			var rival: EnemyData = load(RunState.ENEMIES[room["enemy"]])
			text += ": " + (Idioma.t(rival.title) if RunState.knows(rival) else "???")
			rule = Idioma.t(rival.rule_text) if RunState.knows(rival) else ""
	elif not _moving and not _locked and _reveal >= REVEAL_ROWS:
		text = Idioma.t("Escolha a próxima carta")
	if text.is_empty():
		return
	if not rule.is_empty():
		var note := Rect2(390, 692, 500, 22)
		UiStyle.draw_paper(_hud, note, Color("cdb184"), 7, Vector2(2, 3))
		_hud.draw_string(UiStyle.text_font(), Vector2(note.position.x, note.end.y - 5), rule, HORIZONTAL_ALIGNMENT_CENTER, note.size.x, Idioma.fit(UiStyle.text_font(), rule, note.size.x - 14, 17), UiStyle.INK)
	var strip := Rect2(430, 652, 420, 34)
	UiStyle.draw_paper(_hud, strip, Color("cdb184"), 5, Vector2(3, 4))
	_hud.draw_string(UiStyle.title_font(0.7), Vector2(strip.position.x, strip.end.y - 9), text, HORIZONTAL_ALIGNMENT_CENTER, strip.size.x, Idioma.fit(UiStyle.title_font(0.7), text, strip.size.x - 18, 21), UiStyle.INK)


# Quantos fragmentos o jogador tem, no canto de baixo à direita.
func _draw_fragments() -> void:
	var text := "× %d" % RunState.fragments
	var font := UiStyle.title_font(0.7)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var at := Vector2(1256 - width, 700)
	_hud.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 6, Color("140c07"))
	_hud.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UiStyle.CHALK)
	_hud.draw_texture_rect_region(SHARDS, Rect2(at + Vector2(-40, -30), Vector2(38, 38)), Rect2(0, 0, 256, 256))
