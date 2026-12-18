class_name BattleScene
extends Control

# Duelo em 2D, visto de cima. Formas simples até a arte final existir.
const ENEMY_DELAY := 0.8
const RESULT_DELAY := 1.3
const GIFT_SIZE := 150.0 # a relíquia que um rival difícil entrega
const MAP_SCENE := "res://scenes/map/map.tscn"
const SLOW_SPEED := 0.3 # velocidade do golpe que decide o duelo
const SLOW_ZOOM := 1.18
const LOW_FINGERS := 2
const FOCUS_TIME := 1.5 # a carta evoluída entrando em foco
const ENEMY_PREVIEW := 0.9 # quanto a prévia da sua vida fica à mostra antes do golpe do rival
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
const CAST_TARGET := Board.LANES + 3 # a magia se usa soltando no mesmo lugar da armadilha
const ARM_AT := Vector2(46, 14) # onde a carta armada fica, em relação ao monte
const ARM_TILT := [-0.2, 0.22]
const TERRAIN_POS := Vector2(902.0, 298.0) # à direita, no meio das duas fileiras
const TERRAIN_TILT := -0.04
# Mão do adversário: fica no canto superior esquerdo.
const HAND_ART_SCALE := 0.3
const HAND_ANGLE := -0.42
const ENEMY_REST := Vector2(155, 285)
const HAND_TOP := Vector2(330, -150) # fora da tela: onde o rival guarda as cartas
# O furto: a mão se arrasta até a carta e volta devagar; dá tempo de estapear.
# As pedras guardadas ficam enfileiradas no canto de baixo, à direita.
const GEM_SHELF := Vector2(962, 584)
const GEM_SHELF_STEP := 36.0
const GEM_SHELF_SIZE := 30.0
const GEM_GAP := GEM_SHELF_SIZE * 1.1 # uma pedra não fica em cima da outra
const SLAP_RADIUS := 125.0
# Para apontar, o braço gira em torno de um ombro fora da tela.
const SHOULDER := Vector2(-60, -60)
const POINT_REACH := 470.0
const POINT_MIN_Y := 190.0 # abaixo do balão de fala

# Uma carta foi jogada ou um turno inteiro terminou.
signal progressed

var battle := BattleManager.new()
var rival_hand := RivalHand.new(self)
var card_preview := CardPreview.new(self)
var terrain_view := TerrainView.new(self)
var effect_player := EffectPlayer.new(self)
var rival_name := RivalName.new(self)
var life_hands := LifeHands.new(self)
var enemy: EnemyData
var _table: TextureRect
var _busy := false
var _evolved: Array = []
var _focusing := {} # gaveta -> quando a carta dali começou a entrar em foco
var _danger := DangerPulse.new()
var _tired := DangerPulse.new() # o cansaço: a mesma batida nas bordas, apagada e lenta
var _slots: Array = []
var _table_cards: Control
var card_strings: CardStrings
var _armed_cards: Array = [null, null] # a carta virada de cada armadilha, atrás do monte
var _table_nodes := {}
var _shown_terrain: CardData # o terreno que está desenhado na mesa
var _vault_pending := false # a sala já vale na regra, mas a mão ainda não a baixou
var _river: River
var _hearth: Hearth
var _garden: Garden
var _cellar: Cellar
var _treasury: Treasury
var _other_hand: HandRig # só aparece para oferecer as gemas
var _shelved: Array = [] # as pedras que o jogador já tem, na mesa
var _effects: Array = [] # habilidades que agiram e ainda não foram animadas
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
var _aiming := -1 # gaveta da carta que está escolhendo alvo
var _offering: Array = [] # gavetas entre as quais se escolhe o sacrifício do Banquete (vazio = não está escolhendo)
signal _offered(lane: int)
var _show: SpellShow # a magia ou a armadilha em cena
var _history := PlayHistory.new()
var _first_time := FirstTime.new()
var _arrow := AttackArrow.new()
var _pressed_lane := -1 # carta da mesa com o botão ainda apertado
var _pressed_at := Vector2.ZERO
var _slowed := false
var _music_db := 0.0
var _pile_counts: Array = [null, null]
var _enemy_info: Label
var _rule_info: Label
var _lane_slots: Array = [] # SlotView das gavetas, dos dois lados
var _candles := FocusCandles.new()
var _light := TableLight.new(0.42)
# Cartas que o rival já comprou mas a mão ainda não tirou do monte.
var _held_draws := 0
var _rival_hand := 0 # cartas na mão do rival, como a mesa já mostrou
var _quill: QuillCard
var _voice := HandVoice.new()
var _low_said := false
var _told := false # neste duelo o rival já contou alguma coisa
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


