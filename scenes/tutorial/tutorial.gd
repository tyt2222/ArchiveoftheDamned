extends "res://scenes/battle/battle.gd"

# Abertura e três desafios curtos: a mesa já vem montada (ver Lesson), e quem resolve é o jogador.
signal _clicked
signal _chosen(index: int)

enum Mode { LOCKED, PLAY, FREE }

const BUBBLE_TOP := Rect2(216, 34, 320, 62) # o mesmo canto do balão da mão nos duelos
const INTRO_SCALE := 0.36 # a mão é maior na abertura, para o tapa alcançar a mesa
const BUBBLE_INTRO := Rect2(290, 186, 700, 132)

var _mode := Mode.LOCKED
var _index := 0 # o desafio na mesa
var _passed := false # o turno do desafio foi encerrado
var _goal: Label # o objetivo do desafio, sempre à vista
var _wanted_card := &""
var _wanted_target := -1
var _wanted_action := ""
var _waiting_click := false
var _line := 0 # conta as falas, para um fim automático não atingir a seguinte
var _cover := ColorRect.new() # o escuro dos olhos fechados
var _bubble: HandVoice
var _choices: VBoxContainer
var _spot := Spotlight.new()
var _nudge_id := 0 # qual instrução a dica de ociosidade está vigiando


func _ready() -> void:
	RunState.quill = false # aqui ele ainda vai entregar a carta
	super()
	_busy = true
	_hand_scripted = true
	_actions.visible = false
	_enemy_info.visible = false # ele só diz o nome no fim
	_history.visible = false
	_enemy_hand.position = Vector2(560, -200)
	_enemy_hand.rotation = 0.0
	_enemy_hand.z_index = 6
	_candles.movable = false
	_build_overlay()
	_refresh()
	_begin()


# No navegador o jogo abre direto aqui: antes, o aviso de que é só uma amostra (e a escolha da língua).
func _begin() -> void:
	if OS.has_feature("web") and not DemoNote.seen:
		await get_tree().process_frame # a cena ainda está montando os filhos no primeiro quadro
		var before := TranslationServer.get_locale()
		await DemoNote.show_over(get_tree(), DemoNote.START, true)
		if TranslationServer.get_locale() != before: # as cartas já foram escritas na língua anterior: monta a mesa de novo
			Transition.to(scene_file_path)
			return
	_run()


func _hand_profile() -> HandProfile:
	return load("res://data/hands/quill.tres")


func _setup_battle() -> void:
	enemy = EnemyData.new()
	enemy.title = "Quill"
	Lesson.deal(battle, 0)


func _build_overlay() -> void:
	_spot.z_index = 4
	add_child(_spot)
	_preview.z_index = 6

	# A mesa vazia, com a mesma luz da luta, que começa no escuro.
	for item in _board_items():
		item.visible = false
	_cover.color = Color.BLACK
	_cover.position = Vector2(-24, -24)
	_cover.size = Vector2(1328, 768)
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.z_index = 5
	add_child(_cover)

	_bubble = HandVoice.new()
	_bubble.sticky = true
	_bubble.area = BUBBLE_TOP
	_bubble.get_theme_stylebox("panel").content_margin_top = 16 # o texto fica abaixo da etiqueta do nome
	_bubble.text_width = 266.0
	_bubble.voice = Murmur.TUTORIAL # sempre a voz grave
	_bubble.z_index = 7
	add_child(_bubble)

	_goal = _add_tag(Vector2(547, 14), Vector2(310, 42), 18)
	_goal.z_index = 7
	_goal.visible = false

	_choices = VBoxContainer.new()
	_choices.position = Vector2(490, 520)
	_choices.custom_minimum_size.x = 300
	_choices.add_theme_constant_override("separation", 16)
	_choices.z_index = 7
	add_child(_choices)


# ---- roteiro ----


