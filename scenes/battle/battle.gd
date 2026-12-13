extends Control

# Duelo em 2D, visto de cima. Formas simples até a arte final existir.
const ENEMY_DELAY := 0.8
const RESULT_DELAY := 1.3
const MAP_SCENE := "res://scenes/map/map.tscn"
const HIT_STOP := 0.11 # a pausa no instante do impacto
const SLOW_SPEED := 0.3 # velocidade do golpe que decide o duelo
const SLOW_ZOOM := 1.18
const TIP_DELAY := 0.35 # tempo parado sobre a carta até o bilhete aparecer
const LOW_DECK := 5
const FOCUS_TIME := 1.5 # a carta evoluída entrando em foco
const TABLE := preload("res://art/fundo/mesa.png")
const FACE_SIZE := CardFace.SIZE
const CARD_SCALE := 0.28 # cartas na mesa
const CARD_SIZE := FACE_SIZE * CARD_SCALE
const DEFENSE_SCALE := CARD_SCALE * 0.82 # deitada, a carta precisa caber na gaveta
const NO_TARGET := -2
const DRAG_START := 12.0 # quanto o mouse anda antes de um clique virar arrasto
const HAND_SCALE := 0.36 # cartas na sua mão
const LANE_X := [532.0, 642.0, 752.0]
const ROW_Y := [388.0, 212.0] # centro das fileiras: jogador, rival
const PILE_Y := [404.0, 212.0] # o seu monte fica um pouco abaixo da fileira
const DISCARD_POS := Vector2(908.0, 450.0)
const PILE_X := 348.0
const GUARD_RADIUS := 150.0 # quão perto da sala da Nobre um terreno seu consegue chegar
const MILL_SHOWN := 6 # no máximo, quantas cartas apagadas aparecem de uma vez
# Nada fica numa grade perfeita: [deslocamento, giro] de cada gaveta, por lado.
const SCATTER := [
	[[Vector2(-4, 9), -0.045], [Vector2(2, -5), 0.018], [Vector2(5, 7), 0.052]],
	[[Vector2(3, -6), 0.048], [Vector2(-5, 6), -0.022], [Vector2(2, -4), -0.04]],
]
const PILE_TILT := [-0.06, 0.07]
const DISCARD_TILT := 0.09
const HAND_Y := 612.0
const HAND_WIDTH := 760.0
const HOVER_LIFT := 34.0
const HOVER_SCALE := 1.14
const FAN_STEP := 74.0 # distância entre cartas: elas se sobrepõem em leque
const FAN_TURN := 0.075
const DISCARD_TARGET := Board.LANES
const TERRAIN_TARGET := Board.LANES + 1
const ARM_TARGET := Board.LANES + 2 # a armadilha vai para trás do seu monte
const CAST_TARGET := Board.LANES + 3 # a magia se usa soltando sobre a mesa
const ARM_AT := Vector2(46, 14) # onde a carta armada fica, em relação ao monte
const ARM_TILT := [-0.2, 0.22]
const TERRAIN_POS := Vector2(902.0, 298.0) # à direita, no meio das duas fileiras
const TERRAIN_TILT := -0.04
# Tons (sombra, meio, luz) para onde a mesa puxa com cada terreno em jogo.
const TERRAIN_TINTS := {
	&"fogueira": [Color("1f0a03"), Color("7a3410"), Color("f0a04a")],
	&"jardim": [Color("0b1207"), Color("3a4a1e"), Color("a9b866")],
	&"porao": [Color("0b0c0e"), Color("34373c"), Color("8d929a")],
	&"goteira": [Color("061014"), Color("1d3c46"), Color("6f9ca6")],
	&"tesouro": [Color("140903"), Color("6a4310"), Color("f2c65a")],
}
const TINT_STRENGTH := 0.65 # a cor do rival ainda aparece por baixo
const TINT_SECONDS := 1.6
const TINT_PARAMS := ["shadow_color", "mid_color", "high_color"]
# Mão do adversário: fica no canto superior esquerdo.
const HAND_ART_SCALE := 0.3
const HAND_ANGLE := -0.42
const ENEMY_REST := Vector2(155, 285)
const HAND_TOP := Vector2(330, -150) # fora da tela: onde o rival guarda as cartas
const GRIP := 40.0 # a carta sobra além da ponta dos dedos, para aparecer
const HAND_REACH := 0.3 # quanto ela avança em direção às gavetas
# O furto: a mão se arrasta até a carta e volta devagar; dá tempo de estapear.
# As pedras guardadas ficam enfileiradas no canto de baixo, à direita.
const GEM_SHELF := Vector2(962, 584)
const GEM_SHELF_STEP := 36.0
const GEM_SHELF_SIZE := 30.0
const GEM_GAP := GEM_SHELF_SIZE * 1.1 # uma pedra não fica em cima da outra
const THEFT_CREEP := 1.3
const THEFT_ESCAPE := 1.7
const THEFT_EXIT := Vector2(110, -130) # foge pelo canto, sem passar atrás do balão de fala
const SLAP_RADIUS := 125.0
# Para apontar, o braço gira em torno de um ombro fora da tela.
const SHOULDER := Vector2(-60, -60)
const POINT_REACH := 470.0
const POINT_MIN_Y := 190.0 # abaixo do balão de fala

# Uma carta foi jogada ou um turno inteiro terminou.
signal progressed

var battle := BattleManager.new()
var enemy: EnemyData
var _table: TextureRect
var _busy := false
var _evolved: Array = []
var _focusing := {} # gaveta -> quando a carta dali começou a entrar em foco
var _danger := DangerPulse.new()
var _slots: Array = []
var _table_cards: Control
var _armed_cards: Array = [null, null] # a carta virada de cada armadilha, atrás do monte
var _table_nodes := {}
var _shown_terrain: CardData # o terreno que está desenhado na mesa
var _vault_pending := false # a sala já vale na regra, mas a mão ainda não a baixou
var _tinted := &"" # terreno cuja cor a mesa está usando
var _table_tones: Array = [] # as cores da mesa sem terreno
var _river: River
var _hearth: Hearth
var _garden: Garden
var _cellar: Cellar
var _treasury: Treasury
var _other_hand: HandRig # só aparece para oferecer as gemas
var _shelved: Array = [] # as pedras que o jogador já tem, na mesa
var _effects: Array = [] # habilidades que agiram e ainda não foram animadas
var _theft_wait := 2 # turnos do rival até ele tentar furtar
var _stealing := false # a mão está furtando: o clique nela é um tapa
var _slapped := false
var _hand: Control
var _dragged: CardSprite
var _hovered: CardSprite
var _faces := CardFaces.new()
var _sfx := Sfx.new()
var _ended := false
var _preview: TextureRect
var _forecast := HintNote.new() # o que a carta arrastada vai fazer
var _tip := HintNote.new() # o que a carta sob o mouse faz
var _tip_card: CardSprite
var _tip_wait := 0.0
var _doomed: CardSprite # a carta rival que cairia com a jogada em vista
var _aiming := -1 # gaveta da carta que está escolhendo alvo
var _arrow := AttackArrow.new()
var _pressed_lane := -1 # carta da mesa com o botão ainda apertado
var _pressed_at := Vector2.ZERO
var _slowed := false
var _music_db := 0.0
var _pile_counts: Array = [null, null]
var _enemy_info: Label
var _rule_info: Label
var _lane_slots: Array = [] # SlotView das gavetas, dos dois lados
var _smudge: Control # o nome borrado de um rival que ainda não mostrou a que veio
var _candles := FocusCandles.new()
var _light := TableLight.new(0.42)
# Cartas que o rival já comprou mas a mão ainda não tirou do monte.
var _held_draws := 0
var _rival_hand := 0 # cartas na mão do rival, como a mesa já mostrou
var _threads: Array = [] # os fios vermelhos do Elo
var _quill: QuillCard
var _voice := HandVoice.new()
var _low_said := false
var _started := false
var _end_button: Button
var _actions: VBoxContainer
var _enemy_hand: HandRig
var _enemy_target := ENEMY_REST
var _hand_velocity := Vector2.ZERO
var _jerk_goal := ENEMY_REST # destino atrasado das mãos que andam aos trancos
var _jerk_left := 0.0
var _hand_scripted := false
var _carried: CardSprite
var _point_target := Vector2.INF
var _gun_leaving := false # a mão sai com a arma, que continua à mostra até sumir da tela


func _ready() -> void:
	theme = UiStyle.theme()
	add_child(_faces)
	add_child(_sfx)
	_build_table()
	_build_hud()
	battle.drew.connect(func(side: int, amount: int) -> void:
		if _started and side == BattleManager.ENEMY:
			_held_draws += amount)
	battle.evolved.connect(func(side: int, lane: int) -> void:
		_evolved.append(Vector2i(side, lane))
		if side == BattleManager.PLAYER:
			_react(&"nitida")
		_sfx.play(&"nitida", 0.0))
	battle.manual_side = BattleManager.PLAYER
	battle.revived.connect(_on_revived)
	battle.tide.connect(func(amount: int) -> void:
		_float_text(Vector2(PILE_X, PILE_Y[BattleManager.PLAYER]), Idioma.t("-%d maré") % amount, Color("7fb4d9"))
		_sfx.play(&"apagar"))
	battle.rule_used.connect(_reveal_rival)
	battle.dripped.connect(_on_drip)
	battle.milled.connect(_on_milled)
	battle.bloomed.connect(_on_bloom)
	battle.acted.connect(func(event: Dictionary) -> void:
		_vault_pending = _vault_pending or event["kind"] == &"cofre"
		_effects.append(event))
	_setup_battle()
	_show_rule()
	if RunState.quill:
		battle.revive_pool = RunState.deck.duplicate()
		_place_quill(RunState.quill_pos, RunState.quill_turn)
	_candles.movable = true
	_started = true
	_candles.new_turn(battle.essence[BattleManager.PLAYER])
	_refresh()
	_react(&"entrada")


func _place_quill(at: Vector2, turn: float) -> void:
	_quill = QuillCard.new()
	_quill.position = at
	_quill.rotation = turn
	_quill.z_index = 1
	_quill.moved.connect(func(pos: Vector2, angle: float) -> void:
		RunState.quill_pos = pos
		RunState.quill_turn = angle)
	add_child(_quill)


# As memórias apagadas saem do monte, a tinta se desfaz até sobrar papel em branco, e o papel queima.
func _on_milled(side: int, cards: Array) -> void:
	var pile: DeckPile = _pile_counts[side]
	for i in mini(cards.size(), MILL_SHOWN):
		get_tree().create_timer(i * 0.32, false).timeout.connect(_forget_card.bind(pile, cards[i]))


func _forget_card(pile: DeckPile, card: CardData) -> void:
	if not is_inside_tree():
		return
	var top := pile.top_center()
	var ghost := _make_card(self, card, top, -1, pile.rotation, CARD_SCALE)
	ghost.z_index = 2
	ghost.lift = 0.45
	var out := top + Vector2(randf_range(54.0, 84.0), randf_range(-16.0, 16.0))
	var slide := create_tween().set_parallel().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	slide.tween_property(ghost, "position", out - FACE_SIZE / 2, 0.45)
	slide.tween_property(ghost, "rotation", pile.rotation + randf_range(-0.16, 0.16), 0.45)
	_sfx.play(&"apagar", 0.12)
	var ink := ghost.forget_ink(1.15)
	ink.tween_callback(func() -> void:
		if is_instance_valid(ghost) and ghost.is_inside_tree():
			Embers.burst(self, out, FACE_SIZE * CARD_SCALE, ghost.rotation)
			ghost.burn_away(0.8))


# A Goteira pingou: um respingo grande em cada monte.
func _on_drip(amount: int) -> void:
	for side in 2:
		var pile := Vector2(PILE_X, PILE_Y[side])
		_river.splash(pile, 1.9)
		_float_text(pile, Idioma.t("-%d goteira") % amount, Color("7fb4d9"))
	_sfx.play(&"apagar")


# O Jardim curou: brotam flores em volta da carta.
func _on_bloom(side: int, lane: int, amount: int) -> void:
	_garden.bloom(_lane_center(side, lane), CARD_SIZE / 2)
	_float_text(_lane_center(side, lane), "+%d" % amount, Color("a8d671"))
	_sfx.play(&"florescer")


# Na água as cartas da mesa balançam, cada uma no seu tempo.
func _bob_cards() -> void:
	var time := Time.get_ticks_msec() / 1000.0
	for card: CardSprite in _table_cards.get_children():
		var phase := card.position.x * 0.05 + card.position.y * 0.03
		card.look = Vector2(sin(time * 1.7 + phase), cos(time * 1.3 + phase)) * 0.13 * _river.amount


# O terreno em jogo muda a mesa.
func _show_terrain_mood() -> void:
	if _vault_pending:
		return
	var water := battle.terrain != null and battle.terrain.id == &"goteira"
	var fire := battle.terrain != null and battle.terrain.id == &"fogueira"
	if water and not _river.flooded:
		_sfx.play(&"agua")
	if fire and not _hearth.burning:
		_sfx.play(&"fogo")
	var garden := battle.terrain != null and battle.terrain.id == &"jardim"
	if garden and not _garden.growing:
		_sfx.play(&"jardim")
	_garden.growing = garden
	var cellar := battle.terrain != null and battle.terrain.id == &"porao"
	if cellar and not _cellar.closing:
		_sfx.play(&"porao")
	_cellar.closing = cellar
	var treasure := battle.terrain != null and battle.terrain.id == &"tesouro"
	if treasure and not _treasury.opened:
		_sfx.play(&"balanca")
	_treasury.opened = treasure
	_river.flooded = water
	_hearth.burning = fire
	_tint_table()