func _ready() -> void:
	Engine.time_scale = Settings.game_speed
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
	battle.tired.connect(func(side: int) -> void:
		effect_player._float_text(_life_spot(side) - Vector2(0, 40), Idioma.t("-1 cansaço"), Color("c9b48a"))
		_weary())
	battle.manual_side = BattleManager.PLAYER
	battle.revived.connect(_on_revived)
	battle.tide.connect(func(amount: int) -> void:
		effect_player._float_text(_life_spot(BattleManager.PLAYER) - Vector2(0, 40), Idioma.t("-%d maré") % amount, Color("7fb4d9")))
	battle.rule_used.connect(rival_name._reveal_rival)
	battle.dripped.connect(terrain_view._on_drip)
	battle.hurt.connect(life_hands.on_hurt)
	battle.relic_used.connect(life_hands.on_relic)
	battle.reshuffled.connect(_on_reshuffled)
	battle.bloomed.connect(terrain_view._on_bloom)
	battle.acted.connect(func(event: Dictionary) -> void:
		_vault_pending = _vault_pending or event["kind"] == &"cofre"
		_effects.append(event))
	_move_ui_to_screen()
	_setup_battle()
	rival_name._show_rule()
	if RunState.quill:
		battle.second_life = true
		_place_quill(RunState.quill_pos, RunState.quill_turn)
	_candles.movable = true
	_started = true
	_candles.new_turn(battle.essence[BattleManager.PLAYER])
	life_hands.start()
	_refresh()
	_react(&"entrada")


func _place_quill(at: Vector2, turn: float) -> void:
	if at.x > 900.0 and at.y > 320.0: # ali agora descansa a sua mão
		at = RunState.QUILL_SPOT
	_quill = QuillCard.new()
	_quill.position = at
	_quill.rotation = turn
	_quill.z_index = 1
	_quill.moved.connect(func(pos: Vector2, angle: float) -> void:
		RunState.quill_pos = pos
		RunState.quill_turn = angle)
	add_child(_quill)


# O baralho acabou e as cartas usadas voltaram para ele.
func _on_reshuffled(side: int) -> void:
	if not _started:
		return
	effect_player._float_text(Vector2(PILE_X, PILE_Y[side]), "embaralhado!", Color("f3e3bd"))
	_sfx.play(&"comprar")


# A mão se fechou e o bilhete do Quill rasgou: dois dedos se abrem de novo.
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
	_voice.lines = enemy.lines_at(RunState.difficulty)
	var rival := RivalLore.id_of(enemy)
	if not Collection.has_rival(rival):
		Collection.see_rival(rival)
		get_tree().create_timer(1.5, false).timeout.connect(Achievements.tell_book.bind(rival))
	battle.face(enemy)
	if enemy.vault != null:
		_treasury.prepare()
	battle.relics = _relics()
	if RunState.difficulty >= Difficulty.FINGERS and RunState.is_boss_fight():
		battle.resist[BattleManager.ENEMY] += 1
	battle.start(RunState.deck, RunState.empowered(enemy.cards))
	_dress_table()


# As relíquias que o jogador usa neste duelo.
func _relics() -> Array:
	return RunState.relics


# Um dos fundos do rival. Sai da semente e da sala: continuar a run mostra o mesmo.
func _dress_table() -> void:
	if enemy.backgrounds.is_empty():
		return
	var pick := posmod(hash(Vector2i(RunState.map_seed, RunState.node)), enemy.backgrounds.size())
	_table.texture = load(enemy.backgrounds[pick])
	_table.material = Mood.rival_grade(enemy)


func _hand_profile() -> HandProfile:
	return RunState.current_enemy().hand


func _is_allowed(_hand_index: int, _target: int) -> bool:
	return true


func _can_end_turn() -> bool:
	return true


# Onde está a vida de cada lado: é para lá que vão os golpes diretos.
func _life_spot(side: int) -> Vector2:
	return life_hands.spot(side)


# O ponto está sobre a vida do rival?
func _life_under(at: Vector2) -> bool:
	return life_hands.under(BattleManager.ENEMY, at)


# O jogador pode fechar um dedo por vontade própria?
func _can_offer() -> bool:
	return battle.can_offer()


# Os avisos da primeira vez aparecem neste duelo?
# O cansaço pesou: as bordas da tela escurecem numa batida só.
func _weary() -> void:
	_tired.level = 1.0
	_sfx.play(&"coracao", 0.0)
	await get_tree().create_timer(1.1, false).timeout
	_tired.level = 0.0


func _teaches() -> bool:
	return true


# `action`: "ataque" ou "virada" ao baixar; "atacar", "virar" ou "posicao" numa carta da mesa.
func _is_action_allowed(_lane: int, _action: String) -> bool:
	return true


func _is_attack_allowed(_lane: int, _target: int) -> bool:
	return true


func _react(kind: StringName) -> void:
	if (kind == &"dedos" or kind == &"ultimo") and _tell():
		return
	_voice.react(kind)


# Ferido, o rival às vezes conta um pedaço da história, no lugar do comentário de sempre. Cada pedaço, uma vez só.
func _tell() -> bool:
	var line := "" if _told else RivalLore.next_tell(RivalLore.id_of(enemy))
	if line == "":
		return false
	_told = true
	Collection.hear(line)
	_voice.hush()
	var story := StoryLine.new(line, enemy.title, enemy.voice, _enemy_hand)
	story.finished.connect(Achievements.tell_book.bind(RivalLore.id_of(enemy)))
	add_child(story)
	var stage := _table_stage()
	if stage != null:
		stage.to_screen(story)
	return true


func _can_click_pile() -> bool:
	return true