func _run() -> void:
	await _wake_up()
	await _slap()
	await _say("Ei. Ei! Acorda.", BUBBLE_INTRO)
	await _say("Pronto, os olhos abriram.\nJá é um começo.", BUBBLE_INTRO)
	var asked := await _choose(["Quem é você?", "Onde eu estou?"])
	var answers := ["Quem sou eu? Isso fica para depois.\nAntes me diga: você lembra o seu nome?",
			"No Arquivo, numa mesa, comigo.\nE você, lembra como chegou aqui?"]
	await _say(answers[asked], BUBBLE_INTRO)
	var felt := await _choose(["Não lembro de nada.", "Quero ir embora."])
	var replies := ["Ninguém lembra, quando acorda aqui.\nAs cartas ajudam. Você vai ver.",
			"Daqui só se sai ganhando.\nE você ainda nem sabe jogar."]
	await _say(replies[felt], BUBBLE_INTRO)
	await _say("Quer respostas? Então jogue comigo.", BUBBLE_INTRO, 1.6)
	await _reveal_board()
	await _first()
	await _second()
	await _third()
	await _farewell()


func _wake_up() -> void:
	await _wait(0.6)
	var blink := create_tween()
	# Os olhos abrem e fecham até a mesa entrar em foco.
	for light in [0.45, 0.05, 0.75, 0.2, 1.0]:
		blink.tween_property(_cover, "color:a", 1.0 - light, 0.35)
	await blink.finished
	await _wait(0.3)


func _slap() -> void:
	var rest_scale := Vector2.ONE * INTRO_SCALE
	var raise := create_tween().set_parallel()
	raise.tween_property(_enemy_hand, "height", 2.6, 0.45)
	raise.tween_property(_enemy_hand, "position", Vector2(560, 230), 0.45)
	raise.tween_property(_enemy_hand, "scale", rest_scale * 1.12, 0.45)
	await raise.finished
	await _wait(0.2)
	var hit := create_tween().set_parallel()
	hit.tween_property(_enemy_hand, "position", Vector2(560, 480), 0.1).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	hit.tween_property(_enemy_hand, "scale", rest_scale, 0.1)
	hit.tween_property(_enemy_hand, "height", 0.1, 0.1)
	await hit.finished
	_sfx.play(&"tapa", 0.0)
	if Settings.shake:
		var shake := create_tween()
		for offset in [Vector2(0, 18), Vector2(-9, -11), Vector2(7, 7), Vector2(-4, -3), Vector2.ZERO]:
			shake.tween_property(self, "position", offset, 0.05)
		await shake.finished
	await _wait(0.4)


# O que está sobre a mesa e só aparece quando o jogo começa.
func _board_items() -> Array:
	# Os espaços de armar e de usar magia só aparecem quando se arrasta uma carta que os usa.
	var hidden: Array = [_slots[ARM_TARGET], _slots[CAST_TARGET]]
	var items: Array = get_children().filter(func(node: Node) -> bool: return (node is SlotView and not hidden.has(node)) or node is DeckPile)
	items.append_array([_table_cards, _hand, _candles, life_hands.mine])
	items.append_array(life_hands.marks)
	return items


# A mão se recolhe para o canto e o tabuleiro aparece.
func _reveal_board() -> void:
	_bubble.visible = false
	var back := create_tween().set_parallel()
	back.tween_property(_enemy_hand, "position", ENEMY_REST, 0.6).set_trans(Tween.TRANS_SINE)
	back.tween_property(_enemy_hand, "rotation", HAND_ANGLE, 0.6)
	back.tween_property(_enemy_hand, "height", 1.0, 0.6)
	back.tween_property(_enemy_hand, "scale", Vector2.ONE * HAND_ART_SCALE, 0.6)
	await back.finished
	_hand_scripted = false
	_cover.visible = false
	var fade := create_tween().set_parallel()
	for item in _board_items():
		item.visible = true
		item.modulate.a = 0.0
		fade.tween_property(item, "modulate:a", 1.0, 0.9)
	await fade.finished
	_enemy_hand.z_index = 5 # a mão que ensina fica sempre iluminada
	_actions.visible = true


# ---- os desafios ----