# A cor da mesa acompanha o terreno, mudando aos poucos.
func _tint_table() -> void:
	var id: StringName = battle.terrain.id if battle.terrain != null else &""
	if id == _tinted:
		return
	_tinted = id
	var grade: ShaderMaterial = _table.material
	if _table_tones.is_empty():
		for param: String in TINT_PARAMS:
			_table_tones.append(grade.get_shader_parameter(param))
	var tween := create_tween().set_parallel()
	for i in TINT_PARAMS.size():
		var goal: Color = _table_tones[i]
		if TERRAIN_TINTS.has(id):
			goal = goal.lerp(TERRAIN_TINTS[id][i], TINT_STRENGTH)
		tween.tween_property(grade, "shader_parameter/" + TINT_PARAMS[i], goal, TINT_SECONDS)


# O monte acabou e a carta do Quill rasgou: o jogador ganha mais uma vida.
func _on_revived(_side: int) -> void:
	RunState.quill = false
	RunState.quill_torn = true
	RunState.autosave() # rasgada, nunca volta, nem fechando o jogo
	if _quill != null:
		_quill.tear(_sfx)
		_quill = null
	_low_said = false


# ---- pontos que o tutorial sobrescreve ----


func _setup_battle() -> void:
	enemy = RunState.current_enemy()
	_voice.voice = enemy.voice
	_voice.lines = enemy.lines
	battle.rule = enemy.rule
	battle.ai_style = enemy.ai
	battle.vault = enemy.vault
	if enemy.vault != null:
		_treasury.prepare()
	battle.start(RunState.deck, RunState.empowered(enemy.cards))
	_dress_table()


# Um dos fundos do rival. Sai da semente e da sala: continuar a run mostra o mesmo.
func _dress_table() -> void:
	if enemy.backgrounds.is_empty():
		return
	var pick := posmod(hash(Vector2i(RunState.map_seed, RunState.node)), enemy.backgrounds.size())
	_table.texture = enemy.backgrounds[pick]
	_table.material = Mood.rival_grade(enemy)


# Quem o jogador ainda não viu agir aparece com o nome borrado e sem a regra.
func _show_rule() -> void:
	_rule_info.text = enemy.rule_text
	_rule_info.visible = not enemy.rule_text.is_empty() and RunState.knows(enemy)
	if RunState.knows(enemy):
		_mark_locked()
		return
	_smudge = Control.new()
	_smudge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_smudge.size = _enemy_info.size
	_smudge.draw.connect(_draw_smudge)
	_enemy_info.add_child(_smudge)


# O nome escrito muitas vezes, cada vez um pouco fora do lugar: tinta que escorreu.
func _draw_smudge() -> void:
	var font := UiStyle.typed_font()
	var base := Vector2(0, _smudge.size.y / 2 + 6)
	for ring in [[4.0, 10], [8.0, 14]]:
		for i in ring[1]:
			var off: Vector2 = Vector2.from_angle(TAU * i / ring[1]) * ring[0] * Vector2(1.0, 0.55)
			_smudge.draw_string(font, base + off, Idioma.t(enemy.title), HORIZONTAL_ALIGNMENT_CENTER, _smudge.size.x, 18, Color(UiStyle.INK, 0.07))


func _mark_locked() -> void:
	for i in _lane_slots.size():
		if battle.is_locked(i % Board.LANES):
			_lane_slots[i].text = "Trancada"
			_lane_slots[i].queue_redraw()


# O rival usou a habilidade pela primeira vez: o nome fica nítido e a regra aparece.
func _reveal_rival() -> void:
	if enemy.generic or RunState.knows(enemy):
		return
	RunState.learn(enemy)
	_enemy_info.text = enemy.title
	_enemy_info.add_theme_color_override("font_color", Color(UiStyle.INK, 0.0))
	var reveal := create_tween().set_parallel()
	reveal.tween_method(func(alpha: float) -> void: _enemy_info.add_theme_color_override("font_color", Color(UiStyle.INK, alpha)), 0.0, 1.0, 0.8)
	reveal.tween_property(_smudge, "modulate:a", 0.0, 0.8)
	_rule_info.visible = true
	_rule_info.modulate.a = 0.0
	reveal.tween_property(_rule_info, "modulate:a", 1.0, 0.6).set_delay(0.5)
	_mark_locked()
	_sfx.play(&"nitida", 0.0)


# A gaveta trancada não tem um momento próprio na regra: a mão vai lá e tranca, na primeira vez.
func _show_lock() -> void:
	if enemy.rule != &"trancada" or RunState.knows(enemy):
		return
	_enemy_target = _reach_for(_lane_center(BattleManager.ENEMY, BattleManager.LOCKED_LANE))
	await get_tree().create_timer(0.7, false).timeout
	_enemy_hand.slap()
	_sfx.play(&"carimbo")
	_shake(7.0)
	_reveal_rival()
	await get_tree().create_timer(0.9, false).timeout
	_enemy_target = ENEMY_REST


func _hand_profile() -> HandProfile:
	return RunState.current_enemy().hand


func _is_allowed(_hand_index: int, _target: int) -> bool:
	return true


func _can_end_turn() -> bool:
	return true


# `action`: "ataque" ou "virada" ao baixar; "atacar", "virar" ou "posicao" numa carta da mesa.
func _is_action_allowed(_lane: int, _action: String) -> bool:
	return true


func _is_attack_allowed(_lane: int, _target: int) -> bool:
	return true


func _react(kind: StringName) -> void:
	_voice.react(kind)


func _can_click_pile() -> bool:
	return true


func _play_enemy_turn() -> void:
	var before := _enemy_lanes()
	EnemyAI.play_turn(battle)
	await _enemy_reach(before)


# [gaveta, alvo] do próximo ataque do rival, ou [] quando ele terminou.
func _next_enemy_attack() -> Array:
	return EnemyAI.next_attack(battle)


func _show_result() -> void:
	await get_tree().create_timer(RESULT_DELAY, false).timeout
	if battle.winner == BattleManager.PLAYER and enemy.other_hand != null:
		await _offer_gems()
	var screen := ResultScreen.new(_sfx)
	add_child(screen)
	screen.retry.connect(func() -> void: Transition.reload())
	screen.restart.connect(func() -> void:
		RunState.start_run()
		Transition.to(MAP_SCENE))
	screen.next_fight.connect(func(reward: CardData) -> void:
		RunState.take_reward(reward)
		Transition.to(MAP_SCENE))
	screen.endless.connect(func() -> void:
		RunState.enter_endless()
		Transition.to(MAP_SCENE))
	if battle.winner == BattleManager.PLAYER:
		RunState.defeated += 1
	if battle.winner != BattleManager.PLAYER:
		screen.show_defeat(enemy.title if RunState.knows(enemy) else "O desconhecido")
	elif RunState.is_boss_fight():
		RunState.finish_run()
		screen.show_run_won()
	else:
		var gained := RunState.fragment_reward()
		RunState.add_fragments(gained)
		screen.show_victory(enemy.title if RunState.knows(enemy) else "O desconhecido", RunState.reward_choices(), _faces, gained)


func _build_table() -> void:
	_table = _make_table_picture()
	add_child(_table)
	_river = River.new(Rect2(_table.position, _table.size), TERRAIN_POS)
	add_child(_river) # por cima da madeira e por baixo das gavetas e das cartas
	_hearth = Hearth.new(Rect2(_table.position, _table.size), TERRAIN_POS)
	add_child(_hearth)
	_garden = Garden.new(Rect2(_table.position, _table.size), TERRAIN_POS)
	add_child(_garden)
	_cellar = Cellar.new(Rect2(_table.position, _table.size), TERRAIN_POS)
	add_child(_cellar)
	_treasury = Treasury.new(Rect2(_table.position, _table.size), TERRAIN_POS)
	_treasury.items = _things_on_table
	add_child(_treasury)
	_river.landed.connect(_sfx.play.bind(&"pingo", 0.15))

	for side in 2:
		for lane in Board.LANES:
			var slot := _add_slot(_lane_center(side, lane), Board.LANE_NAMES[lane], SCATTER[side][lane][1])
			_lane_slots.append(slot)
			if side == BattleManager.PLAYER:
				_slots.append(slot)
		_add_pile(side)
	_slots.append(_add_slot(DISCARD_POS, "Arquivar\n+1 foco", DISCARD_TILT))
	_slots.append(_add_slot(TERRAIN_POS, "Terreno", TERRAIN_TILT))
	var arm_slot := _add_slot(Vector2(PILE_X, PILE_Y[BattleManager.PLAYER]) + ARM_AT, "Armar", ARM_TILT[BattleManager.PLAYER])
	arm_slot.visible = false # só aparece quando se arrasta uma armadilha
	_slots.append(arm_slot)
	var cast_slot := _add_slot(Vector2(642, 300), "Solte para usar", 0.0)
	cast_slot.size = Vector2(520, 330)
	cast_slot.position = Vector2(642, 300) - cast_slot.size / 2
	cast_slot.pivot_offset = cast_slot.size / 2
	cast_slot.visible = false # idem, para uma magia
	_slots.append(cast_slot)
	add_child(_light) # a mesa fica na penumbra; as cartas e as mãos ficam por cima
	Mood.light(_light, &"duelo")
	for i in RunState.gems.size():
		_shelve_gem(StringName(RunState.gems[i]), i)
	_separate_gems()

	_table_cards = _add_layer()
	_enemy_hand = HandRig3D.new() if _hand_profile().model != null else HandRig.new()
	_enemy_hand.profile = _hand_profile()
	_enemy_hand.position = ENEMY_REST
	_enemy_hand.rotation = HAND_ANGLE
	_enemy_hand.scale = Vector2.ONE * HAND_ART_SCALE
	_enemy_hand.z_index = 1 # junto com a carta carregada, acima das placas
	add_child(_enemy_hand)
	_hand = _add_layer()


func _process(delta: float) -> void:
	var lamps: Array = [{"at": Vector2(640, 330), "radius": 640.0, "strength": 0.62}, {"at": Vector2(640, 660), "radius": 400.0, "strength": 0.34}]
	if is_instance_valid(_candles):
		_light.set_lights(lamps + (_candles.light_points() if _candles.visible else []))
	var hand_lamps := lamps + (_candles.light_points() if is_instance_valid(_candles) and _candles.visible else [])
	_enemy_hand.set_lamps(hand_lamps)
	if is_instance_valid(_other_hand):
		_other_hand.set_lamps(hand_lamps)
	if _tip_card != null and _tip_wait > 0.0:
		_tip_wait -= delta
		if _tip_wait <= 0.0:
			_show_tip()
	if _river.visible:
		_bob_cards()
	if _hand_scripted:
		_hand_velocity = Vector2.ZERO
		return
	var goal := _enemy_target
	var angle := HAND_ANGLE
	var pointing := (_point_target != Vector2.INF or _gun_leaving) and _carried == null
	if pointing and not _gun_leaving:
		var toward := _point_target - SHOULDER
		var direction := toward.normalized()
		angle = clampf(atan2(-direction.x, direction.y), -1.05, -0.2) # sem torcer o braço demais
		# Um leve cutucão repetido, na direção do que está apontando.
		var reach := minf(toward.length() - 60.0, POINT_REACH) + sin(Time.get_ticks_msec() * 0.004) * 6.0
		var index_tip: Vector2 = (_enemy_hand.profile.point_tip - _enemy_hand.profile.tip) * HAND_ART_SCALE
		var tip := SHOULDER + direction * reach
		tip.y = maxf(tip.y, POINT_MIN_Y)
		goal = tip - index_tip.rotated(angle)
	var follow := 1.0 - exp(-delta * 7.0)
	_enemy_hand.pointing = pointing
	# Com peso: arranca, passa um pouco do ponto e assenta; o pulso inclina para onde vai.
	var step := minf(delta, 1.0 / 30.0)
	var profile := _enemy_hand.profile
	if profile.jerk > 0.0 and not pointing:
		_jerk_left -= delta
		if _jerk_left <= 0.0:
			_jerk_left = profile.jerk
			_jerk_goal = _jerk_goal.lerp(goal, 0.6)
		goal = _jerk_goal
	var stiffness := profile.move_stiffness
	var damping := profile.move_damping
	if profile.return_stiffness > 0.0 and _enemy_target == ENEMY_REST and not pointing:
		stiffness = profile.return_stiffness
		damping = profile.return_damping
	_hand_velocity += ((goal - _enemy_hand.position) * stiffness - _hand_velocity * damping) * step
	_enemy_hand.position += _hand_velocity * step
	var lean := clampf(-_hand_velocity.x * 0.00014, -0.14, 0.14)
	_enemy_hand.rotation = lerp_angle(_enemy_hand.rotation, angle + lean, follow)
	# Quanto mais rápida, mais alto ela passa da mesa.
	var rise := clampf(_hand_velocity.length() / 900.0, 0.0, 1.0)
	_enemy_hand.height = lerpf(_enemy_hand.height, 1.0 + rise * 1.1, follow)
	_enemy_hand.scale = Vector2.ONE * HAND_ART_SCALE * (1.0 + (_enemy_hand.height - 1.0) * 0.06)
	if _carried:
		# Os dedos seguram a borda; o resto da carta fica à mostra.
		_carried.position = _held_point() - FACE_SIZE / 2
		_carried.rotation = _enemy_hand.rotation


# Centro da carta que a mão está segurando.
func _held_point() -> Vector2:
	return _enemy_hand.position + Vector2(0, GRIP).rotated(_enemy_hand.rotation)


# Onde a ponta dos dedos precisa estar para a carta ficar em `center`.
func _reach_for(center: Vector2) -> Vector2:
	return center - Vector2(0, GRIP).rotated(HAND_ANGLE)


func _carry_card() -> void:
	_carried = _make_card(_table_cards, null, _held_point(), -1, _enemy_hand.rotation)
	_carried.z_index = 1
	_carried.lift = 1.0


func point_at(target: Vector2) -> void:
	_point_target = target


func stop_pointing() -> void:
	_point_target = Vector2.INF


# Avança só um pouco em direção ao ponto, sem mostrar o fim do braço.
func _lean(target: Vector2) -> Vector2:
	var at := ENEMY_REST.lerp(target, HAND_REACH)
	at.y = minf(at.y, HandRig.ARM_LENGTH * HAND_ART_SCALE * cos(HAND_ANGLE) - 12.0)
	return at