func _play_enemy_turn() -> void:
	var before := _enemy_lanes()
	EnemyAI.play_turn(battle)
	await rival_hand._enemy_reach(before)


# [gaveta, alvo] do próximo ataque do rival, ou [] quando ele terminou.
func _next_enemy_attack() -> Array:
	return EnemyAI.next_attack(battle)


func _show_result() -> void:
	await get_tree().create_timer(RESULT_DELAY, false).timeout
	if battle.winner == BattleManager.PLAYER and enemy.other_hand != null:
		life_hands.reopen()
		await _offer_gems()
	elif battle.winner == BattleManager.PLAYER and RunState.relic_drop() != &"" and _teaches():
		await _hand_relic(RunState.relic_drop())
	else:
		await life_hands.leave(1 - battle.winner)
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
		if not scene_file_path.contains("tutorial"):
			Achievements.won_against(enemy.resource_path)
	if battle.winner != BattleManager.PLAYER:
		var last := RunState.difficulty >= Difficulty.LAST_CHANCE
		if last:
			RunState.finish_run()
		screen.show_defeat(enemy.title if RunState.knows(enemy) else "O desconhecido", last)
	elif RunState.is_boss_fight():
		screen.show_run_won(RunState.win_run())
	else:
		var gained := RunState.fragment_reward()
		RunState.add_fragments(gained)
		screen.show_victory(enemy.title if RunState.knows(enemy) else "O desconhecido", RunState.reward_choices(), _faces, gained, RunState.ash_reward())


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
	var cast_slot := _add_slot(Vector2(PILE_X, PILE_Y[BattleManager.PLAYER]) + ARM_AT, "Usar", ARM_TILT[BattleManager.PLAYER])
	cast_slot.visible = false # no mesmo lugar da armadilha, só aparece quando se arrasta uma magia
	_slots.append(cast_slot)
	add_child(_light) # a mesa fica na penumbra; as cartas e as mãos ficam por cima
	Mood.light(_light, &"duelo")
	for i in RunState.gems.size():
		_shelve_gem(StringName(RunState.gems[i]), i)
	_separate_gems()

	_table_cards = _add_layer()
	_enemy_hand = FingerHand3D.new() if _hand_profile().model != null else HandRig.new()
	_enemy_hand.profile = _hand_profile()
	if _enemy_hand is FingerHand3D:
		_enemy_hand.home = ENEMY_REST
	_enemy_hand.position = ENEMY_REST
	_enemy_hand.rotation = HAND_ANGLE
	_enemy_hand.scale = Vector2.ONE * HAND_ART_SCALE
	_enemy_hand.z_index = 1 # junto com a carta carregada, acima das placas
	add_child(_enemy_hand)
	life_hands.build()
	_hand = _add_layer()
	card_strings = CardStrings.new(self)
	add_child(card_strings) # por cima das cartas; a mão do rival fica acima dele


func _process(delta: float) -> void:
	var lamps: Array = [{"at": Vector2(640, 330), "radius": 640.0, "strength": 0.62}, {"at": Vector2(640, 660), "radius": 400.0, "strength": 0.34}]
	if is_instance_valid(_candles):
		_light.set_lights(lamps + (_candles.light_points() if _candles.visible else []))
	var hand_lamps := lamps + (_candles.light_points() if is_instance_valid(_candles) and _candles.visible else [])
	_enemy_hand.set_lamps(hand_lamps)
	life_hands.mine.set_lamps(hand_lamps + [{"at": Vector2(1010, 560), "radius": 420.0, "strength": 0.4}])
	life_hands.process(delta)
	if is_instance_valid(_other_hand):
		_other_hand.set_lamps(hand_lamps)
	if _tip_card != null and _tip_wait > 0.0:
		_tip_wait -= delta
		if _tip_wait <= 0.0:
			card_preview._show_tip()
	if _river.visible:
		terrain_view._bob_cards()
	if _hand_scripted:
		_hand_velocity = Vector2.ZERO
		return
	var goal := _enemy_target
	var angle := HAND_ANGLE
	var pointing := _point_target != Vector2.INF and _carried == null
	if pointing:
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
		_carried.position = rival_hand._held_point() - FACE_SIZE / 2
		_carried.rotation = _enemy_hand.rotation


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
	_preview.position = Vector2(978, 130)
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
	_tired.modulate = Color(0.45, 0.4, 0.36)
	_tired.period = 2.0
	add_child(_tired)
	_danger.beat.connect(func() -> void: _sfx.play(&"coracao", 0.0))
	add_child(_arrow)
	add_child(_forecast)
	add_child(_tip)
	_history.position = Vector2(1211, 126) # rente à borda; a carta ampliada e os bilhetes abrem à esquerda dele
	add_child(_history)
	add_child(_first_time)
	_enemy_info = _add_tag(Vector2(542, 14), Vector2(200, 42), 18)
	var held := HandCount.new(func() -> int: return _rival_hand)
	held.position = Vector2(212, 4)
	_enemy_info.add_child(held)
	_rule_info = _add_tag(Vector2(462, 62), Vector2(360, 20), 11)
	for tag: Control in [_enemy_info, _rule_info]:
		tag.z_index = 7 # por cima dos fios do Marionetista

	_voice.z_index = 6
	add_child(_voice)

	_actions = VBoxContainer.new()
	_actions.position = Vector2(1030, 640)
	_actions.z_index = 7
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
	var stage := _table_stage()
	if stage != null:
		view.mirror_to(stage)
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