# Atacar: a carta, o dano que sobra e o golpe na mão.
func _first() -> void:
	_open_table(0, "Feche a mão do rival")
	_spot.focus([_hand_area(BattleManager.PLAYER), _hand_area(BattleManager.ENEMY)])
	await _say("A vida é a mão. Com os cinco dedos fechados, acabou.")
	_spot.focus([_lane_area(BattleManager.PLAYER, 0)])
	await _say("A pena é o ataque da carta. O lacre vermelho é a vida.")
	await _play_step("Arraste a Mariposa até a mesa e ponha em ataque.", &"moth", 1, "ataque")
	_instruct("Agora ataque: segure uma carta sua e arraste até a minha.", "Dica: segure o botão sobre a sua carta e solte em cima da carta do rival.")
	_spot.focus([_lane_area(BattleManager.PLAYER, 0), _lane_area(BattleManager.PLAYER, 1), _lane_area(BattleManager.ENEMY, 1)])
	_unlock()
	await progressed
	_lock()
	_spot.focus([_hand_area(BattleManager.ENEMY)])
	await _say("O dano que sobrou feriu a minha mão.")
	_instruct("Sem cartas na minha mesa, ataque direto a minha mão.", "Dica: arraste a outra carta até a mão do rival.")
	_spot.focus([_lane_area(BattleManager.PLAYER, 0), _lane_area(BattleManager.PLAYER, 1), _hand_area(BattleManager.ENEMY)])
	_unlock()
	while not battle.is_over():
		await progressed
	_lock()
	await _say("Assim mesmo. Agora eu ataco.", BUBBLE_TOP, 1.2)


# Defender: a vela que falta e a carta de costas.
func _second() -> void:
	_open_table(1, "Sobreviva a este turno")
	await _say("São dois ataques, e você só tem um dedo aberto.")
	_spot.focus([_area(_candles).grow(10), _area(_slots[DISCARD_TARGET]).grow(6)])
	await _say("Jogar cartas gasta velas. Falta uma? Descarte a carta cinza.")
	await _solve("Proteja a sua mão e encerre o turno.",
			["O dano passou e fechou a sua mão. De novo."],
			"Dica: descarte a carta cinza e jogue o Chorão de costas.")
	await _say("De costas, a carta segura todo o dano. Aprendeu rápido.", BUBBLE_TOP, 1.6)


# Juntar tudo, sem ajuda.
func _third() -> void:
	_open_table(2, "Vença neste turno")
	await _say("Última. Minha carta está em defesa: dela, o dano não passa.")
	await _solve("Você tem um turno. Feche a minha mão.",
			["Quase. Pense em quem ataca primeiro.", "Ainda não. De novo."],
			"Dica: descarte a carta cinza, jogue a Ferrugem e ataque com ela primeiro.")
	await _say("Nada mau para quem nem lembra o próprio nome.", BUBBLE_TOP, 1.6)
	await _say("Mais uma coisa: não enrole. Depois do turno 15,\no cansaço tira 1 de vida das duas mãos a cada turno.", BUBBLE_TOP, 2.4)


# Repete o desafio até dar certo. Da segunda falha em diante, a dica fica no balão.
func _solve(order: String, slips: Array, hint: String) -> void:
	var tries := 0
	while true:
		_spot.clear()
		_instruct(order if tries < 2 else hint, hint, 45.0)
		_unlock()
		var result := 0
		while result == 0:
			await progressed
			result = Lesson.verdict(battle, _index, _passed)
		_lock()
		if result > 0:
			return
		await _wait(0.5)
		await _say(slips[mini(tries, slips.size() - 1)], BUBBLE_TOP, 1.4)
		tries += 1
		_open_table(_index, _goal.text)


# Monta (ou remonta) a mesa do desafio.
func _open_table(index: int, goal: String) -> void:
	_index = index
	_passed = false
	_ended = index < 2 # a fanfarra só toca na última vitória
	_low_said = true
	_effects.clear()
	_evolved.clear()
	_held_draws = 0
	Lesson.deal(battle, index)
	life_hands.start()
	_goal.text = goal
	_goal.visible = true
	_sfx.play(&"comprar")
	_candles.new_turn(battle.essence[BattleManager.PLAYER])
	_refresh()


func _unlock() -> void:
	_mode = Mode.FREE
	_busy = false
	_refresh()


func _lock() -> void:
	_nudge_id += 1
	_spot.clear()
	_mode = Mode.LOCKED
	_busy = true
	_refresh()


# A cena final: o Quill limpa a mesa, entrega a carta, se apresenta e explica o trabalho.
func _farewell() -> void:
	await _say("Acabou. Aqui, quem perde é varrido da mesa.\nMas você ainda não. Tome isto.", BUBBLE_INTRO, 1.8)
	await _sweep()
	await _give_card()
	await _explain_job()
	_leave()