# A mesa. Um pouco maior que a tela, para o tremor do tapa não mostrar a borda.
func _make_table_picture() -> TextureRect:
	var table := TextureRect.new()
	table.texture = TABLE
	table.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	table.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	table.position = Vector2(-24, -24)
	table.size = Vector2(1328, 768)
	table.material = Mood.grade(&"duelo")
	return table


func _add_layer() -> Control:
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	return layer


func _lane_center(side: int, lane: int) -> Vector2:
	return Vector2(LANE_X[lane], ROW_Y[side]) + SCATTER[side][lane][0]


func _add_slot(center: Vector2, text: String, turn: float) -> SlotView:
	var slot := SlotView.new(text)
	slot.size = CARD_SIZE + Vector2(10, 10)
	slot.position = center - slot.size / 2
	slot.pivot_offset = slot.size / 2
	slot.rotation = turn
	add_child(slot)
	return slot


func _add_pile(side: int) -> void:
	var pile := DeckPile.new()
	pile.size = CARD_SIZE
	pile.back = _faces.texture(null)
	pile.position = Vector2(PILE_X, PILE_Y[side]) - CARD_SIZE / 2
	pile.pivot_offset = CARD_SIZE / 2
	pile.rotation = PILE_TILT[side]
	add_child(pile)
	_pile_counts[side] = pile


func _add_label(parent: Node, at: Vector2, width: float) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = at
	label.size.x = width
	parent.add_child(label)
	return label


# Texto sobre uma etiqueta de papel.
func _add_tag(at: Vector2, area: Vector2, font_size: int) -> Label:
	var label := _add_label(self, at, area.x)
	label.size = area
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiStyle.ink_label(label, UiStyle.typed_font(), font_size)
	UiStyle.back_with_paper(label)
	return label


func _build_hud() -> void:
	_candles.position = Vector2(20, 420)
	add_child(_candles)
	_preview = TextureRect.new()
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview.position = Vector2(1056, 130)
	_preview.z_index = 6 # por cima dos botões
	_preview.size = FACE_SIZE * 0.68
	_preview.visible = false
	var shade := Panel.new()
	var cast := StyleBoxFlat.new()
	cast.bg_color = Color(0, 0, 0, 0.4)
	cast.set_corner_radius_all(14)
	cast.shadow_color = Color(0, 0, 0, 0.3)
	cast.shadow_size = 16
	shade.add_theme_stylebox_override("panel", cast)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.show_behind_parent = true
	shade.position = Vector2(14, 18)
	shade.size = _preview.size - Vector2(12, 12)
	_preview.add_child(shade)
	add_child(_preview)
	add_child(_danger)
	_danger.beat.connect(func() -> void: _sfx.play(&"coracao", 0.0))
	add_child(_arrow)
	add_child(_forecast)
	add_child(_tip)
	_enemy_info = _add_tag(Vector2(542, 14), Vector2(200, 42), 18)
	var held := HandCount.new(func() -> int: return _rival_hand)
	held.position = Vector2(212, 4)
	_enemy_info.add_child(held)
	_rule_info = _add_tag(Vector2(462, 62), Vector2(360, 20), 11)

	_voice.z_index = 6
	add_child(_voice)

	_actions = VBoxContainer.new()
	_actions.position = Vector2(1030, 640)
	_actions.custom_minimum_size.x = 236
	_actions.add_theme_constant_override("separation", 10)
	add_child(_actions)

	_end_button = PaperButton.new("Encerrar turno", Color("c08a3c"), UiStyle.INK, 22)
	_end_button.custom_minimum_size.y = 58
	_end_button.pressed.connect(_on_end_turn)
	_actions.add_child(_end_button)


func _make_card(parent: Control, card: CardData, center: Vector2, hp := -1, turn := 0.0, card_scale := CARD_SCALE) -> CardSprite:
	var foil := 0.0 if card == null or card.stage == CardData.Stage.VAGA else 0.3
	var view := CardSprite.new(_face_of(card, hp), foil)
	parent.add_child(view)
	if card != null:
		view.set_meta("card", card)
	view.scale = Vector2.ONE * card_scale
	view.rotation = turn
	view.position = center - FACE_SIZE / 2
	if card != null and card.id == &"tesouro": # a sala da Nobre vem dourada
		view.set_gold(1.0)
	if card != null and card.gem != &"":
		view.set_gem(card.gem)
	return view


# A face com o ataque que a carta tem agora, contando o terreno.
func _face_of(card: CardData, hp := -1) -> Texture2D:
	return _faces.texture(card, hp, battle.attack_bonus(card) if battle != null else 0)


func _unhandled_input(event: InputEvent) -> void:
	if _stealing:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
				and make_input_local(event).position.distance_to(_held_point()) < SLAP_RADIUS:
			_slapped = true
		return
	if _aiming >= 0 and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_cancel_aim()
		return
	if not event is InputEventMouse:
		return
	var at: Vector2 = make_input_local(event).position
	if event is InputEventMouseMotion:
		if _dragged:
			_dragged.position = at - FACE_SIZE / 2
			if _near_vault(at):
				_guard_vault(at)
			else:
				_update_forecast(at)
		elif _aiming >= 0:
			_update_aim(at)
		elif _pressed_lane >= 0:
			if at.distance_to(_pressed_at) > DRAG_START:
				_drag_attack(_pressed_lane, at)
		else:
			_hover(_pick_hand_card(at))
			if _hovered:
				# A carta se inclina na direção do mouse.
				var offset := (at - _hovered.position - FACE_SIZE / 2) / (FACE_SIZE * HAND_SCALE)
				_hovered.look = Vector2(offset.y, -offset.x) * 0.7
			_show_preview(at)
			_aim_tip(at)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed and _aiming >= 0:
			_cancel_aim()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and not _busy and not battle.is_over():
			if _contains(_pile_counts[BattleManager.PLAYER], at):
				_click_pile()
				return
			_dragged = _pick_hand_card(at)
			if _dragged:
				_aim_tip(Vector2.INF)
				_hovered = null
				_dragged.look = Vector2.ZERO
				_dragged.move_to_front()
				_dragged.rotation = 0.0
				_dragged.scale = Vector2.ONE * HAND_SCALE
				_dragged.z_index = 5 # acima do escurecimento do tutorial
				_dragged.lift = 1.0
				_sfx.play(&"pegar")
				_highlight_targets(_dragged.get_meta("hand_index"))
				_candles.preview_cost = battle.hands[BattleManager.PLAYER][_dragged.get_meta("hand_index")].cost
				return
			_pressed_lane = _own_card_at(at)
			_pressed_at = at
		elif not event.pressed:
			if _dragged:
				_drop(at)
			elif _aiming >= 0:
				var target := _aim_at(at)
				if target == NO_TARGET:
					_cancel_aim()
				else:
					_player_attack(_aiming, target)
			elif _pressed_lane >= 0:
				var lane := _pressed_lane
				_pressed_lane = -1
				if not _busy:
					_open_actions(lane)


# Segurar a carta da mesa e arrastar puxa a seta do ataque.
func _drag_attack(lane: int, at: Vector2) -> void:
	_pressed_lane = -1
	if _busy or battle.is_over():
		return
	if not battle.attack_targets(lane).any(func(target: int) -> bool: return _is_attack_allowed(lane, target)):
		_float_text(_lane_center(BattleManager.PLAYER, lane), _why_no_attack(lane), UiStyle.CHALK)
		_sfx.play(&"negado", 0.0)
		return
	_sfx.play(&"pegar")
	_start_aim(lane)
	_update_aim(at)


# Gaveta da sua carta sob o ponto, ou -1.
func _own_card_at(at: Vector2) -> int:
	for lane in Board.LANES:
		var card: CardSprite = _table_nodes.get(Vector2i(BattleManager.PLAYER, lane))
		if card != null and _contains(card, at):
			return lane
	return -1


# O que o clique oferece: virar. Virada, a carta se revela; aberta, troca entre ataque e defesa.
func _actions_for(lane: int) -> Array:
	var player := BattleManager.PLAYER
	var options: Array = []
	if battle.can_flip(player, lane):
		options.append(["virar", "Virar"])
	if battle.can_change_position(player, lane):
		options.append(["posicao", "Virar"])
	return options.filter(func(option: Array) -> bool: return _is_action_allowed(lane, option[0]))


# Por que o clique não oferece nada.
func _why_idle(lane: int) -> String:
	var creature := battle.board.get_creature(BattleManager.PLAYER, lane)
	if not battle.attack_targets(lane).is_empty():
		return "arraste até o alvo"
	if battle.can_draw(BattleManager.PLAYER):
		return "compre primeiro"
	if creature.fresh:
		return "acabou de chegar"
	if creature.attacked:
		return "já atacou"
	if creature.moved:
		return "já virou"
	return "a batalha já começou"


func _why_no_attack(lane: int) -> String:
	var creature := battle.board.get_creature(BattleManager.PLAYER, lane)
	if battle.can_draw(BattleManager.PLAYER):
		return "compre primeiro"
	if creature.face_down:
		return "vire primeiro"
	if creature.position == Creature.Position.DEFESA:
		return "está em defesa"
	if creature.attacked:
		return "já atacou"
	if creature.data.atk <= 0:
		return "ela não ataca"
	if creature.fresh:
		return "acabou de chegar"
	return "não pode atacar agora"


func _open_actions(lane: int) -> void:
	var options := _actions_for(lane)
	var center := _lane_center(BattleManager.PLAYER, lane)
	if options.is_empty():
		_float_text(center, _why_idle(lane), UiStyle.CHALK)
		_sfx.play(&"negado", 0.0)
		return
	var creature := battle.board.get_creature(BattleManager.PLAYER, lane)
	var action := await _ask_action(creature.data.title, options, center - Vector2(0, CARD_SIZE.y / 2 + 8))
	var spot := Vector2i(BattleManager.PLAYER, lane)
	var before := _look(_table_nodes[spot])
	var done := false
	if action == "virar":
		done = battle.flip(BattleManager.PLAYER, lane)
	elif action == "posicao":
		done = battle.change_position(BattleManager.PLAYER, lane)
	if not done:
		return
	_sfx.play(&"baixar" if action == "virar" else &"passar", 0.0)
	_busy = true
	if _effects.is_empty():
		_refresh()
	else:
		_end_button.disabled = true
		_redraw_card(BattleManager.PLAYER, lane) # o alvo continua na mesa até o efeito chegar
	if _table_nodes.has(spot):
		_animate_turn(_table_nodes[spot], before)
		await get_tree().create_timer(CardSprite.TURN_TIME, false).timeout
	await _play_effects()
	_busy = false
	_refresh()
	progressed.emit()


# A aparência de uma carta na mesa: [face, giro, tamanho].
func _look(card: CardSprite) -> Array:
	return [card.texture, card.rotation, card.scale.x]


# Faz a carta já redesenhada sair da aparência antiga e virar até a nova.
func _animate_turn(card: CardSprite, before: Array) -> void:
	var after := _look(card)
	card.texture = before[0]
	card.rotation = before[1]
	card.scale = Vector2.ONE * before[2]
	card.turn_to(after[0], after[1], after[2])


func _ask_action(title: String, options: Array, at: Vector2) -> String:
	_hover(null)
	_aim_tip(Vector2.INF)
	_preview.visible = false
	_busy = true
	var note := ActionNote.new(title, options, at)
	add_child(note)
	var action: String = await note.chosen
	note.queue_free()
	_busy = false
	return action


# ---- escolher o alvo ----


func _start_aim(lane: int) -> void:
	_aiming = lane
	_aim_tip(Vector2.INF)
	_preview.visible = false
	var card: CardSprite = _table_nodes[Vector2i(BattleManager.PLAYER, lane)]
	card.position.y -= 14.0
	card.lift = 0.8
	card.z_index = 5
	card.set_meta("rest", card.rotation)
	for target in battle.attack_targets(lane):
		if not _is_attack_allowed(lane, target):
			continue
		if target == BattleManager.DIRECT:
			_pile_counts[BattleManager.ENEMY].calling = true
		else:
			_lane_slots[Board.LANES + target].highlighted = true
			_table_nodes[Vector2i(BattleManager.ENEMY, target)].modulate = Color(1.3, 1.15, 0.9)
	_update_aim(Vector2.INF)


# Alvo permitido sob o ponto, ou NO_TARGET.
func _aim_at(at: Vector2) -> int:
	if at == Vector2.INF:
		return NO_TARGET
	for target in battle.attack_targets(_aiming):
		if not _is_attack_allowed(_aiming, target):
			continue
		if target == BattleManager.DIRECT:
			if _contains(_pile_counts[BattleManager.ENEMY], at):
				return target
		elif _contains(_lane_slots[Board.LANES + target], at) or _contains(_table_nodes[Vector2i(BattleManager.ENEMY, target)], at):
			return target
	return NO_TARGET


func _update_aim(at: Vector2) -> void:
	_clear_forecast()
	var target := _aim_at(at)
	var from := _lane_center(BattleManager.PLAYER, _aiming) - Vector2(0, 14)
	var aimer: CardSprite = _table_nodes[Vector2i(BattleManager.PLAYER, _aiming)]
	_turn_card(aimer, _pile_angle(BattleManager.PLAYER, _aiming) if target == BattleManager.DIRECT else aimer.get_meta("rest"))
	if at == Vector2.INF:
		_arrow.visible = false
	elif target == NO_TARGET:
		_arrow.point(from, at, false)
	else:
		var goal := Vector2(PILE_X, PILE_Y[BattleManager.ENEMY]) if target == BattleManager.DIRECT else _lane_center(BattleManager.ENEMY, target)
		_arrow.point(from, goal, true)
	if target == NO_TARGET:
		var direct: bool = BattleManager.DIRECT in battle.attack_targets(_aiming)
		_forecast.present("Escolha o alvo", [["Solte sobre o monte rival." if direct else "Solte sobre uma carta rival.", UiStyle.INK]])
	else:
		var outcome := PlayForecast.of_attack(battle, _aiming, target)
		_present_forecast("Se atacar aqui", outcome["lines"])
		if outcome["kills"]:
			_doom(target)
	_forecast.position = Vector2(1000, 250)


