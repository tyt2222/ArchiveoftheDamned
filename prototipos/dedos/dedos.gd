extends "res://scenes/battle/battle.gd"

# Protótipo jogável: a vida é a mão. Dano que passa pelas cartas fecha dedos; com os cinco fechados, acabou.
const FingerBattle := preload("res://prototipos/dedos/finger_battle.gd")
const FingerHand := preload("res://prototipos/dedos/finger_hand.gd")
const FingerMarks := preload("res://prototipos/dedos/finger_marks.gd")
const FingerNote := preload("res://prototipos/dedos/finger_note.gd")
const MY_REST := Vector2(1128, 452) # a ponta do dedo médio da sua mão
const MY_ANGLE := PI - 0.42
const LINES := {
	&"dedo3": ["Ai! Agora eu vou mais rápido."],
	&"dedo2": ["Chega de brincar. Passa tudo pra cá!"],
	&"dedo1": ["Espera. A gente pode conversar..."],
	&"oferta": ["Você fez isso de propósito?", "Corajoso. Ou burro."],
}

static var rival := "gatuno"
static var resist := [3, 3] # sua mão, mão do rival

var _my_hand: HandRig3D
var _marks: Array = []
var _offer_tip := HintNote.new() # o que acontece ao clicar na sua mão
var _over_hand := false
var _mouse_at := Vector2.INF # a mesa 3D entrega o mouse por evento
var _said := 5 # dedos do rival na última fala
var _told := [15, 15] # a vida que está na tela


func _init() -> void:
	battle = FingerBattle.new()
	_forecast = FingerNote.new()


func _ready() -> void:
	RunState.quill = false
	super()
	_low_said = true
	if _hand_profile().model != null: # a da Mercenária ainda é 2D: só os lacres contam os dedos dela
		_enemy_hand = _swap_hand(_enemy_hand)
	_my_hand = FingerHand.new()
	var profile: HandProfile = load("res://data/hands/generico.tres").duplicate()
	profile.vary = false
	profile.drum_every = Vector2.ZERO
	profile.finger_limits = PackedFloat32Array()
	profile.style = &""
	_my_hand.profile = profile
	_my_hand.position = MY_REST
	_my_hand.home = MY_REST
	_my_hand.rotation = MY_ANGLE
	_my_hand.scale = Vector2.ONE * HAND_ART_SCALE
	_my_hand.z_index = 1
	add_child(_my_hand)
	for side in 2:
		var marks := FingerMarks.new()
		marks.resist = battle.resist[side]
		marks.position = Vector2(1062, 410) if side == BattleManager.PLAYER else Vector2(58, 322)
		marks.z_index = 2
		add_child(marks)
		_marks.append(marks)
	_offer_tip.position = Vector2(950, 296)
	add_child(_offer_tip)
	_refresh()
	_show_life()


# A mão de fábrica do duelo sai, e no lugar entra a que fecha os dedos.
func _swap_hand(old: HandRig) -> HandRig:
	var hand := FingerHand.new()
	hand.profile = _hand_profile()
	hand.position = old.position
	hand.home = ENEMY_REST
	hand.rotation = old.rotation
	hand.scale = old.scale
	hand.z_index = old.z_index
	add_child(hand)
	move_child(hand, old.get_index())
	old.queue_free()
	return hand


func _setup_battle() -> void:
	enemy = _rival().duplicate()
	if rival == "gatuno":
		enemy.lines = enemy.lines.merged(LINES)
		battle.swift = true
	_voice.voice = enemy.voice
	_voice.lines = enemy.lines
	battle.rule = enemy.rule
	battle.ai_style = enemy.ai
	battle.vault = enemy.vault
	if enemy.vault != null:
		_treasury.prepare()
	battle.resist = resist.duplicate()
	battle.start(RunState.deck, enemy.cards)
	_dress_table()


func _hand_profile() -> HandProfile:
	return _rival().hand


func _rival() -> EnemyData:
	return load("res://data/enemies/%s.tres" % rival)


func _teaches() -> bool:
	return false


func _life_spot(side: int) -> Vector2:
	var rest := MY_REST if side == BattleManager.PLAYER else ENEMY_REST
	return rest + Vector2.UP.rotated(MY_ANGLE if side == BattleManager.PLAYER else HAND_ANGLE) * 95.0


func _life_under(at: Vector2) -> bool:
	return at.distance_to(_life_spot(BattleManager.ENEMY)) < 115.0


func _life_text(amount: int) -> String:
	return "-%d" % amount


func _ends_duel(lane: int, target: int) -> bool:
	var other := 1 - battle.active
	if battle.traps[other] != null and not battle.hold_trap:
		return false
	var attacker := battle.board.get_creature(battle.active, lane)
	if target == BattleManager.DIRECT:
		return battle.life[other] <= battle.direct_hit(attacker.data)
	var defender := battle.board.get_creature(other, target)
	var open := defender.position == Creature.Position.ATAQUE and not defender.face_down
	if not open and not BattleManager.pierces(attacker.data):
		return false
	return battle.life[other] <= battle.hit(attacker.data, defender.data) - defender.hp


func _process(delta: float) -> void:
	super(delta)
	if _my_hand != null:
		_follow_marks(delta)
		_watch_hand()
		_my_hand.set_lamps([{"at": Vector2(640, 330), "radius": 640.0, "strength": 0.62}, {"at": Vector2(1010, 560), "radius": 420.0, "strength": 0.4}] + _candles.light_points())