# A mesa 3D em que o duelo está, se ele estiver numa (câmera sentada).
func _table_stage() -> TableStage:
	var stage := get_viewport().get_parent() as TableStage if get_viewport() != null else null
	return stage if stage != null and TableStage.SEATED else null


# Na mesa 3D, a interface que não é da mesa (encerrar o turno, o nome do rival, a fala, a lupa) fica na tela.
func _move_ui_to_screen() -> void:
	var stage := _table_stage()
	if stage == null:
		return
	for node: Node in [_actions, _enemy_info, _rule_info, _voice, _preview, _danger]:
		stage.to_screen(node)


# A face com o ataque que a carta tem agora, contando o terreno.
func _face_of(card: CardData, hp := -1, side := -1) -> Texture2D:
	var fed := card.fed if card != null else 0
	return _faces.texture(card, hp, (battle.attack_bonus(card, side) if battle != null else 0) + fed)


func _unhandled_input(event: InputEvent) -> void:
	if _stealing:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
				and make_input_local(event).position.distance_to(rival_hand._held_point()) < SLAP_RADIUS:
			_slapped = true
		return
	if not _offering.is_empty():
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_offered.emit(-1)
		elif event is InputEventMouseButton and event.pressed:
			var pick := _own_card_at(make_input_local(event).position)
			_offered.emit(pick if _offering.has(pick) else -1)
		return
	if is_instance_valid(_show) and _show.waiting:
		if (event is InputEventMouseButton and event.pressed) or event.is_action_pressed("ui_accept"):
			get_viewport().set_input_as_handled()
			_show.skip()
		return
	if _aiming >= 0 and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_cancel_aim()
		return
	if not event is InputEventMouse:
		return
	var at: Vector2 = make_input_local(event).position
	if event is InputEventMouseMotion:
		life_hands.point(at)
		if _dragged:
			_dragged.position = at - FACE_SIZE / 2
			if terrain_view._near_vault(at):
				terrain_view._guard_vault(at)
			else:
				card_preview._update_forecast(at)
		elif _aiming >= 0:
			_update_aim(at)
		elif _pressed_lane >= 0:
			if at.distance_to(_pressed_at) > DRAG_START:
				_drag_attack(_pressed_lane, at)
		elif _can_look():
			_hover(_pick_hand_card(at))
			if _hovered:
				# A carta se inclina na direção do mouse.
				var offset := (at - _hovered.position - FACE_SIZE / 2) / (FACE_SIZE * HAND_SCALE)
				_hovered.look = Vector2(offset.y, -offset.x) * 0.7
			card_preview._show_preview(at)
			card_preview._aim_tip(at)
			card_preview._show_past(_history.entry_at(at))
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed and _aiming >= 0:
			_cancel_aim()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and not _busy and not battle.is_over():
			if _contains(_pile_counts[BattleManager.PLAYER], at):
				_click_pile()
				return
			if _aiming < 0 and life_hands.under(BattleManager.PLAYER, at):
				life_hands.ask_offer()
				return
			_dragged = _pick_hand_card(at)
			if _dragged:
				card_preview._aim_tip(Vector2.INF)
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
		effect_player._float_text(_lane_center(BattleManager.PLAYER, lane), _why_no_attack(lane), UiStyle.CHALK)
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
		options.append(["virar", "Revelar"])
	if battle.can_change_position(player, lane):
		var attacking := battle.board.get_creature(player, lane).position == Creature.Position.ATAQUE
		options.append(["posicao", "Pôr em defesa" if attacking else "Pôr em ataque"])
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
	if creature.gilded:
		return "ela não ataca"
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
		effect_player._float_text(center, _why_idle(lane), UiStyle.CHALK)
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
	await effect_player._play_effects()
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
	card_preview._aim_tip(Vector2.INF)
	_preview.visible = false
	var was_busy := _busy # a pergunta da armadilha vem no meio do ataque do rival
	_busy = true
	var note := ActionNote.new(title, options, at)
	add_child(note)
	var action: String = await note.chosen
	note.queue_free()
	_busy = was_busy
	return action


# ---- escolher o alvo ----


func _start_aim(lane: int) -> void:
	_aiming = lane
	card_preview._aim_tip(Vector2.INF)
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
			life_hands.marks[BattleManager.ENEMY].calling = true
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
			if _life_under(at):
				return target
		elif _contains(_lane_slots[Board.LANES + target], at) or _contains(_table_nodes[Vector2i(BattleManager.ENEMY, target)], at):
			return target
	return NO_TARGET