func _cancel_aim() -> void:
	if _aiming < 0:
		return
	var aimer: CardSprite = _table_nodes[Vector2i(BattleManager.PLAYER, _aiming)]
	_turn_card(aimer, aimer.get_meta("rest"))
	_stop_aim()
	_refresh()


func _stop_aim() -> void:
	_pressed_lane = -1
	if _aiming < 0:
		return
	_aiming = -1
	_arrow.visible = false
	_clear_forecast()
	for slot: SlotView in _lane_slots:
		slot.highlighted = false
	_pile_counts[BattleManager.ENEMY].calling = false


func _player_attack(lane: int, target: int) -> void:
	_stop_aim()
	_refresh_table() # devolve as cartas ao lugar antes do golpe
	_busy = true
	_end_button.disabled = true
	await _animate_attack(lane, target)
	_busy = false
	_refresh()
	progressed.emit()


# A carta aparece na lupa com o mesmo material que tem na mesa: ouro, pedra, relevo e luz.
func _preview_look(card: CardSprite) -> Material:
	var shine: ShaderMaterial = card.material
	var look: ShaderMaterial = shine.duplicate()
	look.set_shader_parameter("card_size", _preview.size)
	look.set_shader_parameter("tilt_x", 0.0)
	look.set_shader_parameter("tilt_y", 0.0)
	return look


# A luz da lupa fica no mesmo lugar, em relação à carta ampliada, em que o cursor está sobre a carta da mesa.
func _preview_light(card: CardSprite, at: Vector2) -> Vector3:
	var spot := (at - card.get_transform() * (card.size / 2.0)) / (card.size * card.scale)
	var lit := _preview.position + _preview.size / 2.0 + spot.clamp(Vector2(-0.6, -0.6), Vector2(0.6, 0.6)) * _preview.size
	return Vector3(lit.x, lit.y, 1.0)


# Lupa: a carta da mesa sob o mouse aparece grande à direita. As suas viradas também.
func _show_preview(at: Vector2) -> void:
	_preview.visible = false
	var mine: CardSprite = _armed_cards[BattleManager.PLAYER]
	if is_instance_valid(mine) and _contains(mine, at):
		_preview.texture = mine.get_meta("front", mine.texture)
		var plain := ShaderMaterial.new()
		plain.shader = CardSprite.SHADER
		plain.set_shader_parameter("card_size", _preview.size)
		plain.set_shader_parameter("local_light", _preview_light(mine, at))
		_preview.material = plain
		_preview.visible = true
		return
	for card: CardSprite in _table_cards.get_children():
		if _contains(card, at):
			_preview.texture = card.get_meta("front", card.texture)
			var seen := _preview_look(card)
			seen.set_shader_parameter("local_light", _preview_light(card, at))
			_preview.material = seen
			_preview.visible = true


# Enquanto a carta é arrastada sobre uma gaveta livre, conta o que vai acontecer ali.
func _update_forecast(at: Vector2) -> void:
	_clear_forecast()
	var player := BattleManager.PLAYER
	var index: int = _dragged.get_meta("hand_index")
	var lane := _target_at(at)
	if lane == TERRAIN_TARGET and _is_allowed(index, lane) and battle.can_play_terrain(player, index):
		_present_forecast("Se preparar o terreno", PlayForecast.of_terrain(battle, battle.hands[player][index])["lines"])
		_forecast.position = Vector2(1000, 250)
		return
	if lane < 0 or lane >= Board.LANES or not _is_allowed(index, lane) or not battle.can_play(player, index, lane):
		return
	var outcome := PlayForecast.of_summon(battle, battle.hands[player][index], lane)
	_present_forecast("Se jogar aberta", outcome["lines"])
	_forecast.position = Vector2(1000, 250)
	if outcome["kills"]:
		_doom(lane)


func _present_forecast(title: String, forecast: Array) -> void:
	var tones := {PlayForecast.GOOD: Color("2f5a2a"), PlayForecast.NEUTRAL: UiStyle.INK, PlayForecast.BAD: UiStyle.WAX}
	var lines: Array = []
	for line in forecast:
		lines.append([line[0], tones[line[1]]])
	_forecast.present(title, lines)


# Pinta de vermelho a carta rival que cairia.
func _doom(lane: int) -> void:
	_doomed = _table_nodes.get(Vector2i(BattleManager.ENEMY, lane))
	if _doomed:
		_doomed.modulate = Color(1.5, 0.55, 0.5)


func _clear_forecast() -> void:
	_forecast.visible = false
	if is_instance_valid(_doomed):
		_doomed.modulate = Color(1.3, 1.15, 0.9) if _aiming >= 0 else Color.WHITE
	_doomed = null


# A carta sob o mouse, da mão ou da mesa; depois de um instante aparece a explicação.
func _aim_tip(at: Vector2) -> void:
	var card: CardSprite = null
	if at != Vector2.INF:
		card = _hovered
		if card == null:
			for other: CardSprite in _table_cards.get_children():
				if _contains(other, at):
					card = other
	if card == _tip_card:
		return
	_tip_card = card
	_tip_wait = TIP_DELAY
	_tip.visible = false


func _show_tip() -> void:
	if not is_instance_valid(_tip_card) or not _tip_card.has_meta("card"):
		return
	var data: CardData = _tip_card.get_meta("card")
	var lines: Array = []
	for effect in data.effects:
		lines.append([effect.explain(), UiStyle.INK])
	if data.is_gap and not String(data.id).ends_with("_ouro"):
		lines.append(["Um buraco na memória. Não ataca: serve de escudo ou para arquivar e ganhar foco.", UiStyle.INK])
	if _tip_card.has_meta("front"):
		lines.append(["Virada: o rival não sabe o que é. As habilidades disparam quando ela virar.", UiStyle.INK])
	elif _tip_card.get_meta("defending", false):
		lines.append(["Em defesa: não revida, e o dano não passa para o monte.", UiStyle.INK])
	if lines.is_empty():
		return
	_tip.present(data.title, lines)
	if _tip_card.get_parent() == _hand:
		var middle := _tip_card.position.x + FACE_SIZE.x / 2
		_tip.position = Vector2(clampf(middle - _tip.size.x / 2, 10.0, 1270.0 - _tip.size.x), 482.0 - _tip.size.y)
	else:
		_tip.position = Vector2(1020, 428) # embaixo da carta ampliada


func _pick_hand_card(at: Vector2) -> CardSprite:
	# A carta levantada continua valendo, inclusive no vão que ela deixou embaixo.
	if _hovered and (_contains(_hovered, at) or _contains(_hovered, at - Vector2(0, HOVER_LIFT))):
		return _hovered
	var cards := _hand.get_children()
	for i in range(cards.size() - 1, -1, -1):
		if _contains(cards[i], at):
			return cards[i]
	return null


# Teste de clique que respeita o giro e a escala.
func _contains(node: Control, at: Vector2) -> bool:
	return Rect2(Vector2.ZERO, node.size).has_point(node.get_transform().affine_inverse() * at)


# A carta da mão tem alguma jogada possível agora: baixar numa gaveta, terreno, magia ou armadilha.
func _playable(card: CardSprite) -> bool:
	var index: int = card.get_meta("hand_index", -1)
	var player := BattleManager.PLAYER
	if index < 0 or battle.is_over() or _busy:
		return false
	if battle.can_play_terrain(player, index) or battle.can_cast(player, index) or battle.can_arm(player, index):
		return true
	for lane in Board.LANES:
		if battle.can_play(player, index, lane):
			return true
	return false


func _hover(card: CardSprite) -> void:
	if card == _hovered:
		return
	if _hovered:
		_hovered.position.y += HOVER_LIFT
		_hovered.rotation = _hovered.get_meta("turn")
		_hovered.scale = Vector2.ONE * HAND_SCALE
		_hovered.z_index = 0
		_hovered.lift = 0.0
		_hovered.look = Vector2.ZERO
	_hovered = card
	Pointer.glow = card != null and _playable(card)
	if card:
		card.position.y -= HOVER_LIFT
		card.rotation = 0.0
		card.scale = Vector2.ONE * HAND_SCALE * HOVER_SCALE
		card.z_index = 1 # acima das vizinhas, sem mudar a ordem na mão
		card.lift = 0.45
		_sfx.play(&"passar", 0.15)


# Gaveta do jogador (0 a 2), DISCARD_TARGET, TERRAIN_TARGET ou -1.
func _target_at(at: Vector2) -> int:
	var held: CardData = null
	if _dragged != null and _dragged.has_meta("hand_index"):
		held = battle.hands[BattleManager.PLAYER][_dragged.get_meta("hand_index")]
	for target in _slots.size():
		# A magia só tem a mesa por alvo; a armadilha, o espaço atrás do monte.
		if held != null and held.is_spell:
			if target != CAST_TARGET:
				continue
		elif target == CAST_TARGET or (target == ARM_TARGET and (held == null or not held.is_trap)):
			continue
		if _contains(_slots[target], at):
			return target
	return -1


func _drop(at: Vector2) -> void:
	var index: int = _dragged.get_meta("hand_index")
	var target := _target_at(at)
	_dragged = null
	_clear_forecast()
	_candles.preview_cost = -1
	if target == DISCARD_TARGET and _is_allowed(index, target) and battle.can_discard(BattleManager.PLAYER, index) \
			and battle.essence[BattleManager.PLAYER] >= BattleManager.MAX_ESSENCE:
		_confirm_discard(index, at)
		return
	if target >= 0 and target < Board.LANES and _is_allowed(index, target) \
			and battle.can_play(BattleManager.PLAYER, index, target):
		_ask_position(index, target)
		return
	var done := false
	var cast_spell: CardData = null
	var hand_before: int = battle.hands[BattleManager.PLAYER].size()
	if target == ARM_TARGET and _is_allowed(index, target):
		if battle.traps[BattleManager.PLAYER] != null:
			_float_text(at, "já há uma armadilha armada", UiStyle.CHALK)
		done = battle.arm(BattleManager.PLAYER, index)
	elif target == CAST_TARGET and _is_allowed(index, target):
		var spell: CardData = battle.hands[BattleManager.PLAYER][index]
		done = battle.cast(BattleManager.PLAYER, index)
		if done:
			cast_spell = spell
	elif target == DISCARD_TARGET and _is_allowed(index, target):
		var card: CardData = battle.hands[BattleManager.PLAYER][index]
		done = battle.discard(BattleManager.PLAYER, index)
		if done:
			_burn(card, at)
	elif target == TERRAIN_TARGET and battle.terrain_locked() and battle.hands[BattleManager.PLAYER][index].is_terrain:
		_refuse_terrain()
		target = -1 # a recusa tem o próprio som
	elif target == TERRAIN_TARGET and _is_allowed(index, target):
		done = battle.play_terrain(BattleManager.PLAYER, index)
	elif target >= 0 and target < Board.LANES and battle.is_locked(target):
		_reveal_rival() # tentar a gaveta trancada também entrega o segredo
	_highlight_targets(-1)
	_refresh()
	if done:
		_sfx.play(&"queimar" if target == DISCARD_TARGET else &"baixar")
		if cast_spell != null:
			_play_cast(cast_spell, at, hand_before)
		progressed.emit()
	elif target >= 0:
		if battle.phase == BattleManager.Phase.BATALHA:
			_float_text(at, "a batalha já começou", UiStyle.CHALK)
		_sfx.play(&"negado", 0.0)


# A carta fica sobre a gaveta enquanto se escolhe como ela entra.
func _ask_position(index: int, lane: int) -> void:
	var player := BattleManager.PLAYER
	var card: CardData = battle.hands[player][index]
	_highlight_targets(-1)
	_refresh()
	_hand.get_child(index).visible = false
	var center := _lane_center(player, lane)
	var ghost := _make_card(_table_cards, card, center)
	var options := [["ataque", "Em ataque"], ["virada", "Virada"]].filter(
			func(option: Array) -> bool: return _is_action_allowed(lane, option[0]))
	var action := await _ask_action(card.title, options, center - Vector2(0, CARD_SIZE.y / 2 + 8))
	ghost.queue_free()
	var done := action != "" and battle.play_card(player, index, lane, action == "virada")
	if done:
		_sfx.play(&"baixar")
	if not _effects.is_empty():
		# A carta aparece primeiro; só depois a habilidade dela age.
		_busy = true
		_end_button.disabled = true
		_refresh_hand()
		_redraw_card(player, lane)
		await get_tree().create_timer(0.3, false).timeout
		await _play_effects()
		_busy = false
	_refresh()
	if done:
		progressed.emit()


# Com o foco cheio, arquivar só destrói a carta: confirma antes.
func _confirm_discard(index: int, at: Vector2) -> void:
	_highlight_targets(-1)
	_busy = true
	_refresh()
	var card: CardData = battle.hands[BattleManager.PLAYER][index]
	var ask := ConfirmNote.new("Foco no máximo", Idioma.t("Arquivar %s mesmo assim? A carta se perde e você não ganha foco.") % Idioma.t(card.title), "Arquivar")
	add_child(ask)
	var yes: bool = await ask.answered
	ask.queue_free()
	_busy = false
	var done := yes and battle.discard(BattleManager.PLAYER, index)
	if done:
		_burn(card, at)
		_sfx.play(&"queimar")
	_refresh()
	if done:
		progressed.emit()


# Compra manual: a carta sai do monte e vai para a mão.
func _click_pile() -> void:
	var player := BattleManager.PLAYER
	var pile: DeckPile = _pile_counts[player]
	if not _can_click_pile() or not battle.draw_pending(player):
		pile.refuse()
		_sfx.play(&"negado", 0.0)
		return
	_hover(null)
	_busy = true
	_sfx.play(&"comprar")
	_refresh()
	if _hand.get_child_count() > 0:
		var card: CardSprite = _hand.get_child(_hand.get_child_count() - 1)
		var home := card.position
		var turn := card.rotation
		card.position = Vector2(PILE_X, PILE_Y[player]) - FACE_SIZE / 2
		card.scale = Vector2.ONE * CARD_SCALE
		card.rotation = PILE_TILT[player]
		card.lift = 1.0
		var flight := card.create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
		flight.tween_property(card, "position", home, 0.32)
		flight.tween_property(card, "scale", Vector2.ONE * HAND_SCALE, 0.32)
		flight.tween_property(card, "rotation", turn, 0.32)
		await get_tree().create_timer(0.34, false).timeout
	_busy = false
	_refresh()
	progressed.emit()