# Os lacres são da mão em descanso: somem quando ela sai e voltam quando ela volta.
func _follow_marks(delta: float) -> void:
	for side in _marks.size():
		var hand: HandRig = _my_hand if side == BattleManager.PLAYER else _enemy_hand
		var rest := MY_REST if side == BattleManager.PLAYER else ENEMY_REST
		var away := hand.gripping or hand.pointing or hand.position.distance_to(rest) > 45.0
		_marks[side].modulate.a = move_toward(_marks[side].modulate.a, 0.0 if away else 1.0, delta * (7.0 if away else 3.0))


# Com o mouse sobre a sua mão, o dedo que se fecharia se encolhe e um bilhete diz o que se ganha.
func _watch_hand() -> void:
	var over: bool = not _busy and _aiming < 0 and _dragged == null and battle.can_offer() \
			and _mouse_at.distance_to(_life_spot(BattleManager.PLAYER)) < 75.0
	if over == _over_hand:
		return
	_over_hand = over
	_my_hand.tease = over
	if over:
		_offer_tip.present("Fechar um dedo", [["Clique na mão para perder um dedo. Em troca, acenda as velas ou compre 2 cartas.", UiStyle.INK]])
		_sfx.play(&"pegar")
	else:
		_offer_tip.visible = false


# Quem acende como alvo é a mão, não o baralho.
func _start_aim(lane: int) -> void:
	super(lane)
	_pile_counts[BattleManager.ENEMY].calling = false


# ---- os dedos na tela ----


func _release_mills() -> void:
	super()
	_show_life()


func _refresh() -> void:
	super()
	if _my_hand == null:
		return
	_show_life()
	_danger.level = 1.0 if battle.fingers(BattleManager.PLAYER) == 1 and not battle.is_over() else 0.0
	if battle.fingers(BattleManager.ENEMY) <= 2:
		rival_hand._theft_wait = mini(rival_hand._theft_wait, 1) # desesperado: tenta furtar todo turno


# As mãos passam a mostrar a vida de agora; quem apanhou recua.
func _show_life() -> void:
	if _my_hand == null:
		return
	for side in 2:
		var life: int = battle.life[side]
		var hand: HandRig = _my_hand if side == BattleManager.PLAYER else _enemy_hand
		if hand is FingerHand:
			hand.set_life(life, battle.resist[side])
		_marks[side].life = life
		if life < _told[side]:
			_flinch(side, hand)
		_told[side] = life
	var left: int = battle.fingers(BattleManager.ENEMY)
	if left < _said and left <= 3 and left > 0:
		_voice.hush()
		_react(StringName("dedo%d" % left))
		var news := "Último dedo!" if left == 1 else ""
		if enemy.steals and left > 1:
			news = "Mãos rápidas: compra 1 carta a mais" if left == 3 else "Desespero: tenta furtar todo turno"
		effect_player._float_text(Vector2(190, 352), news, Color("ffd35a"))
	_said = left


func _flinch(side: int, hand: HandRig) -> void:
	_sfx.play(&"golpe")
	hand.slap()
	var back := Vector2.UP.rotated(MY_ANGLE if side == BattleManager.PLAYER else HAND_ANGLE) * 26.0
	if side == BattleManager.ENEMY:
		_hand_velocity += back * 34.0
		return
	var jolt := create_tween()
	jolt.tween_property(hand, "position", MY_REST + back, 0.07).set_ease(Tween.EASE_OUT)
	jolt.tween_property(hand, "position", MY_REST, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ---- fechar um dedo de propósito ----


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse_at = make_input_local(event).position
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not _busy and _aiming < 0 and _my_hand != null:
		if make_input_local(event).position.distance_to(_life_spot(BattleManager.PLAYER)) < 75.0:
			get_viewport().set_input_as_handled()
			_offer()
			return
	super(event)


func _offer() -> void:
	if _busy:
		return
	if not battle.can_offer():
		effect_player._float_text(_life_spot(BattleManager.PLAYER) + Vector2(-60, -70), _why_no_offer(), UiStyle.CHALK)
		_sfx.play(&"negado", 0.0)
		return
	var action := await _ask_action("Fechar um dedo", [["velas", "Acender as velas"], ["cartas", "Comprar 2 cartas"]], Vector2(1070, 400))
	if action == "" or not battle.offer(action == "velas"):
		return
	_sfx.play(&"comprar" if action == "cartas" else &"nitida")
	_voice.hush()
	_react(&"oferta")
	_refresh()
	progressed.emit()


func _why_no_offer() -> String:
	if battle.offered:
		return "só um por turno"
	if battle.phase != BattleManager.Phase.PRINCIPAL:
		return "a batalha já começou"
	return "é o último dedo"


# ---- fim ----


# A mão fechada larga a mesa.
func _show_result() -> void:
	var won: bool = battle.winner == BattleManager.PLAYER
	_busy = true
	var loser: HandRig = _enemy_hand if won else _my_hand
	_hand_scripted = true
	await get_tree().create_timer(0.8, false).timeout
	var leave := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	leave.tween_property(loser, "position", loser.position + Vector2.UP.rotated(loser.rotation) * 620.0, 1.3)
	await leave.finished
	var sign := _add_tag(Vector2(390, 290), Vector2(500, 96), 24)
	sign.text = "A mão dele se fechou. Você venceu!" if won else "Sua mão se fechou. Fim."
	sign.z_index = 9
	var again := _add_tag(Vector2(490, 396), Vector2(300, 40), 18)
	again.text = "F5 joga de novo"
	again.z_index = 9
