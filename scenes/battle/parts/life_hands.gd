class_name LifeHands
extends RefCounted

# As duas mãos como vida: o dano que passa pelas cartas fecha os dedos, e os lacres contam quanto falta.
# Recebe o duelo e usa o estado dele (b).

const REST := Vector2(1128, 452) # a ponta do dedo médio da sua mão
const ANGLE := PI - 0.42
const MARKS := [Vector2(1062, 410), Vector2(58, 322)]
const REACH := [75.0, 115.0] # a que distância do meio da mão o clique ainda vale: sua, dele
const AWAY := 45.0 # longe assim do descanso, os lacres somem

var mine: FingerHand3D
var marks: Array = []
var holding := false # o golpe ainda não chegou na tela: a vida antiga continua à mostra
var _tip := HintNote.new()
var _over := false
var _offers := false # o bilhete aberto fala em fechar um dedo
var _mouse := Vector2.INF
var _told: Array = [0, 0] # a vida que está na tela
var _said := BattleManager.FINGERS # dedos do rival na última fala

var b: BattleScene


func _init(battle_scene: BattleScene) -> void:
	b = battle_scene


func build() -> void:
	mine = FingerHand3D.new()
	var profile: HandProfile = load("res://data/hands/generico.tres").duplicate()
	profile.vary = false
	profile.drum_every = Vector2.ZERO
	profile.finger_limits = PackedFloat32Array()
	profile.style = &""
	profile.accessories = Relics.worn(b._relics())
	mine.profile = profile
	mine.position = REST
	mine.home = REST
	mine.rotation = ANGLE
	mine.scale = Vector2.ONE * b.HAND_ART_SCALE
	mine.z_index = 1
	b.add_child(mine)
	for side in 2:
		var row := FingerMarks.new()
		row.position = MARKS[side]
		row.z_index = 2
		b.add_child(row)
		marks.append(row)
	_tip.position = Vector2(950, 296)
	b.add_child(_tip)


# O duelo já tem as regras do rival: a tela começa com a vida dele.
func start() -> void:
	for side in 2:
		marks[side].resist = b.battle.resist[side]
	_told = b.battle.life.duplicate()
	_said = b.battle.fingers(BattleManager.ENEMY)
	show()


func hand(side: int) -> HandRig:
	return mine if side == BattleManager.PLAYER else b._enemy_hand


func spot(side: int) -> Vector2:
	var rest := REST if side == BattleManager.PLAYER else b.ENEMY_REST
	return rest + Vector2.UP.rotated(ANGLE if side == BattleManager.PLAYER else b.HAND_ANGLE) * 95.0


func under(side: int, at: Vector2) -> bool:
	return at.distance_to(spot(side)) < REACH[side]


# A vida que a tela deve mostrar: o que um efeito ainda vai ferir continua inteiro até ele chegar.
func _shown(side: int) -> int:
	var life: int = b.battle.life[side]
	for event: Dictionary in b._effects:
		if event.has("wound") and event["to"].x == side:
			life += event["wound"]
	return mini(life, BattleManager.FINGERS * b.battle.resist[side])


func on_hurt(side: int, amount: int) -> void:
	var cause: Dictionary = {} if b._effects.is_empty() else b._effects[-1]
	if (cause.get("kind") == &"susto" or cause.get("kind") == &"garoa") and cause["to"].x == side and not cause.has("wound"):
		cause["wound"] = amount


func show() -> void:
	if holding or marks.is_empty():
		return
	for side in 2:
		var life := _shown(side)
		var rig := hand(side)
		if rig is FingerHand3D:
			rig.set_life(life, b.battle.resist[side])
		marks[side].life = life
		marks[side].tired = b.battle.fatigue_next(side)
		var change: int = life - _told[side]
		_told[side] = life
		if change < 0:
			b.effect_player._float_text(spot(side), "-%d" % -change, Color("ff6b5a"))
			_flinch(side, rig)
		elif change > 0:
			b.effect_player._float_text(spot(side), "+%d" % change, Color("a8d671"))
	_follow_rival()


# Com três dedos o rival muda de jeito, e no último ele sente.
func _follow_rival() -> void:
	var left := ceili(float(_told[BattleManager.ENEMY]) / b.battle.resist[BattleManager.ENEMY])
	if left > 0 and left < _said:
		if left == 1:
			b._voice.hush()
			b._react(&"ultimo")
		elif _said > BattleManager.RAGE_FINGERS and left <= BattleManager.RAGE_FINGERS:
			b._voice.hush()
			b._react(&"dedos")
		if _said > BattleManager.RAGE_FINGERS and left <= BattleManager.RAGE_FINGERS and b.enemy.rage_text != "":
			_warn(b.enemy.rage_text)
	_said = left