func _highlight_targets(hand_index: int) -> void:
	for target in _slots.size():
		var valid := false
		if hand_index >= 0 and _is_allowed(hand_index, target):
			if target == DISCARD_TARGET:
				valid = battle.can_discard(BattleManager.PLAYER, hand_index)
			elif target == TERRAIN_TARGET:
				valid = battle.can_play_terrain(BattleManager.PLAYER, hand_index)
			elif target == ARM_TARGET:
				valid = battle.can_arm(BattleManager.PLAYER, hand_index)
			elif target == CAST_TARGET:
				valid = battle.can_cast(BattleManager.PLAYER, hand_index)
			else:
				valid = battle.can_play(BattleManager.PLAYER, hand_index, target)
		_slots[target].highlighted = valid
		if target == ARM_TARGET or target == CAST_TARGET:
			_slots[target].visible = valid


func _on_end_turn() -> void:
	if _dragged or _busy or not _can_end_turn() or battle.can_draw(BattleManager.PLAYER):
		return
	_stop_aim()
	_busy = true
	_sfx.play(&"carimbo")
	battle.end_turn()
	_refresh()
	await _play_effects()
	if not battle.is_over():
		await _show_lock()
		await _enemy_draw()
		await get_tree().create_timer(ENEMY_DELAY, false).timeout
		await _try_theft()
		await _play_enemy_turn()
		_refresh()
		await get_tree().create_timer(ENEMY_DELAY, false).timeout
		_enemy_target = ENEMY_REST
		await _enemy_attacks()
		battle.end_turn()
		_refresh()
		await _play_effects()
		if not battle.is_over():
			_candles.new_turn(battle.essence[BattleManager.PLAYER])
	_busy = false
	_refresh()
	progressed.emit()


# Um ataque por vez, até o rival não querer mais.
func _enemy_attacks() -> void:
	while not battle.is_over():
		var move := _next_enemy_attack()
		if move.is_empty() or not battle.can_attack_target(BattleManager.ENEMY, move[0], move[1]):
			return
		await _animate_attack(move[0], move[1])


# Como está cada gaveta do rival: [criatura, virada, posição] ou null.
func _enemy_lanes() -> Array:
	var used: Array = []
	for lane in Board.LANES:
		var creature := battle.board.get_creature(BattleManager.ENEMY, lane)
		used.append(null if creature == null else [creature, creature.face_down, creature.position])
	return used


# Pausa no ritmo de quem está jogando.
func _hand_pause(seconds: float) -> Signal:
	return get_tree().create_timer(seconds * _enemy_hand.profile.tempo, false).timeout


# A mão tira do monte cada carta comprada e leva para o topo da tela.
# O número do monte só cai quando ela agarra.
func _enemy_draw() -> void:
	var side := BattleManager.ENEMY
	var pile := Vector2(PILE_X, PILE_Y[side])
	while _held_draws > 0:
		_enemy_target = _reach_for(pile)
		await _hand_pause(0.45)
		_enemy_hand.gripping = true
		_sfx.play(&"comprar")
		await _hand_pause(0.15)
		_held_draws -= 1
		_pile_counts[side].count = battle.decks[side].size() + _held_draws
		_carry_card()
		_enemy_target = HAND_TOP
		await _hand_pause(0.6)
		_enemy_hand.gripping = false
		_carried.queue_free()
		_carried = null
		_rival_hand += 1 # a carta chegou à mão
	_enemy_target = ENEMY_REST


# Para cada carta jogada: a mão busca no topo da tela, traz à mostra e baixa.
func _enemy_reach(before: Array) -> void:
	var after := _enemy_lanes()
	var side := BattleManager.ENEMY
	# Primeiro o que ele mexeu no que já estava na mesa.
	for lane in Board.LANES:
		if after[lane] == null or before[lane] == null or after[lane][0] != before[lane][0] or after[lane] == before[lane]:
			continue
		_enemy_target = _reach_for(_lane_center(side, lane))
		await _hand_pause(0.45)
		var old := _look(_table_nodes[Vector2i(side, lane)])
		_animate_turn(_redraw_card(side, lane), old)
		_sfx.play(&"baixar" if before[lane][1] and not after[lane][1] else &"passar", 0.0)
		await get_tree().create_timer(CardSprite.TURN_TIME, false).timeout
		await _play_effects([], Vector2i(side, lane))
		await _hand_pause(0.2)
	for lane in Board.LANES:
		if after[lane] == null or (before[lane] != null and after[lane][0] == before[lane][0]):
			continue
		await _hand_places(_lane_center(side, lane))
		var placed := _redraw_card(side, lane)
		placed.flip_in()
		_settle_card(placed)
		if not _effects.is_empty():
			await get_tree().create_timer(0.35, false).timeout
			await _play_effects([], Vector2i(side, lane))
		await _hand_pause(0.3 + _enemy_hand.profile.linger)
	if battle.terrain != null and battle.terrain != _shown_terrain:
		await _hand_places(TERRAIN_POS)
		_shown_terrain = battle.terrain
		_make_card(_table_cards, battle.terrain, TERRAIN_POS, -1, TERRAIN_TILT).flip_in()
		_show_terrain_mood()
		# As cartas que já estavam na mesa passam a mostrar o ataque com o terreno novo.
		for spot: Vector2i in _table_nodes.keys():
			if battle.board.get_creature(spot.x, spot.y) != null:
				_redraw_card(spot.x, spot.y)
		await _hand_pause(0.3 + _enemy_hand.profile.linger)
	await _play_effects()
	_enemy_target = ENEMY_REST
	await _enemy_draw() # habilidades que compram cartas


# A mão busca uma carta no topo da tela e baixa em `center`, cada rival do seu jeito.
func _hand_places(center: Vector2) -> void:
	var manner: StringName = _enemy_hand.profile.style
	_enemy_target = HAND_TOP
	await _hand_pause(0.3 if manner == &"mercenaria" else 0.55)
	_enemy_hand.gripping = true
	_sfx.play(&"pegar")
	_carry_card()
	match manner:
		&"menino": # finge duas vezes que vai baixar, volta atrás, e só então baixa
			for i in 2:
				_enemy_target = _reach_for(center) + Vector2(randf_range(-40.0, 40.0), -70.0)
				await _hand_pause(0.3)
				_enemy_target = _reach_for(center) + Vector2(0.0, -25.0)
				await _hand_pause(0.15)
		&"gatuno": # rente à mesa, sem parar: nem dá para ver
			_enemy_target = _reach_for(center) + Vector2(-4, -18)
			await _hand_pause(0.3)
		&"mercenaria": # linha reta e seca
			_enemy_target = _reach_for(center) + Vector2(0, -12)
			await _hand_pause(0.18)
		&"nobre": # ergue a carta, mostra, e só então a deixa pousar
			_enemy_target = _reach_for(center) + Vector2(-10, -95)
			await _hand_pause(0.7)
			_carried.create_tween().tween_property(_carried, "scale", Vector2.ONE * CARD_SCALE * 1.18, 0.4)
			await _hand_pause(0.45)
			_carried.create_tween().tween_property(_carried, "scale", Vector2.ONE * CARD_SCALE, 0.25)
		&"desenterrado": # desce em dois trancos
			_enemy_target = _reach_for(center) + Vector2(-18, -70)
			await _hand_pause(0.5)
			_enemy_target = _reach_for(center) + Vector2(-6, -28)
			await _hand_pause(0.5)
		&"faminto": # arranca para o alto, ávido, e cai com tudo
			_enemy_target = _reach_for(center) + Vector2(-10, -105)
			await _hand_pause(0.25)
		_:
			# Para um instante acima do lugar e desce de uma vez.
			_enemy_target = _reach_for(center) + Vector2(-10, -55)
			await _hand_pause(0.5)
	_enemy_target = _reach_for(center)
	await _hand_pause(0.1 if manner == &"mercenaria" else 0.2)
	_enemy_hand.slap()
	_shake(3.0 * _enemy_hand.profile.slap_force * (2.2 if manner == &"faminto" else 1.0))
	_enemy_hand.gripping = false
	_carried.queue_free()
	_carried = null
	_rival_hand = maxi(_rival_hand - 1, 0) # só cai quando a carta bate na mesa
	match manner:
		&"mercenaria":
			_sfx.play(&"mesa", 0.04)
		&"desenterrado":
			_sfx.play(&"baixar")
			_sfx.play(&"caco", 0.2)
		&"faminto":
			_sfx.play(&"baixar")
			_sfx.play(&"golpe", 0.15)
		_:
			_sfx.play(&"baixar")