# A mão atravessa a mesa empurrando tudo como objetos: o que está no caminho sai rolando.
func _sweep() -> void:
	_goal.visible = false
	_bubble.visible = false
	life_hands.reopen()
	for row: Control in life_hands.marks:
		row.visible = false
	life_hands.leave(BattleManager.PLAYER)
	_enemy_hand.z_index = 6
	_hand_scripted = true
	_candles.movable = false
	var debris := Control.new()
	debris.mouse_filter = Control.MOUSE_FILTER_IGNORE
	debris.z_index = 3
	add_child(debris)
	var top: Array = []
	var bottom: Array = []
	for item: Control in _sweepables():
		item.reparent(debris, true)
		var center := item.global_position.y + item.size.y * item.get_global_transform().get_scale().y / 2
		(top if center < 345.0 else bottom).append(item)
	var rest_scale := Vector2.ONE * INTRO_SCALE
	var lift := create_tween().set_parallel()
	lift.tween_property(_enemy_hand, "rotation", 0.0, 0.5)
	lift.tween_property(_enemy_hand, "height", 2.0, 0.5)
	lift.tween_property(_enemy_hand, "position", Vector2(-150, 250), 0.5)
	lift.tween_property(_enemy_hand, "scale", rest_scale, 0.5)
	await lift.finished
	await _wait(0.2)
	await _push(top, -150.0, 1560.0, 1.0)
	_enemy_hand.position.y = 520.0 # fora da tela, a mão desce para a segunda passada
	await _wait(0.25)
	await _push(bottom, 1560.0, -170.0, -1.0)
	_enemy_hand.position = Vector2(860, -420)
	debris.queue_free()
	await _wait(0.5)


func _sweepables() -> Array:
	var items: Array = []
	for child in get_children():
		if child is SlotView or child is DeckPile:
			items.append(child)
	items.append_array(_table_cards.get_children())
	items.append_array(_hand.get_children())
	items.append(_candles)
	items.append(_actions)
	return items.filter(func(node: Control) -> bool: return node.visible)


# Uma passada da mão de `from` a `to`: cada objeto que ela alcança é empurrado e gira.
func _push(items: Array, from: float, to: float, direction: float) -> void:
	_sfx.play(&"passar", 0.0)
	var spin := {}
	var lag := {}
	for item in items:
		spin[item] = randf_range(-1.1, 1.1)
		lag[item] = randf_range(0.0, 46.0)
	_enemy_hand.height = 0.25
	var step := func(x: float) -> void:
		_enemy_hand.position.x = x
		var dt := get_process_delta_time()
		for item: Control in items:
			var width: float = item.size.x * item.get_global_transform().get_scale().x
			var at := item.global_position
			var edge: float = x + (34.0 + lag[item]) * direction
			var hit: bool = at.x < edge if direction > 0.0 else at.x + width > edge
			if hit:
				var goal: float = edge if direction > 0.0 else edge - width
				item.global_position.x = lerpf(at.x, goal, 0.55)
				item.rotation += spin[item] * dt * 2.0
				item.global_position.y += spin[item] * dt * 26.0
	var drag := create_tween()
	drag.tween_method(step, from, to, 1.5).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	await drag.finished