# Como ele muda fica escrito por um tempo, no lugar da regra dele, sem cobrir a mesa.
func _warn(text: String) -> void:
	var tag := b._add_tag(Vector2(466, 62), Vector2(384, 26), 15)
	tag.text = text
	tag.z_index = 7
	tag.modulate.a = 0.0
	var show_up := tag.create_tween()
	show_up.tween_property(tag, "modulate:a", 1.0, 0.3)
	show_up.tween_interval(5.0)
	show_up.tween_property(tag, "modulate:a", 0.0, 0.5)
	show_up.tween_callback(tag.queue_free)


func _flinch(side: int, rig: HandRig) -> void:
	b._sfx.play(&"golpe")
	rig.slap()
	var back := Vector2.UP.rotated(rig.rotation) * 26.0
	if side == BattleManager.ENEMY:
		b._hand_velocity += back * 34.0
		return
	var jolt := b.create_tween()
	jolt.tween_property(rig, "position", REST + back, 0.07).set_ease(Tween.EASE_OUT)
	jolt.tween_property(rig, "position", REST, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# Os lacres são da mão em descanso: somem quando ela sai e voltam quando ela volta.
func process(delta: float) -> void:
	if marks.is_empty():
		return
	for side in 2:
		var rig := hand(side)
		var rest := REST if side == BattleManager.PLAYER else b.ENEMY_REST
		var away := rig.gripping or rig.pointing or rig.position.distance_to(rest) > AWAY
		marks[side].self_modulate.a = move_toward(marks[side].self_modulate.a, 0.0 if away else 1.0, delta * (7.0 if away else 3.0))
	_watch()


# A relíquia que agiu dá um pulo na mão, e o nome dela aparece ao lado.
func on_relic(id: StringName) -> void:
	mine.nudge_accessory(id)
	b.effect_player._float_text(spot(BattleManager.PLAYER) + Vector2(-150, -110), Relics.title(id), Color("f3e3bd"))


func point(at: Vector2) -> void:
	_mouse = at


# Com o mouse sobre a sua mão, o dedo que se fecharia se encolhe e um bilhete diz o que se ganha.
func _watch() -> void:
	var offers := b._can_offer()
	var over: bool = not b._busy and b._aiming < 0 and b._dragged == null and (offers or not b.battle.relics.is_empty()) and under(BattleManager.PLAYER, _mouse)
	if over == _over and (offers == _offers or not over):
		return
	_over = over
	_offers = offers
	mine.tease = over and offers
	if over:
		var lines: Array = []
		if offers:
			lines.append([_offer_text("Clique na mão para perder um dedo. Em troca, acenda as velas ou compre %d cartas."), UiStyle.INK])
		for id: StringName in b.battle.relics:
			lines.append([Idioma.t(Relics.title(id)) + ": " + Idioma.t(Relics.text(id)), UiStyle.WAX])
		_tip.present("Fechar um dedo" if offers else "Relíquias", lines)
		_tip.position.y = 386.0 - _tip.size.y # cresce para cima, sem cobrir a mão
		b._sfx.play(&"pegar")
	else:
		_tip.visible = false


func ask_offer() -> void:
	if not b._can_offer():
		b.effect_player._float_text(spot(BattleManager.PLAYER) + Vector2(-60, -70), _why_not(), UiStyle.CHALK)
		b._sfx.play(&"negado", 0.0)
		return
	var action := await b._ask_action("Fechar um dedo", [["velas", "Acender as velas"], ["cartas", _offer_text("Comprar %d cartas")]], Vector2(1070, 400))
	if action == "" or not b.battle.offer(action == "velas"):
		return
	b._sfx.play(&"comprar" if action == "cartas" else &"nitida")
	b._voice.hush()
	b._react(&"oferta")
	b._refresh()
	b.progressed.emit()


func _offer_text(text: String) -> String:
	return Idioma.t(text) % b.battle.offer_cards()


func _why_not() -> String:
	if b.battle.offered:
		return "só um dedo por turno"
	if b.battle.phase != BattleManager.Phase.PRINCIPAL:
		return "a batalha já começou"
	return "é o seu último dedo"


# A mão que se fechou larga a mesa.
func leave(side: int) -> void:
	var rig := hand(side)
	if side == BattleManager.ENEMY:
		b._hand_scripted = true
	var slide := b.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	slide.tween_property(rig, "position", rig.position + Vector2.UP.rotated(rig.rotation) * 620.0, 1.1)
	await slide.finished


# As duas mãos abertas, sem passar pelo duelo: para as cenas depois dele.
func reopen() -> void:
	for side in 2:
		if hand(side) is FingerHand3D:
			hand(side).set_life(BattleManager.FINGERS, 1)