# A carta recém-baixada se ajeita conforme a mão que a largou: quica, desliza, fica torta ou assenta quieta.
func _settle_card(card: CardSprite) -> void:
	var manner: StringName = _enemy_hand.profile.style
	var kick := Vector2.ZERO
	match manner:
		&"menino": # cai de mau jeito e quica
			kick = Vector2(randf_range(-0.55, 0.55), randf_range(-0.55, 0.55))
		&"faminto": # arrasta para si e balança
			kick = Vector2(0.35, randf_range(-0.3, 0.3))
			var home := card.position
			card.position = home + Vector2(0.0, -14.0)
			create_tween().tween_property(card, "position", home, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		&"desenterrado": # raspa na mesa e assenta torta
			kick = Vector2(0.0, 0.25)
			var home := card.position
			var turn := card.rotation
			card.position = home + Vector2(randf_range(-22.0, 22.0), 0.0)
			card.rotation = turn + randf_range(-0.12, 0.12)
			var scrape := create_tween().set_parallel()
			scrape.tween_property(card, "position", home, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			scrape.tween_property(card, "rotation", turn + randf_range(-0.05, 0.05), 0.5)
		&"gatuno":
			kick = Vector2(0.08, 0.0)
		_: # Nobre e Mercenária: a carta assenta sem balançar
			return
	card.look = kick
	create_tween().tween_property(card, "look", Vector2.ZERO, 0.55).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


# A Nobre traz a Sala do Tesouro à mostra, ergue sobre o lugar e bate na mesa.
func _place_vault() -> void:
	_enemy_target = HAND_TOP
	await _hand_pause(0.7)
	_enemy_hand.gripping = true
	_sfx.play(&"pegar")
	_carried = _make_card(_table_cards, battle.vault, _held_point(), -1, _enemy_hand.rotation)
	_carried.z_index = 1
	_carried.lift = 1.0
	_enemy_target = _reach_for(TERRAIN_POS) + Vector2(-30, -90)
	await _hand_pause(0.8)
	# Cresce um instante, no alto, antes de descer de uma vez.
	_carried.create_tween().tween_property(_carried, "scale", Vector2.ONE * CARD_SCALE * 1.35, 0.35)
	_sfx.play(&"nitida", 0.0)
	await _hand_pause(0.6)
	_carried.create_tween().tween_property(_carried, "scale", Vector2.ONE * CARD_SCALE, 0.15)
	_enemy_target = _reach_for(TERRAIN_POS)
	await _hand_pause(0.22)
	_enemy_hand.slap()
	_enemy_hand.gripping = false
	_carried.queue_free()
	_carried = null
	_vault_pending = false
	_sfx.play(&"tapa")
	_shake(12.0)
	_refresh_table()
	await get_tree().create_timer(1.2, false).timeout
	_enemy_target = ENEMY_REST


# Um terreno seu chegando perto da sala dela.
func _near_vault(at: Vector2) -> bool:
	return battle.terrain_locked() and not _vault_pending and at.distance_to(TERRAIN_POS) < GUARD_RADIUS \
			and battle.hands[BattleManager.PLAYER][_dragged.get_meta("hand_index")].is_terrain


# Ela não espera você soltar: dá um tapa na carta, que volta para a sua mão.
func _guard_vault(at: Vector2) -> void:
	var card := _dragged
	_dragged = null
	_busy = true
	_clear_forecast()
	_candles.preview_cost = -1
	_highlight_targets(-1)
	_voice.hush()
	_react(&"recusa")
	var depth := _enemy_hand.z_index
	_enemy_hand.z_index = 6 # por cima da carta na sua mão
	_enemy_target = _reach_for(at)
	await get_tree().create_timer(0.48, false).timeout
	_enemy_hand.slap()
	_sfx.play(&"tapa")
	_shake(11.0)
	_float_text(at - Vector2(0, 80), "a Nobre não deixa", Color("ffd35a"))
	card.lift = 0.0
	var back := card.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	back.tween_property(card, "position", Vector2(640, HAND_Y) - FACE_SIZE / 2, 0.45)
	back.tween_property(card, "rotation", TAU, 0.45)
	await get_tree().create_timer(0.6, false).timeout
	_enemy_target = ENEMY_REST
	_enemy_hand.z_index = depth
	_busy = false
	_refresh()


# ---- a mão que furta ----


# De tempos em tempos, o rival que tem esse costume tenta levar uma carta sua da mesa.
func _try_theft() -> void:
	if not enemy.steals or battle.is_over():
		return
	_theft_wait -= 1
	if _theft_wait > 0:
		return
	var lanes: Array = []
	for lane in Board.LANES:
		var creature := battle.board.get_creature(BattleManager.PLAYER, lane)
		if creature != null and not creature.data.is_gap:
			lanes.append(lane)
	if lanes.is_empty():
		return # nada que valha o risco: tenta no próximo turno
	_theft_wait = randi_range(2, 3)
	await _steal_from(lanes.pick_random())


func _steal_from(lane: int) -> void:
	var spot := Vector2i(BattleManager.PLAYER, lane)
	var card: CardSprite = _table_nodes[spot]
	var center := _lane_center(BattleManager.PLAYER, lane)
	_slapped = false
	_stealing = true
	_react(&"furto")
	var hint := _add_label(self, center + Vector2(-140, CARD_SIZE.y / 2 + 8), 280)
	hint.text = "clique na mão para dar um tapa!"
	hint.add_theme_color_override("font_color", Color("ffd35a"))
	hint.add_theme_color_override("font_outline_color", Color.BLACK)
	hint.add_theme_constant_override("outline_size", 7)
	hint.z_index = 3
	# Vai se arrastando, sem pressa, para não chamar atenção.
	await _hand_travel(_reach_for(center), THEFT_CREEP)
	if not _slapped:
		_enemy_hand.gripping = true
		_sfx.play(&"pegar")
		card.reparent(_table_cards)
		card.lift = 1.0
		_carried = card
		await _hand_travel(THEFT_EXIT, THEFT_ESCAPE)
	hint.queue_free()
	_stealing = false
	_enemy_hand.gripping = false
	var took := _carried != null
	_carried = null
	_enemy_target = ENEMY_REST
	if _slapped:
		_enemy_hand.slap()
		_sfx.play(&"tapa")
		_shake(11.0)
		_voice.hush()
		_react(&"pego")
		if took: # a carta cai de volta no lugar
			var back := card.create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			back.tween_property(card, "position", center - FACE_SIZE / 2, 0.35)
			back.tween_property(card, "rotation", SCATTER[BattleManager.PLAYER][lane][1] * 1.2, 0.35)
			card.lift = 0.0
	else:
		var stolen := battle.steal(lane)
		_table_nodes.erase(spot)
		card.queue_free()
		_voice.hush()
		_react(&"levou")
		_float_text(center, Idioma.t("%s foi furtado") % Idioma.t(stolen.title), Color("ff6b5a"))
		_sfx.play(&"apagar")
	await get_tree().create_timer(0.8, false).timeout
	_refresh()


# Leva a mão até `goal` em `seconds`; para no instante em que ela apanha.
func _hand_travel(goal: Vector2, seconds: float) -> void:
	var start := _enemy_target
	var done := 0.0
	while done < 1.0 and not _slapped:
		await get_tree().process_frame
		if not get_tree().paused:
			done = minf(done + get_process_delta_time() / seconds, 1.0)
			_enemy_target = start.lerp(goal, smoothstep(0.0, 1.0, done))


# ---- as gemas ----


func _shelve_gem(kind: StringName, index: int) -> void:
	if not Gem.KINDS.has(kind):
		return
	var gem := Gem.new(kind, GEM_SHELF_SIZE)
	gem.place(RunState.gem_spots.get(index, GEM_SHELF + Vector2(index % 6 * GEM_SHELF_STEP, index / 6 * GEM_SHELF_STEP)))
	gem.make_movable()
	gem.dragged.connect(_separate_gems.bind(gem))
	gem.moved.connect(_save_gem_spots)
	add_child(gem)
	_shelved.append(gem)


# Como as velas: a pedra levada empurra as outras; se uma já encostou na borda, a levada para.
func _separate_gems(held: Gem = null) -> void:
	for step in 6: # uma empurrada pode encostar em outra: repassa até assentar
		for i in _shelved.size():
			for j in range(i + 1, _shelved.size()):
				var a: Gem = _shelved[i]
				var b: Gem = _shelved[j]
				if b == held: # a que está na mão manda
					b = a
					a = held
				var gap := b.center() - a.center()
				if gap.length() >= GEM_GAP - 0.1:
					continue
				var direction := gap.normalized() if gap.length() > 0.01 else Vector2.RIGHT
				var overlap := GEM_GAP - gap.length()
				if a != held:
					overlap /= 2.0
					a.place((a.center() - direction * overlap).clamp(Gem.BOUNDS.position, Gem.BOUNDS.end))
				b.place((b.center() + direction * overlap).clamp(Gem.BOUNDS.position, Gem.BOUNDS.end))
				if b.center().distance_to(a.center()) < GEM_GAP - 0.1:
					a.place((b.center() - direction * GEM_GAP).clamp(Gem.BOUNDS.position, Gem.BOUNDS.end))


func _save_gem_spots() -> void:
	for i in _shelved.size():
		RunState.gem_spots[i] = _shelved[i].center()
	RunState.autosave()


# Vencida, a Nobre põe as duas mãos na mesa e deixa o jogador ficar com uma pedra.
func _offer_gems() -> void:
	_busy = true
	_end_button.disabled = true
	_aim_tip(Vector2.INF)
	_preview.visible = false
	_hand_scripted = true # as mãos agora seguem a cena, não o jogo
	_carried = null
	_enemy_hand.pointing = false
	_enemy_hand.z_index = 1
	_enemy_hand.height = 1.0
	# A mesa se esvazia para sobrar espaço.
	var clear := create_tween().set_parallel()
	for thing: CanvasItem in [_table_cards, _hand, _end_button] + _lane_slots + _slots:
		clear.tween_property(thing, "modulate:a", 0.0, 0.6)
	_other_hand = HandRig3D.new() if enemy.other_hand.model != null else HandRig.new()
	_other_hand.profile = enemy.other_hand
	_other_hand.scale = Vector2(-HAND_ART_SCALE, HAND_ART_SCALE) # espelhada: é a mão esquerda
	_other_hand.rotation = -HAND_ANGLE
	_other_hand.position = Vector2(1280 - ENEMY_REST.x, GemGift.AWAY.y + 300)
	_other_hand.z_index = 1
	add_child(_other_hand)
	_voice.hush()
	_react(&"gemas")
	var gift := GemGift.new(_enemy_hand, _other_hand, _sfx, Gem.offer(RunState.gems))
	add_child(gift)
	var kind: StringName = await gift.finished
	_voice.hush()
	_react(&"escolheu")
	# A escolhida desliza até o canto onde vai ficar.
	var gem := gift.chosen_gem()
	var spot := GEM_SHELF + Vector2(RunState.gems.size() % 6 * GEM_SHELF_STEP, RunState.gems.size() / 6 * GEM_SHELF_STEP)
	RunState.gems.append(String(kind))
	RunState.autosave()
	var slide := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	slide.tween_property(gem, "position", spot - gem.size / 2, 0.9)
	slide.tween_property(gem, "scale", Vector2.ONE * (GEM_SHELF_SIZE / GemGift.SIZE), 0.9)
	gem.set_glow(0.0)
	await slide.finished
	await get_tree().create_timer(1.6, false).timeout


# ---- a sala da Nobre ----


# Tudo o que empurra as moedas: velas, montes, cartas e a mão dela. [centro, meia medida, é redondo]
func _things_on_table() -> Array:
	var things: Array = []
	for gem: Gem in _shelved:
		things.append([gem.center(), Vector2.ONE * GEM_SHELF_SIZE * 0.55, true])
	for center: Vector2 in _candles.centers():
		things.append([center, Vector2.ONE * (FocusCandles.DIAMETER * 0.55), true])
	for side in 2:
		things.append([Vector2(PILE_X, PILE_Y[side]), CARD_SIZE / 2 + Vector2(6, 6), false])
	var cards: Array = _table_cards.get_children()
	if is_instance_valid(_dragged):
		cards.append(_dragged)
	for card in cards:
		if card is CardSprite:
			var half: Vector2 = card.size * card.scale.abs() / 2
			if absf(sin(card.rotation)) > 0.7: # deitada
				half = Vector2(half.y, half.x)
			things.append([card.position + card.size / 2, half, false])
	var up := Vector2(0, -1).rotated(_enemy_hand.rotation)
	things.append([_enemy_hand.position + up * 40.0, Vector2.ONE * 52.0, true])
	things.append([_enemy_hand.position + up * 125.0, Vector2.ONE * 58.0, true])
	if _other_hand != null:
		var other_up := Vector2(0, -1).rotated(_other_hand.rotation)
		things.append([_other_hand.position + other_up * 40.0, Vector2.ONE * 52.0, true])
		things.append([_other_hand.position + other_up * 125.0, Vector2.ONE * 58.0, true])
	return things


# O jogador tentou trocar o terreno: a mão da Nobre corre até lá e dá um tapa.
func _refuse_terrain() -> void:
	_voice.hush()
	_react(&"recusa")
	_sfx.play(&"negado", 0.0)
	_enemy_target = _reach_for(TERRAIN_POS)
	await get_tree().create_timer(0.5, false).timeout
	_enemy_hand.slap()
	_sfx.play(&"tapa")
	_shake(10.0)
	_float_text(TERRAIN_POS - Vector2(0, 60), "a Nobre não deixa", Color("ffd35a"))
	await get_tree().create_timer(0.55, false).timeout
	if _enemy_target != ENEMY_REST and not _busy:
		_enemy_target = ENEMY_REST


# ---- habilidades agindo ----


# Anima, uma de cada vez, o que as habilidades fizeram. Chamado antes de redesenhar a mesa,
# para a carta atingida ainda estar lá. `handled`: cartas cuja queda quem chamou anima.
# `only`: anima só as que saíram desta carta.
func _play_effects(handled: Array = [], only := Vector2i(-1, -1)) -> void:
	var i := 0
	while i < _effects.size():
		if only.x >= 0 and _effects[i]["from"] != only:
			i += 1
			continue
		await _play_effect(_effects.pop_at(i), handled)


func _play_effect(event: Dictionary, handled: Array) -> void:
	var from: Vector2i = event["from"]
	var to: Vector2i = event["to"]
	var amount: int = event["amount"]
	var start := _lane_center(from.x, from.y)
	var goal := Vector2(PILE_X, PILE_Y[to.x]) if to.y < 0 else _lane_center(to.x, to.y)
	var source: CardSprite = _table_nodes.get(from)
	if is_instance_valid(source):
		_pulse(source)
	match event["kind"]:
		&"elo":
			await _break_bond(from, to)
		&"cofre":
			_voice.hush()
			_react(&"cofre")
			await _place_vault()
		&"ouro":
			var statue: CardSprite = _table_nodes.get(to)
			if is_instance_valid(statue):
				statue.set_gold(0.0)
			_voice.hush()
			_react(&"ouro")
			await _send(TERRAIN_POS, goal, event["kind"])
			_sfx.play(&"nitida", 0.0)
			_float_text(goal, "virou ouro!", Color("ffd35a"))
			if is_instance_valid(statue):
				statue.turn_to_gold(1.1)
			await get_tree().create_timer(1.3, false).timeout
		&"estrondo", &"emboscada", &"tiro", &"armadilha":
			if event["kind"] == &"tiro":
				_react(&"tiro")
				start = await _draw_gun(goal)
			elif event["kind"] == &"armadilha":
				start = await _spring_trap(from.x)
			else:
				_float_text(start, Idioma.t("%s!" % event["kind"]), Color("ffd35a"))
				_sfx.play(&"ataque", 0.1)
			await _send(start, goal, event["kind"])
			_float_text(goal, "-%d" % amount, Color("ff6b5a"))
			_sfx.play(&"derrubar" if event["killed"] else &"golpe")
			_shake(8.0 if event["killed"] else 4.0)
			var victim: CardSprite = _table_nodes.get(to)
			if is_instance_valid(victim):
				_paper_scraps(goal)
				if not handled.has(to):
					if event["killed"]:
						_table_nodes.erase(to)
						_crumble(victim, goal)
						victim.tear_open(false)
					else:
						victim.tear_open(true)
						_knock_back(victim, (goal - start).normalized(), false)
			await get_tree().create_timer(0.7 if event["killed"] else 0.45, false).timeout
			if event["kind"] == &"tiro":
				await _holster_gun()
		&"susto", &"garoa":
			_float_text(start, Idioma.t("%s!" % event["kind"]), Color("9fd0f0"))
			_sfx.play(&"ataque", 0.1)
			await _send(start, goal, event["kind"])
			_float_text(goal, Idioma.t("-%d memória(s)") % amount, Color("9fd0f0"))
			_sfx.play(&"apagar")
			# A lembrança sai do monte e queima no ar.
			var lost := _make_card(self, null, goal)
			lost.z_index = 2
			lost.create_tween().tween_property(lost, "position", lost.position + Vector2(-46, -34), 0.35)
			lost.burn_away(0.8)
			await get_tree().create_timer(0.45, false).timeout
		&"cura":
			await _send(start, goal, event["kind"])
			_float_text(goal, "+%d" % amount, Color("a8d671"))
			_sfx.play(&"florescer")
			await get_tree().create_timer(0.3, false).timeout
		&"compra":
			_float_text(start, Idioma.t("+%d carta") % amount, Color("f3e3bd"))
			_sfx.play(&"comprar")
			await get_tree().create_timer(0.45, false).timeout


# A magia sobe até o meio da mesa, age e queima; as cartas compradas saem do monte para a mão.
func _play_cast(spell: CardData, at: Vector2, hand_before: int) -> void:
	var player := BattleManager.PLAYER
	_busy = true
	_end_button.disabled = true
	var drawn: int = battle.hands[player].size() - (hand_before - 1)
	var coming: Array = []
	for i in maxi(drawn, 0):
		var fresh: CardSprite = _hand.get_child(_hand.get_child_count() - 1 - i)
		fresh.visible = false
		coming.append(fresh)
	var pile := Vector2(PILE_X, PILE_Y[player])
	var middle := Vector2(640, 300)
	var shown := _make_card(self, spell, at, -1, 0.0, HAND_SCALE)
	shown.z_index = 3
	shown.lift = 0.6
	_sfx.play(&"baixar")
	var rise := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	rise.tween_property(shown, "position", middle - FACE_SIZE / 2, 0.35)
	rise.tween_property(shown, "scale", Vector2.ONE * CARD_SCALE * 1.5, 0.35)
	await rise.finished
	_float_text(middle + Vector2(0, -110), Idioma.t(spell.title) + "!", Color("ffd35a"))
	if not coming.is_empty():
		# Um fio de luz da carta até o monte, e a carta se desfaz.
		await _send(middle, pile, &"cura")
		_float_text(pile + Vector2(0, -60), Idioma.t("+%d carta") % coming.size(), Color("f3e3bd"))
	_sfx.play(&"queimar")
	shown.burn_away(0.9)
	Embers.burst(self, middle, FACE_SIZE * CARD_SCALE * 1.5, 0.0)
	await get_tree().create_timer(0.35, false).timeout
	for card: CardSprite in coming:
		if not is_instance_valid(card):
			continue
		var home := card.position
		var turn := card.rotation
		var size_home := card.scale
		card.visible = true
		card.position = pile - FACE_SIZE / 2
		card.scale = Vector2.ONE * CARD_SCALE
		card.rotation = PILE_TILT[player]
		card.lift = 1.0
		_sfx.play(&"comprar")
		var flight := card.create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
		flight.tween_property(card, "position", home, 0.32)
		flight.tween_property(card, "scale", size_home, 0.32)
		flight.tween_property(card, "rotation", turn, 0.32)
		await get_tree().create_timer(0.22, false).timeout
	await get_tree().create_timer(0.3, false).timeout
	_busy = false
	_refresh()


# A armadilha vira, aparece sobre a mesa e dispara. Devolve de onde o golpe parte.
func _spring_trap(side: int) -> Vector2:
	var home := Vector2(PILE_X, PILE_Y[side]) + ARM_AT
	var hidden: CardSprite = _armed_cards[side]
	if is_instance_valid(hidden):
		hidden.visible = false
	var shown := _make_card(self, battle.sprung, home, -1, ARM_TILT[side], CARD_SCALE * 0.9)
	shown.z_index = 3
	shown.lift = 0.6
	_sfx.play(&"baixar")
	var rise := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var middle := Vector2(520, 300)
	rise.tween_property(shown, "position", middle - FACE_SIZE / 2, 0.35)
	rise.tween_property(shown, "scale", Vector2.ONE * CARD_SCALE * 1.5, 0.35)
	rise.tween_property(shown, "rotation", 0.0, 0.35)
	await rise.finished
	_float_text(middle + Vector2(0, -110), Idioma.t(battle.sprung.title) + "!", Color("ffd35a"))
	await get_tree().create_timer(0.35, false).timeout
	shown.burn_away(0.9)
	Embers.burst(self, middle, FACE_SIZE * CARD_SCALE * 1.5, 0.0)
	return middle


# A mão sai da tela, volta com a arma (a troca de imagem acontece fora da vista) e atira.
# Devolve a boca do cano, de onde o tiro parte.
func _draw_gun(goal: Vector2) -> Vector2:
	_enemy_target = HAND_TOP
	await get_tree().create_timer(0.7, false).timeout
	_enemy_hand.z_index = 7 # por cima do balão de fala
	_point_target = goal
	await get_tree().create_timer(0.8, false).timeout
	var profile := _enemy_hand.profile
	var muzzle := _enemy_hand.to_global(profile.point_tip - profile.tip)
	var aim := Vector2.DOWN.rotated(_enemy_hand.rotation)
	_sfx.play(&"tiro", 0.04)
	_shake(9.0)
	_muzzle_flash(muzzle, aim)
	_hand_velocity -= aim * 520.0 # o coice
	return muzzle


# Guarda a arma: a mão sai com ela e só volta ao lugar depois de trocada, fora da tela.
func _holster_gun() -> void:
	await get_tree().create_timer(0.35, false).timeout
	_point_target = Vector2.INF
	_gun_leaving = true
	_enemy_target = HAND_TOP
	await get_tree().create_timer(0.8, false).timeout
	_gun_leaving = false
	_enemy_hand.z_index = 1
	_enemy_target = ENEMY_REST


# Clarão, faíscas, fumaça e a cápsula vazia que cai na mesa.
func _muzzle_flash(at: Vector2, aim: Vector2) -> void:
	var glow := Polygon2D.new()
	var star := PackedVector2Array()
	for i in 16:
		star.append(Vector2(0, 1).rotated(TAU * i / 16.0) * (34.0 if i % 2 == 0 else 11.0))
	glow.polygon = star
	glow.position = at + aim * 8.0
	glow.rotation = aim.angle() - PI / 2.0
	glow.scale = Vector2(0.7, 1.5)
	glow.color = Color(1.0, 0.86, 0.5)
	glow.z_index = 4
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = add
	var core := Polygon2D.new()
	core.polygon = star
	core.scale = Vector2.ONE * 0.5
	core.color = Color(1.0, 1.0, 0.92)
	glow.add_child(core)
	add_child(glow)
	var flare := create_tween().set_parallel()
	flare.tween_property(glow, "scale", Vector2(1.5, 3.2), 0.09).set_ease(Tween.EASE_OUT)
	flare.tween_property(glow, "modulate:a", 0.0, 0.13)
	flare.chain().tween_callback(glow.queue_free)
	var flash := ColorRect.new()
	flash.size = Vector2(1280, 720)
	flash.color = Color(1.0, 0.7, 0.35, 0.16)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.material = add
	flash.z_index = 4
	add_child(flash)
	create_tween().tween_property(flash, "color:a", 0.0, 0.14).finished.connect(flash.queue_free)
	var sparks := CPUParticles2D.new()
	sparks.position = at
	sparks.z_index = 4
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.amount = 14
	sparks.lifetime = 0.35
	sparks.direction = aim
	sparks.spread = 28.0
	sparks.initial_velocity_min = 260.0
	sparks.initial_velocity_max = 620.0
	sparks.damping_min = 300.0
	sparks.damping_max = 500.0
	sparks.scale_amount_min = 1.5
	sparks.scale_amount_max = 3.0
	sparks.color = Color(1.0, 0.8, 0.4)
	sparks.material = add
	add_child(sparks)
	sparks.emitting = true
	var smoke := CPUParticles2D.new()
	smoke.position = at
	smoke.z_index = 3
	smoke.one_shot = true
	smoke.explosiveness = 0.7
	smoke.amount = 9
	smoke.lifetime = 1.6
	smoke.direction = aim
	smoke.spread = 40.0
	smoke.gravity = Vector2(0, -14)
	smoke.initial_velocity_min = 20.0
	smoke.initial_velocity_max = 70.0
	smoke.damping_min = 30.0
	smoke.damping_max = 50.0
	smoke.scale_amount_min = 9.0
	smoke.scale_amount_max = 17.0
	smoke.color = Color(0.7, 0.68, 0.64, 0.3)
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.9))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	smoke.color_ramp = fade
	add_child(smoke)
	smoke.emitting = true
	for dust in [sparks, smoke]:
		get_tree().create_timer(2.2, false).timeout.connect(dust.queue_free)
	# A cápsula vazia pula para o lado e rola na mesa.
	var casing := Polygon2D.new()
	casing.polygon = PackedVector2Array([Vector2(-1.5, -4.5), Vector2(1.5, -4.5), Vector2(1.5, 4.5), Vector2(-1.5, 4.5)])
	casing.color = Color("b8903f")
	casing.position = at - aim * 90.0
	casing.z_index = 2
	add_child(casing)
	var fall := create_tween().set_parallel()
	var side := Vector2(aim.y, -aim.x) * 1.0
	fall.tween_property(casing, "position", casing.position + side * 70.0 + Vector2(0, 40), 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fall.tween_property(casing, "rotation", 7.0, 0.5)
	fall.chain().tween_property(casing, "modulate:a", 0.0, 1.2).set_delay(1.0)
	fall.chain().tween_callback(casing.queue_free)


# A carta que está usando a habilidade incha por um instante.
func _pulse(card: CardSprite) -> void:
	var size_now := card.scale
	var beat := card.create_tween()
	beat.tween_property(card, "scale", size_now * 1.18, 0.12).set_ease(Tween.EASE_OUT)
	beat.tween_property(card, "scale", size_now, 0.18)


func _send(from: Vector2, to: Vector2, kind: StringName) -> void:
	var wave := Shockwave.new(from, to, kind)
	add_child(wave)
	await wave.arrived


# A carta arquivada pega fogo onde foi solta.
func _burn(card: CardData, at: Vector2, to := DISCARD_POS, tilt := DISCARD_TILT, card_scale := HAND_SCALE) -> CardSprite:
	var ghost := _make_card(self, card, at, -1, tilt, card_scale)
	ghost.z_index = 2
	ghost.lift = 0.4
	create_tween().tween_property(ghost, "position", to - FACE_SIZE / 2, 0.2)
	ghost.burn_away(1.1)

	Embers.burst(self, to, FACE_SIZE * card_scale, tilt)
	return ghost


# Um fio vermelho, um pouco frouxo, entre cada carta com Elo e a que ela protege.
func _draw_threads() -> void:
	for thread: Line2D in _threads:
		thread.queue_free()
	_threads.clear()
	for side in 2:
		for lane in Board.LANES:
			var keeper := battle.board.get_creature(side, lane)
			if keeper == null or keeper.face_down or keeper.bond == null:
				continue
			for other in Board.LANES:
				if battle.board.get_creature(side, other) == keeper.bond:
					_threads.append(_thread(_lane_center(side, lane), _lane_center(side, other)))


func _thread(from: Vector2, to: Vector2) -> Line2D:
	var thread := Line2D.new()
	var start := from + Vector2(0, CARD_SIZE.y * 0.36)
	var end := to + Vector2(0, CARD_SIZE.y * 0.36)
	for i in 21:
		var t := i / 20.0
		thread.add_point(start.lerp(end, t) + Vector2(0, sin(t * PI) * 26.0))
	thread.width = 3.0
	thread.default_color = Color("c8323c")
	thread.antialiased = true
	thread.z_index = 1
	for point in [start, end]:
		var knot := Polygon2D.new()
		var ring := PackedVector2Array()
		for i in 10:
			ring.append(point + Vector2.from_angle(i * TAU / 10) * 4.5)
		knot.polygon = ring
		knot.color = Color("e0555a")
		thread.add_child(knot)
	add_child(thread)
	return thread


# O fio puxa: quem tem o Elo se desfaz e a outra fica.
func _break_bond(from: Vector2i, to: Vector2i) -> void:
	var start := _lane_center(from.x, from.y)
	var goal := _lane_center(to.x, to.y)
	var thread := _thread(start, goal)
	var pull := thread.create_tween()
	pull.tween_property(thread, "width", 9.0, 0.25)
	pull.tween_property(thread, "modulate:a", 0.0, 0.5)
	pull.tween_callback(thread.queue_free)
	_sfx.play(&"apagar", 0.0)
	_float_text(goal, "no lugar dela!", Color("ff8a8f"))
	await get_tree().create_timer(0.3, false).timeout
	var keeper: CardSprite = _table_nodes.get(from)
	if is_instance_valid(keeper):
		_table_nodes.erase(from)
		_crumble(keeper, start)
		_sfx.play(&"derrubar")
	var saved: CardSprite = _table_nodes.get(to)
	if is_instance_valid(saved):
		saved.modulate = Color(1.8, 1.2, 1.2)
		saved.create_tween().tween_property(saved, "modulate", Color.WHITE, 0.6)
	await get_tree().create_timer(0.8, false).timeout


# Quanto a carta gira para apontar para o monte do outro lado, sem nunca ficar de cabeça para baixo.
func _pile_angle(side: int, lane: int) -> float:
	var along := Vector2(PILE_X, PILE_Y[1 - side]) - _lane_center(side, lane)
	return wrapf(along.angle() + PI / 2, -PI / 2, PI / 2)


func _turn_card(card: CardSprite, angle: float) -> void:
	if card.has_meta("turning"):
		(card.get_meta("turning") as Tween).kill()
	var turning := card.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	turning.tween_property(card, "rotation", angle, 0.2)
	card.set_meta("turning", turning)


# O golpe da carta na gaveta `lane` contra `target` (gaveta rival ou o monte).
func _animate_attack(lane: int, target: int) -> void:
	var side := battle.active
	var other := 1 - side
	var direct := target == BattleManager.DIRECT
	var card: CardSprite = _table_nodes[Vector2i(side, lane)]
	var home := card.position
	var rest: float = card.get_meta("rest", card.rotation)
	if card.has_meta("turning"):
		(card.get_meta("turning") as Tween).kill()
	var from := _lane_center(side, lane)
	var goal := Vector2(PILE_X, PILE_Y[other]) if direct else _lane_center(other, target)
	var along := (goal - from).normalized()
	var victim: CardSprite = null if direct else _table_nodes.get(Vector2i(other, target))
	var defender: Creature = null if direct else battle.board.get_creature(other, target)
	var defender_card: CardData = null if direct else defender.data
	card.move_to_front()
	card.lift = 0.8
	# Quem tem uma armadilha armada escolhe se ela dispara neste ataque.
	if side == BattleManager.ENEMY and battle.traps[BattleManager.PLAYER] != null:
		var answer := await _ask_action(battle.traps[BattleManager.PLAYER].title, [["ativar", "Ativar"], ["deixar", "Deixar passar"]],
				Vector2(170, PILE_Y[BattleManager.PLAYER] + 70)) # à esquerda, sem cobrir quem ataca
		battle.hold_trap = answer != "ativar"
	# Carta virada se revela antes de apanhar.
	if defender != null and defender.face_down:
		victim.set_meta("card", defender.data)
		victim.turn_to(_face_of(defender.data, defender.hp), victim.rotation, victim.scale.x)
		_sfx.play(&"baixar")
		await get_tree().create_timer(0.7, false).timeout
	var finishing := _ends_duel(lane, target)
	if finishing:
		_slow_down(goal)

	# Antes de bater, a carta recua e toma impulso.
	var windup := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	windup.tween_property(card, "position", home - along * 26.0, 0.17)
	windup.tween_property(card, "scale", Vector2.ONE * CARD_SCALE * 1.14, 0.17)
	if direct: # vira de frente para o monte que vai atingir
		windup.tween_property(card, "rotation", _pile_angle(side, lane), 0.17)
	await windup.finished

	_sfx.play(&"ataque", 0.1)
	var lunge := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	lunge.tween_property(card, "position", home.lerp(goal - FACE_SIZE / 2, 0.65), 0.1)
	lunge.tween_property(card, "scale", Vector2.ONE * CARD_SCALE, 0.1)
	await lunge.finished

	var report := battle.attack(lane, target)
	# A emboscada pode derrubar quem atacou antes de o golpe chegar.
	var stopped: bool = (report["flipped"] and report["attacker_killed"] and report["damage"] == 0) or report["negated"]
	# Quem atacou e quem apanhou caem junto com o golpe, mais abaixo.
	await _play_effects([Vector2i(side, lane), Vector2i(other, target)])
	if not stopped:
		_hearth.flare(goal)
		if _hearth.burning:
			_sfx.play(&"labareda")
		_cellar.jolt(goal)
		if _cellar.closing:
			_sfx.play(&"abrigo")
		var text := "-%d" % report["damage"]
		if direct:
			text += Idioma.t(" memória(s)")
		_float_text(goal, text, Color("ff6b5a"))
		_sfx.play(&"derrubar" if report["killed"] else &"golpe")
		if direct:
			_sfx.play(&"apagar")
		if report["counter"] > 0:
			_float_text(from, "-%d" % report["counter"], Color("ff6b5a"))
		if report["overflow"] > 0:
			_float_text(Vector2(PILE_X, PILE_Y[other]), Idioma.t("-%d memória(s)") % report["overflow"], Color("ff6b5a"))
			_sfx.play(&"apagar")
		if victim:
			_paper_scraps(goal)
			if not report["killed"]:
				victim.tear_open(true)
	if report["killed"] and victim:
		_table_nodes.erase(Vector2i(other, target))
		_crumble(victim, goal)
		victim.tear_open(false)
	if victim and not stopped:
		_knock_back(victim, along, report["killed"])
	if (side == BattleManager.ENEMY and report["killed"]) or (side == BattleManager.PLAYER and report["attacker_killed"]):
		_react(&"perdeu")
	_shake(9.0 if report["killed"] or direct or report["attacker_killed"] else 4.0)
	await get_tree().create_timer(HIT_STOP, false).timeout
	if finishing:
		# Segura o instante em tempo real antes de o jogo voltar ao normal.
		await get_tree().create_timer(0.9, false, false, true).timeout
		_normal_speed()

	if report["attacker_killed"]:
		_table_nodes.erase(Vector2i(side, lane))
		_crumble(card, card.position + FACE_SIZE / 2)
		card.tear_open(false)
		_sfx.play(&"derrubar")
		await get_tree().create_timer(0.3, false).timeout
	else:
		if report["counter"] > 0:
			card.tear_open(true)
		var back := create_tween()
		back.tween_property(card, "position", home, 0.18)
		back.parallel().tween_property(card, "rotation", rest, 0.18)
		card.lift = 0.0
		await back.finished
	await get_tree().create_timer(0.25, false).timeout
	_refresh()


# A carta atingida é empurrada; se sobreviver, volta balançando.
func _knock_back(card: CardSprite, along: Vector2, killed: bool) -> void:
	var home := card.position
	var turn := card.rotation
	var push := card.create_tween()
	push.tween_property(card, "position", home + along * (38.0 if killed else 26.0), 0.07).set_ease(Tween.EASE_OUT)
	push.parallel().tween_property(card, "rotation", turn + randf_range(0.1, 0.22) * (1.0 if randf() < 0.5 else -1.0), 0.07)
	if killed:
		return
	push.tween_property(card, "position", home, 0.32).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	push.parallel().tween_property(card, "rotation", turn, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# Este ataque derruba a última carta da mesa de alguém, sem monte sobrando, e acaba o duelo?
func _ends_duel(lane: int, target: int) -> bool:
	var other := 1 - battle.active
	if battle.traps[other] != null and not battle.hold_trap:
		return false # a armadilha pode derrubar o ataque
	if other == BattleManager.PLAYER and not battle.revive_pool.is_empty():
		return false # a carta do Quill ainda salva
	var attacker := battle.board.get_creature(battle.active, lane)
	var erased := 0
	var killed := false
	if target == BattleManager.DIRECT:
		erased = battle.direct_hit(attacker.data)
	else:
		var defender := battle.board.get_creature(other, target)
		var open := defender.position == Creature.Position.ATAQUE and not defender.face_down
		var damage := battle.hit(attacker.data, defender.data)
		killed = damage >= defender.hp
		if killed and (open or BattleManager.pierces(attacker.data)):
			erased = damage - defender.hp
	var left := 0
	for l in Board.LANES:
		if battle.board.get_creature(other, l) != null:
			left += 1
	if killed:
		left -= 1
	return left == 0 and battle.decks[other].size() <= erased


# Câmera lenta: o tempo arrasta, a tela chega perto do alvo e a música se cala.
func _slow_down(target: Vector2) -> void:
	_slowed = true
	var music := AudioServer.get_bus_index("Musica")
	_music_db = AudioServer.get_bus_volume_db(music)
	AudioServer.set_bus_volume_db(music, -60.0)
	Engine.time_scale = SLOW_SPEED
	pivot_offset = target
	create_tween().tween_property(self, "scale", Vector2.ONE * SLOW_ZOOM, 0.22).set_trans(Tween.TRANS_SINE)


func _normal_speed() -> void:
	if not _slowed:
		return
	_slowed = false
	Engine.time_scale = 1.0
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Musica"), _music_db)
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_SINE)


# Sair no meio da câmera lenta não pode deixar o jogo lento.
func _exit_tree() -> void:
	Pointer.glow = false
	_normal_speed()


func _shake(strength: float) -> void:
	_treasury.jolt(strength)
	if not Settings.shake:
		return
	var tween := create_tween()
	for offset in [Vector2(0.6, 1.0), Vector2(-0.8, -0.5), Vector2(0.5, -0.3), Vector2(-0.2, 0.2), Vector2.ZERO]:
		tween.tween_property(self, "position", offset * strength, 0.035)


# A carta derrubada queima no lugar e solta cinzas.
func _crumble(card: CardSprite, at: Vector2) -> void:
	card.reparent(self) # sai da mesa antes de ela ser redesenhada
	card.z_index = 2
	card.burn_away(1.0)

	var ashes := Ashes.new(CARD_SIZE / 2)
	ashes.position = at
	add_child(ashes)


# Lascas de papel que saltam da carta no golpe.
func _paper_scraps(at: Vector2) -> void:
	var bits := CPUParticles2D.new()
	bits.texture = VfxTextures.flake()
	bits.position = at
	bits.z_index = 3
	bits.amount = 18
	bits.lifetime = 0.6
	bits.one_shot = true
	bits.explosiveness = 0.95
	bits.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	bits.emission_rect_extents = Vector2(8, CARD_SIZE.y * 0.35)
	bits.direction = Vector2.UP
	bits.spread = 180.0
	bits.initial_velocity_min = 50.0
	bits.initial_velocity_max = 170.0
	bits.gravity = Vector2(0, 340)
	bits.angular_velocity_min = -500.0
	bits.angular_velocity_max = 500.0
	bits.scale_amount_min = 0.25
	bits.scale_amount_max = 0.6
	var fade := Gradient.new()
	fade.set_color(0, Color("f3e8cd"))
	fade.set_color(1, Color(0.8, 0.68, 0.48, 0.0))
	bits.color_ramp = fade
	add_child(bits)
	bits.emitting = true
	bits.finished.connect(bits.queue_free)


func _float_text(at: Vector2, text: String, color: Color) -> void:
	var label := _add_label(self, at - Vector2(120, 20), 240)
	label.text = text
	label.add_theme_font_override("font", UiStyle.title_font(0.6))
	label.add_theme_font_size_override("font_size", 38)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	label.z_index = 3
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", label.position.y - 50, 0.8)
	tween.tween_callback(label.queue_free)


func _refresh() -> void:
	_stop_aim()
	var player := BattleManager.PLAYER
	var rival := BattleManager.ENEMY
	_enemy_info.text = enemy.title if RunState.knows(enemy) else ""
	_candles.set_focus(battle.essence[player])
	_candles.preview_cost = -1
	_pile_counts[player].count = battle.decks[player].size()
	_pile_counts[rival].count = battle.decks[rival].size() + _held_draws
	var jewels := {}
	for i in battle.decks[player].size():
		var held: CardData = battle.decks[player].cards[i]
		if held.gem != &"":
			jewels[i] = held.gem
	_pile_counts[player].gems = jewels
	_rival_hand = maxi(battle.hands[rival].size() - _held_draws, 0)
	var mine: DeckPile = _pile_counts[player]
	var waiting: bool = battle.active == player and battle.pending_draw > 0 and battle.phase == BattleManager.Phase.PRINCIPAL
	mine.calling = battle.can_draw(player) and _can_click_pile()
	mine.note = "compre!" if mine.calling else ("mão cheia" if waiting and battle.hands[player].size() >= BattleManager.MAX_HAND else "")
	_refresh_table()
	_refresh_hand()
	_end_button.disabled = _busy or battle.is_over() or not _can_end_turn() or battle.can_draw(player)
	var left: int = battle.decks[player].size()
	_danger.level = 0.0 if battle.is_over() or left > LOW_DECK else 1.0 - (left - 1) * 0.12
	_danger.period = 1.25 if left > 2 else 0.85
	if not _low_said and not battle.is_over() and battle.decks[player].size() <= LOW_DECK:
		_low_said = true
		_react(&"monte")
	if battle.is_over() and not _ended:
		_ended = true
		_voice.hush()
		_sfx.play(&"vitoria" if battle.winner == player else &"derrota", 0.0)
		_show_result()


func _refresh_table() -> void:
	# A carta que vai levar um tiro continua como estava na mesa até o tiro chegar.
	var kept := {}
	for event in _effects:
		var spot: Vector2i = event["to"]
		var node: CardSprite = _table_nodes.get(spot)
		if event["kind"] == &"tiro" and is_instance_valid(node) and node.get_parent() == _table_cards:
			_table_cards.remove_child(node)
			kept[spot] = node
	_clear(_table_cards)
	_table_nodes.clear()
	for spot in kept:
		_table_cards.add_child(kept[spot])
		_table_nodes[spot] = kept[spot]
	_preview.visible = false
	# A mesa é redesenhada várias vezes: o foco continua de onde estava.
	var now := Time.get_ticks_msec()
	for spot in _evolved:
		_focusing[spot] = now
	for side in 2:
		for lane in Board.LANES:
			if battle.board.get_creature(side, lane) == null or kept.has(Vector2i(side, lane)):
				continue
			var card := _redraw_card(side, lane)
			var spot := Vector2i(side, lane)
			if _focusing.has(spot):
				var done: float = (now - _focusing[spot]) / (FOCUS_TIME * 1000.0)
				if done < 1.0:
					card.focus_in(done, FOCUS_TIME)
				else:
					_focusing.erase(spot)
	_evolved.clear()
	_draw_threads()
	_show_armed()
	var terrain := _shown_terrain if _vault_pending else battle.terrain
	if terrain != null:
		_make_card(_table_cards, terrain, TERRAIN_POS, -1, TERRAIN_TILT)
	_shown_terrain = terrain
	_show_terrain_mood()


# A carta armada fica virada, saindo de trás do monte do dono.
func _show_armed() -> void:
	for side in 2:
		if is_instance_valid(_armed_cards[side]):
			_armed_cards[side].queue_free()
		_armed_cards[side] = null
		var trap: CardData = battle.traps[side]
		if trap == null:
			continue
		var at := Vector2(PILE_X, PILE_Y[side]) + ARM_AT
		var armed := _make_card(self, null, at, -1, ARM_TILT[side], CARD_SCALE * 0.9)
		move_child(armed, _pile_counts[side].get_index()) # por trás do monte
		if side == BattleManager.PLAYER:
			armed.set_meta("front", _face_of(trap, 0))
		# Sem texto: a carta armada pulsa, devagar, num vermelho de cera.
		var pulse := armed.create_tween().set_loops()
		pulse.tween_property(armed, "modulate", Color(1.3, 0.8, 0.72), 1.1).set_trans(Tween.TRANS_SINE)
		pulse.tween_property(armed, "modulate", Color.WHITE, 1.1).set_trans(Tween.TRANS_SINE)
		_armed_cards[side] = armed


# Desenha a carta da gaveta como ela está: em pé no ataque, deitada na defesa, de costas se virada.
func _redraw_card(side: int, lane: int) -> CardSprite:
	var spot := Vector2i(side, lane)
	var old: CardSprite = _table_nodes.get(spot)
	if is_instance_valid(old) and old.get_parent() == _table_cards:
		_table_cards.remove_child(old)
		old.queue_free()
	var creature := battle.board.get_creature(side, lane)
	var defending := creature.position == Creature.Position.DEFESA
	var turn: float = SCATTER[side][lane][1] * 1.2 + (PI / 2 if defending else 0.0)
	var card := _make_card(_table_cards, null if creature.face_down else creature.data, _lane_center(side, lane),
			creature.hp, turn, DEFENSE_SCALE if defending else CARD_SCALE)
	card.set_meta("defending", defending)
	if creature.gilded:
		card.set_gold(1.0)
	# A sua carta virada continua legível para você, na lupa e no bilhete.
	if creature.face_down and side == BattleManager.PLAYER:
		card.set_meta("card", creature.data)
		card.set_meta("front", _face_of(creature.data, creature.hp))
		card.set_gem(creature.data.gem)
	_table_nodes[spot] = card
	return card


func _refresh_hand() -> void:
	_hovered = null
	_dragged = null
	_clear_forecast()
	_aim_tip(Vector2.INF)
	_clear(_hand)
	var cards: Array = battle.hands[BattleManager.PLAYER]
	var spacing := minf(FAN_STEP, HAND_WIDTH / maxi(cards.size(), 1))
	for i in cards.size():
		var offset := i - (cards.size() - 1) / 2.0
		# Leque: as pontas descem e inclinam.
		var center := Vector2(640 + offset * spacing, HAND_Y + offset * offset * 5.0)
		var view := _make_card(_hand, cards[i], center, -1, offset * FAN_TURN, HAND_SCALE)
		view.set_meta("hand_index", i)
		view.set_meta("turn", offset * FAN_TURN)


func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()