# A mão volta com um bilhete, solta na mesa e se apresenta.
func _give_card() -> void:
	_enemy_hand.position = Vector2(860, -420)
	_enemy_hand.scale = Vector2.ONE * INTRO_SCALE
	_enemy_hand.rotation = 0.0
	_enemy_hand.gripping = true
	var card := QuillCard.new()
	card.z_index = 5 # abaixo da mão: os dedos cobrem a ponta do bilhete
	card.rotation = -0.06
	add_child(card)
	var carry := func(y: float) -> void:
		_enemy_hand.position.y = y
		card.position = _enemy_hand.position + Vector2(-QuillCard.CARD_SIZE.x / 2, -34)
	carry.call(-420.0)
	var down := create_tween().set_parallel()
	down.tween_method(carry, -420.0, 470.0, 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	down.tween_property(_enemy_hand, "height", 0.4, 1.0)
	await down.finished
	await _wait(0.2)
	_enemy_hand.gripping = false
	_sfx.play(&"baixar", 0.0)
	await _wait(0.4)
	var away := create_tween().set_parallel()
	away.tween_property(_enemy_hand, "position", Vector2(560, 480), 0.9).set_trans(Tween.TRANS_SINE)
	away.tween_property(_enemy_hand, "height", 1.0, 0.9)
	await away.finished
	card.z_index = 1
	RunState.quill = true
	_quill = card
	card.moved.connect(func(pos: Vector2, angle: float) -> void:
		RunState.quill_pos = pos
		RunState.quill_turn = angle)
	_bubble.speaker = "Quill"
	_bubble.visible = true
	var area := BUBBLE_INTRO
	await _say("Me chamam Quill. Este bilhete é meu: fique com ele.\nSe ele ainda estiver com você no fim, vamos nos encontrar.", area)
	var settle := create_tween().set_parallel()
	settle.tween_property(card, "position", RunState.quill_pos, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	settle.tween_property(card, "rotation", RunState.quill_turn, 0.8)
	_sfx.play(&"passar", 0.0)
	await settle.finished


func _explain_job() -> void:
	var area := BUBBLE_INTRO
	await _say("Agora escute. Isto é o Arquivo.\nTudo o que alguém esquece vem parar aqui.", area)
	await _say("Cada rival é alguém que foi esquecido. Vença todos,\ne eles serão lembrados de novo. Esse é o seu trabalho.", area)
	if not OS.has_feature("web"): # lá não há livro
		await _say("Escrevi um livro para você. Ele explica as cartas\ne quem são os rivais. Não precisa agradecer.", area)
	await _say("Siga o mapa. Alguém lá embaixo espera por você.\nTalvez seja você mesmo.", area)


# De volta ao menu, onde o livro acaba de chegar. O save, ainda sem run, é o que diz que o tutorial já foi jogado.
func _leave() -> void:
	if OS.has_feature("web"): # lá não há menu nem jogo inteiro: lembra o download e recomeça
		await DemoNote.show_over(get_tree(), DemoNote.END)
		Transition.to(scene_file_path)
		return
	if not RunState.has_save():
		RunState.save_run()
	Transition.to("res://scenes/menu/menu.tscn")


# ---- passos ----


# `linger` > 0: depois de escrita, a fala some sozinha após esse tempo (ou antes, se clicar).
func _say(text: String, area := BUBBLE_TOP, linger := 0.0) -> void:
	_place(area)
	_bubble.say(text)
	_bubble.waiting = true
	_waiting_click = true
	_line += 1
	if linger > 0.0:
		_dismiss_later(_line, maxf(linger, _reading_time(text)))
	await _clicked
	_bubble.waiting = false


# Como nos duelos, o balão fica no canto da mão. Só a abertura, com a mão grande no meio da mesa, usa o largo.
func _place(area: Rect2) -> void:
	_bubble.big = area == BUBBLE_INTRO
	_bubble.tail_left = not _bubble.big
	_bubble.position = area.position
	_bubble.custom_minimum_size = area.size
	_bubble.size = area.size


# Quanto o balão fica depois de escrito, para dar tempo de ler: cresce com o tamanho do texto.
func _reading_time(text: String) -> float:
	return clampf(0.8 + Idioma.t(text).length() / 18.0, 1.6, 7.0)


func _dismiss_later(line: int, seconds: float) -> void:
	while _bubble.is_typing():
		await get_tree().process_frame
		if line != _line:
			return
	await _wait(seconds)
	if line == _line and _waiting_click:
		_waiting_click = false
		_clicked.emit()


func _instruct(text: String, hint := "", patience := 12.0) -> void:
	_place(BUBBLE_TOP)
	_bubble.say(text)
	_nudge_id += 1
	if not hint.is_empty():
		_nudge(_nudge_id, hint, patience)


# Quem fica parado diante da instrução ganha uma dica mais detalhada, sem perder a voz.
func _nudge(id: int, hint: String, patience: float) -> void:
	await _wait(patience)
	if id == _nudge_id:
		_bubble.say(hint)


func _choose(options: Array) -> int:
	for i in options.size():
		var button := PaperButton.new(options[i])
		button.custom_minimum_size.y = 48
		button.pressed.connect(func() -> void: _chosen.emit(i))
		_choices.add_child(button)
	var index: int = await _chosen
	_sfx.play(&"carimbo")
	_clear(_choices)
	return index


func _play_step(text: String, card_id: StringName, target: int, action := "") -> void:
	_instruct(text, "Dica: segure a carta acesa, arraste até o lugar iluminado e solte.")
	_mode = Mode.PLAY
	_wanted_card = card_id
	_wanted_target = target
	_wanted_action = action
	_busy = false
	_refresh()
	rival_hand.point_at(_slots[target].position + _slots[target].size / 2)
	# Aceso: a carta pedida e o lugar para onde ela vai.
	_spot.focus(_card_areas(card_id) + [_area(_slots[target]).grow(6)])
	await progressed
	rival_hand.stop_pointing()
	_lock()


# ---- áreas para o foco de luz ----


func _area(node: Control) -> Rect2:
	return node.get_transform() * Rect2(Vector2.ZERO, node.size)


func _hand_area(side: int) -> Rect2:
	return Rect2(1020, 390, 230, 240) if side == BattleManager.PLAYER else Rect2(20, 100, 220, 250)


func _lane_area(side: int, lane: int) -> Rect2:
	return Rect2(_lane_center(side, lane) - CARD_SIZE / 2, CARD_SIZE).grow(10)


func _card_areas(card_id: StringName) -> Array:
	var areas: Array = []
	var cards: Array = battle.hands[BattleManager.PLAYER]
	for i in _hand.get_child_count():
		if cards[i].id == card_id:
			areas.append(_area(_hand.get_child(i)).grow_individual(0, 24, 0, 4))
	return areas


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


func _input(event: InputEvent) -> void:
	if not _waiting_click:
		return
	var key: bool = event is InputEventKey and event.pressed and not event.echo and (event.is_action(&"ui_accept") or event.keycode == KEY_SPACE)
	if not key:
		if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			return
		# Deixa o lacre de ajustes funcionar.
		if Settings.over_seal(event.position):
			return
	if _choices.get_child_count() > 0:
		return
	get_viewport().set_input_as_handled()
	if _bubble.is_typing():
		_bubble.finish()
		return
	_waiting_click = false
	_clicked.emit()


# ---- o que o duelo permite ----


# Na cena do tapa a mesa está escondida: nada de carta acesa nem lupa sob o mouse.
func _can_look() -> bool:
	return not _cover.visible


func _is_allowed(hand_index: int, target: int) -> bool:
	if _mode == Mode.FREE:
		return true
	if _mode != Mode.PLAY or target != _wanted_target:
		return false
	return battle.hands[BattleManager.PLAYER][hand_index].id == _wanted_card


func _is_action_allowed(_lane: int, action: String) -> bool:
	return _mode == Mode.FREE or (_mode == Mode.PLAY and action == _wanted_action)


func _is_attack_allowed(_lane: int, _target: int) -> bool:
	return _mode == Mode.FREE


# O tutorial tem as próprias falas de vitória e derrota.
func _show_result() -> void:
	pass


# No tutorial só o roteiro fala.
func _react(_kind: StringName) -> void:
	pass


# Aqui quem explica é o Quill.
func _relics() -> Array:
	return []


func _teaches() -> bool:
	return false


# Nem se troca dedo por vela: cada mesa tem uma saída só.
func _can_offer() -> bool:
	return false


# Nos desafios não se compra carta.
func _can_click_pile() -> bool:
	return false


# O primeiro desafio se resolve sem encerrar o turno.
func _can_end_turn() -> bool:
	return _mode == Mode.FREE and _index > 0


# No último desafio, encerrar o turno é desistir: a mesa volta ao começo.
func _on_end_turn() -> void:
	if _busy or not _can_end_turn():
		return
	_passed = true
	if _index == 2:
		_sfx.play(&"carimbo")
		progressed.emit()
		return
	await super()


# Cartas que não servem no passo atual ficam apagadas.
func _refresh() -> void:
	super()
	if _mode == Mode.FREE:
		return
	var cards: Array = battle.hands[BattleManager.PLAYER]
	for i in _hand.get_child_count():
		var wanted: bool = _mode == Mode.PLAY and cards[i].id == _wanted_card
		_hand.get_child(i).modulate = Color.WHITE if wanted else Color(0.42, 0.42, 0.42)


# O Quill não joga cartas nos desafios: só ataca.
func _enemy_draw(_most := 99) -> void:
	_held_draws = 0


func _play_enemy_turn() -> void:
	pass


func _next_enemy_attack() -> Array:
	return Lesson.next_blow(battle)
