class_name LevelCards
extends TableCorner

# Antes de uma run nova: do baralho que está na mesa do menu saem as cartas dos níveis já abertos (no começo do jogo, uma só)
# e param na frente do jogador. Clicar numa já começa a partida; clicar fora devolve todas ao monte.
# Quando um nível novo se abriu, a carta dele chega de costas e se vira.
signal answered(level: int) # 0 = desistiu

const PICTURES := ["", "olho", "mao_generico", "balanca", "", "", "mao_desenterrado", "mao_final", "lacre_3"] # por nível, em art/mapa
const NEAR := 13.5 # da câmera até as cartas
const VEIL_NEAR := 16.0 # e até o véu escuro atrás delas
const VEIL := 0.8
const LIFT := 0.55 # acima do meio da tela, para caber o botão
const IN_ROW := 4
const SIZES := [1.6, 1.2] # o tamanho das cartas com uma ou com duas fileiras
const FLIGHT := 0.45

var _warning := ""
var _ahead: Vector3 # para onde a câmera olha
var _veil := StandardMaterial3D.new()


func _init(sfx: Sfx, table: MenuTable, warning := "") -> void:
	super(sfx, table, 0, null)
	_warning = warning
	_touch = &"passar"
	_ahead = (MenuTable.AT - MenuTable.SEAT).normalized()
	_build_veil()
	_lamp.position = MenuTable.SEAT + _ahead * 2.0
	_lamp.omni_range = 22.0
	_lamp.light_energy = 8.0
	for number in range(1, AshBank.top_level() + 1):
		_steps.append(_add_level.bind(number))
	_steps.append(_rehearse)
	_back.position.x = 533.0
	_hud.draw.connect(_draw_hud)


# De frente para a câmera, a `near` dela; `at` é quanto para a direita e para cima do meio da tela.
func _before(near: float, at := Vector2.ZERO, grown := 1.0) -> Transform3D:
	var up := Vector3.RIGHT.cross(_ahead)
	return Transform3D(Basis(Vector3.RIGHT, -_ahead, -up).scaled(Vector3.ONE * grown), MenuTable.SEAT + _ahead * near + Vector3.RIGHT * at.x + up * at.y)


func _build_veil() -> void:
	_veil.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_veil.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_veil.albedo_color = Color(0.02, 0.01, 0.0, 0.0)
	var plane := PlaneMesh.new()
	plane.size = Vector2(40, 26)
	var veil := MeshInstance3D.new()
	veil.mesh = plane
	veil.material_override = _veil
	veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	veil.transform = _before(VEIL_NEAR)
	_root.add_child(veil)


func _add_level(number: int) -> void:
	var count := AshBank.top_level()
	var rows := 1 if count <= IN_ROW else 2
	var across := ceili(float(count) / rows)
	var row := (number - 1) / across
	var here := across if row == 0 else count - across
	var grown: float = SIZES[rows - 1]
	var at := Vector2((number - 1) % across - (here - 1) / 2.0, (rows - 1) / 2.0 - row) * MenuTable.CARD * Vector2(1.12, 1.06) * grown
	var card := _card(_face(number), 2.0)
	for mesh: MeshInstance3D in card.get_children():
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_put(card, null, _before(NEAR, at + Vector2(0, LIFT), grown))


func _face(number: int) -> TableFace:
	var face := TableFace.new()
	face.heading = Idioma.t("Nível %d") % number
	face.body = Difficulty.RULES[number]
	face.sealed = number < AshBank.top_level()
	if number > 1:
		face.foot = Idioma.t("+%d%% de cinzas") % roundi(Difficulty.ASH_STEP * (number - 1) * 100)
	if number == Difficulty.NO_QUILL:
		face.note = QuillCard.QuillFace.new()
		face.note.size = QuillCard.CARD_SIZE
	elif number == Difficulty.HUSKS:
		face.question = true
	else:
		face.picture = load("res://art/mapa/%s.png" % PICTURES[number])
		face.inked = not PICTURES[number].begins_with("lacre")
	return face


static func _turned(spot: Transform3D) -> Transform3D:
	return spot * Transform3D(Basis(Vector3.BACK, PI), Vector3.ZERO)


# As cartas saem do monte, de costas, e se viram no caminho.
func _opening() -> void:
	var fresh := AshBank.fresh_level()
	for i in _things.size():
		var thing: Dictionary = _things[i]
		thing["node"].transform = _turned(MenuTable.pack_top())
		thing["goal"] = _turned(thing["home"]) if i == fresh - 1 else thing["home"]
	if fresh > 0:
		await get_tree().create_timer(1.1).timeout
		if not _leaving:
			_sfx.play(&"virar", 0.0)
			_things[fresh - 1]["goal"] = _things[fresh - 1]["home"]


func _travel(there: bool) -> void:
	create_tween().tween_property(_veil, "albedo_color:a", VEIL if there else 0.0, FLIGHT)
	if not there:
		chosen = -1
		for thing: Dictionary in _things:
			thing["goal"] = _turned(MenuTable.pack_top())
	await get_tree().create_timer(FLIGHT).timeout


func _begin() -> void:
	_leaving = true
	_sfx.play(&"carimbo")
	answered.emit(chosen + 1)


func _left() -> void:
	answered.emit(0)


func _chose() -> void:
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if chosen >= 0 else CURSOR_ARROW


# A marcada chega um pouco mais perto.
func _raised(thing: Dictionary) -> Transform3D:
	return (thing["goal"] as Transform3D).translated(-_ahead)


func _gui_input(event: InputEvent) -> void:
	if not _there or _leaving or not event is InputEventMouse:
		return
	choose(_thing_at(event.position))
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if chosen >= 0:
			_begin()
		else:
			leave()


func _input(event: InputEvent) -> void:
	super(event)
	if visible and _there and not _leaving and chosen >= 0 and event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_begin()


func _draw_hud() -> void:
	if _warning != "":
		_chalk(_warning, 708, 18, Color(UiStyle.CHALK, 0.8))