func _update_aim(at: Vector2) -> void:
	card_preview._clear_forecast()
	var target := _aim_at(at)
	life_hands.marks[BattleManager.ENEMY].preview = -1
	var from := _lane_center(BattleManager.PLAYER, _aiming) - Vector2(0, 14)
	var aimer: CardSprite = _table_nodes[Vector2i(BattleManager.PLAYER, _aiming)]
	_turn_card(aimer, _pile_angle(BattleManager.PLAYER, _aiming) if target == BattleManager.DIRECT else aimer.get_meta("rest"))
	if at == Vector2.INF:
		_arrow.visible = false
	elif target == NO_TARGET:
		_arrow.point(from, at, false)
	else:
		var goal := _life_spot(BattleManager.ENEMY) if target == BattleManager.DIRECT else _lane_center(BattleManager.ENEMY, target)
		_arrow.point(from, goal, true)
	if target == NO_TARGET:
		var direct: bool = BattleManager.DIRECT in battle.attack_targets(_aiming)
		_forecast.present("Escolha o alvo", [["Solte sobre a mão do rival." if direct else "Solte sobre uma carta rival.", UiStyle.INK]])
	else:
		var outcome := PlayForecast.of_attack(battle, _aiming, target)
		card_preview._present_forecast("Se atacar aqui", outcome["lines"])
		var hurt := battle.hand_damage(BattleManager.PLAYER, _aiming, target)
		if hurt > 0:
			life_hands.marks[BattleManager.ENEMY].preview = battle.life_after(BattleManager.ENEMY, hurt)
		if outcome["kills"]:
			card_preview._doom(target)
	_forecast.position = Vector2(950, 250)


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
	card_preview._clear_forecast()
	for slot: SlotView in _lane_slots:
		slot.highlighted = false
	life_hands.marks[BattleManager.ENEMY].calling = false
	life_hands.marks[BattleManager.ENEMY].preview = -1


func _player_attack(lane: int, target: int) -> void:
	_stop_aim()
	_refresh_table() # devolve as cartas ao lugar antes do golpe
	_busy = true
	_end_button.disabled = true
	await effect_player._animate_attack(lane, target)
	_busy = false
	_refresh()
	progressed.emit()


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


# Passar o mouse acende a carta e abre a lupa. O tutorial desliga isso enquanto a mesa ainda não apareceu.
func _can_look() -> bool:
	return true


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
	card_preview._clear_forecast()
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
	var played: CardData = battle.hands[BattleManager.PLAYER][index]
	if target == ARM_TARGET and _is_allowed(index, target):
		if battle.traps[BattleManager.PLAYER] != null:
			effect_player._float_text(at, "já há uma armadilha armada", UiStyle.CHALK)
		done = battle.arm(BattleManager.PLAYER, index)
	elif target == CAST_TARGET and _is_allowed(index, target):
		var spell: CardData = battle.hands[BattleManager.PLAYER][index]
		var choice := -1
		if spell.effects.any(func(effect: Effect) -> bool: return effect is EffectBanquet):
			var lanes := EffectBanquet.offerings(battle, BattleManager.PLAYER)
			if lanes.size() > 1:
				_highlight_targets(-1)
				_refresh()
				choice = await _choose_offering(lanes)
				if choice < 0:
					_refresh()
					return
			elif lanes.size() == 1:
				choice = lanes[0]
		if battle.can_cast(BattleManager.PLAYER, index):
			_highlight_targets(-1)
			await effect_player._play_cast(index, choice, at)
			progressed.emit()
			return
	elif target == DISCARD_TARGET and _is_allowed(index, target):
		var card: CardData = battle.hands[BattleManager.PLAYER][index]
		done = battle.discard(BattleManager.PLAYER, index)
		if done:
			effect_player._burn(card, at)
	elif target == TERRAIN_TARGET and battle.terrain_locked() and battle.hands[BattleManager.PLAYER][index].is_terrain:
		terrain_view._refuse_terrain()
		target = -1 # a recusa tem o próprio som
	elif target == TERRAIN_TARGET and _is_allowed(index, target):
		done = battle.play_terrain(BattleManager.PLAYER, index)
	elif target >= 0 and target < Board.LANES and battle.is_locked(target):
		rival_name._reveal_rival() # tentar a gaveta trancada também entrega o segredo
	_highlight_targets(-1)
	_refresh()
	if done:
		_sfx.play(&"queimar" if target == DISCARD_TARGET else &"baixar")
		if target == ARM_TARGET:
			_remember(BattleManager.PLAYER, played, "armou")
		elif target == TERRAIN_TARGET:
			_remember(BattleManager.PLAYER, played, "preparou o terreno")
		progressed.emit()
	elif target >= 0:
		if battle.phase == BattleManager.Phase.BATALHA:
			effect_player._float_text(at, "a batalha já começou", UiStyle.CHALK)
		_sfx.play(&"negado", 0.0)


# Banquete: o jogador toca na carta sua que será sacrificada. Devolve a gaveta, ou -1 se desistir.
func _choose_offering(lanes: Array) -> int:
	_busy = true
	_offering = lanes
	var note := _add_label(self, Vector2(340, 300), 600)
	note.text = Idioma.t("Escolha a carta que vira banquete")
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_override("font", UiStyle.title_font(0.6))
	note.add_theme_font_size_override("font_size", 34)
	note.add_theme_color_override("font_color", Color("ff8a8f"))
	note.add_theme_color_override("font_outline_color", Color.BLACK)
	note.add_theme_constant_override("outline_size", 8)
	note.z_index = 6
	for lane in lanes:
		var node: CardSprite = _table_nodes[Vector2i(BattleManager.PLAYER, lane)]
		node.modulate = Color(1.5, 0.8, 0.8)
		node.z_index = 5
	var lane: int = await _offered
	_offering = []
	note.queue_free()
	_busy = false
	return lane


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
		_remember(player, card, "baixou virada" if action == "virada" else "baixou")
		_candles.set_focus(battle.essence[player]) # as velas pagam na hora, antes de a habilidade agir
	if not _effects.is_empty():
		# A carta aparece primeiro; só depois a habilidade dela age.
		_busy = true
		_end_button.disabled = true
		_refresh_hand()
		_redraw_card(player, lane)
		await get_tree().create_timer(0.3, false).timeout
		await effect_player._play_effects()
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
		effect_player._burn(card, at)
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
	await effect_player._play_effects()
	if not battle.is_over():
		await rival_name._show_lock()
		await _enemy_draw()
		await get_tree().create_timer(ENEMY_DELAY, false).timeout
		await rival_hand._try_theft()
		await _play_enemy_turn()
		_refresh()
		await get_tree().create_timer(ENEMY_DELAY, false).timeout
		_enemy_target = ENEMY_REST
		await _enemy_attacks()
		battle.end_turn()
		_refresh()
		await effect_player._play_effects()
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
		var mine: FingerMarks = life_hands.marks[BattleManager.PLAYER]
		var hurt := battle.hand_damage(BattleManager.ENEMY, move[0], move[1])
		if hurt > 0: # antes do golpe, os lacres mostram com quanto você vai ficar
			mine.preview = battle.life_after(BattleManager.PLAYER, hurt)
			mine.calling = true
			await get_tree().create_timer(ENEMY_PREVIEW, false).timeout
		await effect_player._animate_attack(move[0], move[1])
		mine.preview = -1
		mine.calling = false


# Como está cada gaveta do rival: [criatura, virada, posição] ou null.
func _enemy_lanes() -> Array:
	var used: Array = []
	for lane in Board.LANES:
		var creature := battle.board.get_creature(BattleManager.ENEMY, lane)
		used.append(null if creature == null else [creature, creature.face_down, creature.position])
	return used


# Quem jogou, para os textos da magia e do histórico: "Você usou", "A Nobre usou".
func _who(side: int, did: String) -> String:
	if side == BattleManager.PLAYER:
		return Idioma.t("Você %s" % did)
	return Idioma.t("%s " + did) % Idioma.t(enemy.title if RunState.knows(enemy) else "O rival")


# Guarda a jogada no histórico. Carta virada do rival fica de costas: ninguém sabe qual é.
func _remember(side: int, card: CardData, did: String, outcome: Array = [], secret := false) -> void:
	var lines: Array = []
	if not secret:
		lines.append([Idioma.t(card.title), UiStyle.WAX])
		for effect in card.effects:
			lines.append([effect.describe(), UiStyle.INK])
	for line: String in outcome:
		lines.append([line, Color("2f5a2a")])
	_history.add(side, _face_of(null if secret else card), _who(side, did), lines)


# Pausa no ritmo de quem está jogando.
func _hand_pause(seconds: float) -> Signal:
	return get_tree().create_timer(seconds * _enemy_hand.profile.tempo, false).timeout


# A mão tira do monte cada carta comprada e leva para o topo da tela.
# O número do monte só cai quando ela agarra.
func _enemy_draw(most := 99) -> void:
	var side := BattleManager.ENEMY
	var pile := Vector2(PILE_X, PILE_Y[side])
	while _held_draws > 0 and most > 0:
		most -= 1
		_enemy_target = rival_hand._reach_for(pile)
		await _hand_pause(0.45)
		_enemy_hand.gripping = true
		_sfx.play(&"comprar")
		await _hand_pause(0.15)
		_held_draws -= 1
		_pile_counts[side].count = battle.decks[side].size() + _held_draws
		rival_hand._carry_card()
		_enemy_target = HAND_TOP
		await _hand_pause(0.6)
		_enemy_hand.gripping = false
		_carried.queue_free()
		_carried = null
		_rival_hand += 1 # a carta chegou à mão
	_enemy_target = ENEMY_REST


# ---- a mão que furta ----


# ---- as gemas ----


# Em colunas de três, para cima: à direita descansa a sua mão.
func _shelf_spot(index: int) -> Vector2:
	return GEM_SHELF + Vector2(index % 3 * GEM_SHELF_STEP, index / 3 * -GEM_SHELF_STEP)


func _shelve_gem(kind: StringName, index: int) -> void:
	if not Gem.KINDS.has(kind):
		return
	var gem := Gem.new(kind, GEM_SHELF_SIZE)
	gem.place(RunState.gem_spots.get(index, _shelf_spot(index)))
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
	card_preview._aim_tip(Vector2.INF)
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
	var spot := _shelf_spot(RunState.gems.size())
	RunState.gems.append(String(kind))
	RunState.autosave()
	var slide := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	slide.tween_property(gem, "position", spot - gem.size / 2, 0.9)
	slide.tween_property(gem, "scale", Vector2.ONE * (GEM_SHELF_SIZE / GemGift.SIZE), 0.9)
	gem.set_glow(0.0)
	await slide.finished
	await get_tree().create_timer(1.6, false).timeout


# O rival vencido larga uma relíquia no meio da mesa e recua; a ficha dela pergunta se o jogador a usa.
func _hand_relic(id: StringName) -> void:
	_busy = true
	_end_button.disabled = true
	card_preview._aim_tip(Vector2.INF)
	_preview.visible = false
	_hand_scripted = true
	_enemy_hand.pointing = false
	_enemy_hand.height = 1.0
	if _enemy_hand is FingerHand3D:
		life_hands.hand(BattleManager.ENEMY).set_life(BattleManager.FINGERS, 1)
	var up := create_tween().set_parallel()
	up.tween_property(_enemy_hand, "position", _enemy_hand.position + Vector2.UP.rotated(_enemy_hand.rotation) * 620.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	for thing: CanvasItem in [_table_cards, _hand, _end_button] + _lane_slots + _slots:
		up.tween_property(thing, "modulate:a", 0.0, 0.6)
	await up.finished
	_enemy_hand.rotation = 0.0
	_enemy_hand.gripping = true
	_enemy_hand.z_index = 6
	var gift := RelicView.new(id, GIFT_SIZE)
	gift.z_index = 5 # os dedos cobrem a ponta da peça
	add_child(gift)
	var carry := func(y: float) -> void:
		_enemy_hand.position = Vector2(640, y)
		gift.position = _enemy_hand.position - Vector2(GIFT_SIZE / 2, GIFT_SIZE * 0.67)
	carry.call(-320.0)
	var down := create_tween()
	down.tween_method(carry, -320.0, 330.0, 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	down.parallel().tween_property(_enemy_hand, "height", 0.4, 1.0)
	await down.finished
	await get_tree().create_timer(0.2, false).timeout
	_enemy_hand.gripping = false
	_sfx.play(&"baixar", 0.0)
	await get_tree().create_timer(0.4, false).timeout
	var away := create_tween().set_parallel()
	away.tween_property(_enemy_hand, "position", Vector2(640, -320), 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	away.tween_property(_enemy_hand, "height", 1.0, 0.9)
	await away.finished
	await get_tree().create_timer(0.4, false).timeout
	var choice := RelicChoice.new(id, RunState.relics, _sfx)
	add_child(choice)
	var answer: Array = await choice.decided
	if answer[0]:
		RunState.wear(id, answer[1])
	gift.create_tween().tween_property(gift, "modulate:a", 0.0, 0.3)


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
	var mine_up := Vector2.UP.rotated(life_hands.mine.rotation)
	things.append([life_hands.mine.position + mine_up * 40.0, Vector2.ONE * 52.0, true])
	things.append([life_hands.mine.position + mine_up * 125.0, Vector2.ONE * 58.0, true])
	if _other_hand != null:
		var other_up := Vector2(0, -1).rotated(_other_hand.rotation)
		things.append([_other_hand.position + other_up * 40.0, Vector2.ONE * 52.0, true])
		things.append([_other_hand.position + other_up * 125.0, Vector2.ONE * 58.0, true])
	return things


# ---- habilidades agindo ----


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


# Quanto a carta gira para apontar para o monte do outro lado, sem nunca ficar de cabeça para baixo.
func _pile_angle(side: int, lane: int) -> float:
	var along := _life_spot(1 - side) - _lane_center(side, lane)
	return wrapf(along.angle() + PI / 2, -PI / 2, PI / 2)


func _turn_card(card: CardSprite, angle: float) -> void:
	if card.has_meta("turning"):
		(card.get_meta("turning") as Tween).kill()
	var turning := card.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	turning.tween_property(card, "rotation", angle, 0.2)
	card.set_meta("turning", turning)


# Este ataque fecha o último dedo de alguém e acaba o duelo?
func _ends_duel(lane: int, target: int) -> bool:
	var other := 1 - battle.active
	if battle.traps[other] != null and not battle.hold_trap:
		return false # a armadilha pode derrubar o ataque
	if other == BattleManager.PLAYER and battle.second_life:
		return false # o bilhete do Quill ainda salva
	var attacker := battle.board.get_creature(battle.active, lane)
	if target == BattleManager.DIRECT:
		return battle.life[other] <= _lands(other, battle.direct_hit(attacker.data, battle.active))
	var defender := battle.board.get_creature(other, target)
	var open := defender.position == Creature.Position.ATAQUE and not defender.face_down
	if not open and not BattleManager.pierces(attacker.data):
		return false
	return battle.life[other] <= _lands(other, battle.blows(battle.active, attacker.data, attacker.hp, defender).x - defender.hp)


# Quanto de um golpe de fato fere a mão deste lado.
func _lands(side: int, amount: int) -> int:
	return battle.shielded(amount) if side == BattleManager.PLAYER else amount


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
	Engine.time_scale = Settings.game_speed
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Musica"), _music_db)
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_SINE)


# Sair no meio da câmera lenta não pode deixar o jogo lento.
func _exit_tree() -> void:
	Pointer.glow = false
	_normal_speed()
	Engine.time_scale = 1.0 # a velocidade escolhida só vale no duelo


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
	life_hands.show()
	var left := battle.fingers(player)
	_danger.level = 0.0 if battle.is_over() or left > LOW_FINGERS else (1.0 if left == 1 else 0.55)
	_danger.period = 1.25 if left > 1 else 0.85
	if not _low_said and not battle.is_over() and left <= LOW_FINGERS:
		_low_said = true
		_react(&"monte")
	if not _busy and _teaches():
		_first_time.look(battle)
	if battle.is_over() and not _ended:
		_ended = true
		_voice.hush()
		_sfx.play(&"vitoria" if battle.winner == player else &"derrota", 0.0)
		_show_result()


func _refresh_table() -> void:
	# A carta que a Gazua vai virar, e a estátua que vai se quebrar, continuam na mesa até o efeito chegar.
	var kept := {}
	for event in _effects:
		var spot: Vector2i = event["to"]
		var node: CardSprite = _table_nodes.get(spot)
		if (event["kind"] == &"fx_revelar" or event["kind"] == &"quebra") and is_instance_valid(node) and node.get_parent() == _table_cards:
			_table_cards.remove_child(node)
			kept[spot] = node
	# A carta que o fio leva, ou que o Pião vai rodar para outra gaveta, continua onde estava até o efeito acabar.
	var hidden := {}
	for event in _effects:
		if event["kind"] == &"leva" or event["kind"] == &"fx_giro":
			hidden[event["to"]] = true
			var pulled: CardSprite = _table_nodes.get(event["from"])
			if is_instance_valid(pulled) and pulled.get_parent() == _table_cards:
				_table_cards.remove_child(pulled)
				kept[event["from"]] = pulled
	_clear(_table_cards)
	_table_nodes.clear()
	for spot in kept:
		_table_cards.add_child(kept[spot])
		_table_nodes[spot] = kept[spot]
	_preview.visible = false
	# A mesa é redesenhada várias vezes: o foco continua de onde estava.
	var now := Time.get_ticks_msec()
	# O Herdeiro só mostra quem virou quando o manto subir (fx_manto): até lá, continua como era.
	for event in _effects:
		if event["kind"] == &"fx_manto":
			_evolved.erase(event["to"])
	for spot in _evolved:
		_focusing[spot] = now
	for side in 2:
		for lane in Board.LANES:
			if battle.board.get_creature(side, lane) == null or kept.has(Vector2i(side, lane)) or hidden.has(Vector2i(side, lane)):
				continue
			var card := _redraw_card(side, lane)
			var spot := Vector2i(side, lane)
			if _focusing.has(spot):
				var done: float = (now - _focusing[spot]) / (FOCUS_TIME * 1000.0)
				if done < 1.0:
					card.focus_in(done, FOCUS_TIME)
				else:
					_focusing.erase(spot)
	# Quem está se soltando da Cova ainda aparece coberto, e o Herdeiro ainda é ele: o efeito é que muda a carta.
	for event in _effects:
		if event["kind"] == &"fx_solta" and _table_nodes.has(event["to"]):
			(_table_nodes[event["to"]] as CardSprite).set_matter(&"terra", 1.0)
		elif event["kind"] == &"fx_manto" and _table_nodes.has(event["to"]):
			(_table_nodes[event["to"]] as CardSprite).texture = _face_of(event["card"], event["amount"])
		elif event["kind"] == &"ouro" and _table_nodes.has(event["to"]):
			(_table_nodes[event["to"]] as CardSprite).set_gold(0.0)
	_evolved.clear()
	effect_player._draw_threads()
	_show_armed()
	var terrain := _shown_terrain if _vault_pending else battle.terrain
	if terrain != null:
		_make_card(_table_cards, terrain, TERRAIN_POS, -1, TERRAIN_TILT)
	_shown_terrain = terrain
	terrain_view._show_terrain_mood()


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
	var card := _make_card(_table_cards, null if creature.face_down else creature.shown(), _lane_center(side, lane),
			creature.hp, turn, DEFENSE_SCALE if defending else CARD_SCALE)
	if not creature.face_down and side == BattleManager.PLAYER: # o ataque que a Corrente de ferro soma só vale para as suas
		card.texture = _face_of(creature.shown(), creature.hp, side)
	card.set_meta("defending", defending)
	if creature.gilded:
		card.set_gold(1.0)
		card.set_meta("gilded", true)
	if creature.stuck:
		card.set_matter(&"terra", 1.0)
	# A sua carta virada continua legível para você, na lupa e no bilhete.
	if creature.face_down and side == BattleManager.PLAYER:
		card.set_meta("card", creature.data)
		card.set_meta("front", _face_of(creature.data, creature.hp))
		card.set_gem(creature.data.gem)
	elif creature.face_down and battle.relics.has(&"sinete_olho"): # a do rival aparece através do verso
		card.set_meta("card", creature.data)
		card.set_meta("front", _face_of(creature.data, creature.hp))
		card.set_meta("seen", true)
		var ghost := TextureRect.new()
		ghost.texture = card.get_meta("front")
		ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ghost.size = card.size
		ghost.modulate.a = 0.75
		ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(ghost)
	_table_nodes[spot] = card
	return card


func _refresh_hand() -> void:
	_hovered = null
	_dragged = null
	card_preview._clear_forecast()
	card_preview._aim_tip(Vector2.INF)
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
