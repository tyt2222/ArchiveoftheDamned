extends "res://scenes/battle/battle.gd"

# Abertura e duelo guiado. A mão misteriosa libera uma ação por vez.
signal _clicked
signal _chosen(index: int)

enum Mode { LOCKED, PLAY, END_TURN, FREE, DRAW, ACT }

const CARDS := "res://data/cards/%s.tres"
# Ordem em que as cartas saem do monte; o resto é Lacuna.
const PLAYER_DRAWS := ["wick", "husk", "slump", "husk", "husk", "maw", "jardim", "creak", "rust"]
# Nos turnos do roteiro só o Lurk joga; as outras cartas ficam na mão para o duelo livre, que precisa de um rival de verdade.
const ENEMY_DRAWS := ["lurk", "knot", "moth", "chime", "wick", "lurk", "knot", "moth", "wick", "chime"]
const PLAYER_CARDS := 20
const ENEMY_CARDS := 18
# O que a mão faz em cada turno dela antes de o jogo ficar livre.
# "plays": [carta, gaveta]; "attacks": [gaveta, alvo].
const ENEMY_SCRIPT := [{"plays": [["lurk", 1]], "attacks": []}, {"plays": [], "attacks": [[1, 1]]}]
const BUBBLE_TOP := Rect2(220, 38, 840, 72)
const INTRO_SCALE := 0.36 # a mão é maior na abertura, para o tapa alcançar a mesa
const BUBBLE_INTRO := Rect2(290, 186, 700, 132)

var _mode := Mode.LOCKED
var _wanted_card := &""
var _wanted_target := -1
var _wanted_lane := -1
var _wanted_action := ""
var _enemy_queue: Array = [] # ataques que o roteiro ainda vai fazer
var _enemy_turns := 0
var _waiting_click := false
var _line := 0 # conta as falas, para um fim automático não atingir a seguinte
var _draws_taught := 0
var _cover := ColorRect.new() # o escuro dos olhos fechados
var _bubble: SpeechBubble
var _choices: VBoxContainer
var _spot := Spotlight.new()
var _skip: HoldButton
var _nudge_id := 0 # qual instrução a dica de ociosidade está vigiando
var _tip_id := 0 # qual dica do duelo está na tela
var _coach_seen := {} # situação -> verificações seguidas em que ela valeu; -1 depois de dita


func _ready() -> void:
	RunState.quill = false # aqui ele ainda vai entregar a carta
	super()
	_busy = true
	_hand_scripted = true
	_actions.visible = false
	_enemy_hand.position = Vector2(560, -200)
	_enemy_hand.rotation = 0.0
	_enemy_hand.z_index = 6
	_candles.movable = false
	_build_overlay()
	_refresh()
	_run()


func _hand_profile() -> HandProfile:
	return load("res://data/hands/quill.tres")


func _setup_battle() -> void:
	enemy = EnemyData.new()
	enemy.title = "Quill"
	battle.start(_stacked(PLAYER_DRAWS, PLAYER_CARDS), _stacked(ENEMY_DRAWS, ENEMY_CARDS), false)


# O topo do monte é o fim da lista.
func _stacked(draws: Array, total: int) -> Array:
	var cards: Array = []
	for i in total:
		cards.append(load(CARDS % (draws[i] if i < draws.size() else "husk")))
	cards.reverse()
	return cards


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

	_bubble = SpeechBubble.new()
	_bubble.voice = Murmur.TUTORIAL # sempre a voz grave
	_bubble.z_index = 7
	add_child(_bubble)

	_choices = VBoxContainer.new()
	_choices.position = Vector2(490, 520)
	_choices.custom_minimum_size.x = 300
	_choices.add_theme_constant_override("separation", 16)
	_choices.z_index = 7
	add_child(_choices)

	_skip = HoldButton.new("Pular tutorial", UiStyle.PAPER, UiStyle.INK, 18)
	_skip.position = Vector2(1030, 588)
	_skip.custom_minimum_size.x = 236
	_skip.z_index = 7
	_skip.held.connect(_skip_lesson)
	_skip.visible = false # só aparece com a mesa à vista, depois da abertura
	add_child(_skip)


# ---- roteiro ----


func _run() -> void:
	if RunState.tutorial_skipped:
		RunState.tutorial_skipped = false
		_cover.visible = false
		await _reveal_board()
		await _say("Mesa limpa. É assim que tudo termina aqui:\nalguém passa a mão. Mas você ainda não. Tome.", BUBBLE_INTRO, 1.8)
		await _farewell()
		return
	if RunState.tutorial_retry:
		RunState.tutorial_retry = false
		_cover.visible = false
		_enemy_turns = ENEMY_SCRIPT.size() # sem roteiro: o rival joga por conta própria
		await _reveal_board()
		_skip.visible = true
		await _say("Outra vez, sem roteiro. Você já sabe o suficiente.", BUBBLE_TOP, 1.5)
		await _free_duel()
		return
	await _wake_up()
	await _slap()
	await _say("Ei. Ei! Acorda.", BUBBLE_INTRO)
	var asked := await _choose(["O que aconteceu?", "Onde eu estou?"])
	var answers := ["O que aconteceu? Engraçado.\nEra você quem devia saber.", "Onde? Numa mesa. Comigo.\nPor enquanto, isso basta."]
	await _say(answers[asked], BUBBLE_INTRO)
	await _say("Quer respostas? Então jogue comigo.", BUBBLE_INTRO, 1.6)
	await _reveal_board()
	_skip.visible = true
	await _lesson()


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
	var items: Array = get_children().filter(func(node: Node) -> bool: return node is SlotView or node is DeckPile)
	items.append_array([_table_cards, _hand, _candles, _enemy_info])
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


func _lesson() -> void:
	_spot.focus([_pile_area(BattleManager.PLAYER), _pile_area(BattleManager.ENEMY)])
	await _say("Uma regra só: esvazie o monte de quem está na sua frente antes que ele esvazie o seu.")
	point_at(Vector2(PILE_X, PILE_Y[0]))
	_spot.focus([_pile_area(BattleManager.PLAYER)])
	await _say("Esse monte é tudo o que você ainda lembra.")
	await _say("Golpe que chega nele apaga cartas. Se o monte acabar, você acaba.")
	point_at(_candles.position + _candles.size / 2)
	_spot.focus([_area(_candles).grow(10)])
	await _say("Suas velas pagam as cartas. Acende uma por turno, e só há duas.")
	stop_pointing()

	await _play_step("Primeiro, o Wick. Arraste-o para a Gaveta I e deixe em ataque.", &"wick", 0, "ataque", _teach_card)
	await _say("Todo turno segue a mesma ordem: puxar, baixar, atacar e encerrar.")
	await _end_step("Quem acabou de chegar ainda não ataca. Encerre o turno.")

	point_at(_lane_center(BattleManager.ENEMY, 1))
	_spot.focus([_lane_area(BattleManager.ENEMY, 1)])
	await _say("Essa é minha. No seu turno, é você quem escolhe em quem bater.")
	stop_pointing()
	_spot.focus(_card_areas(&"husk"))
	await _say("Husk é um buraco na sua cabeça. Até um buraco serve de pavio.")
	point_at(_slots[DISCARD_TARGET].position + _slots[DISCARD_TARGET].size / 2)
	_spot.focus([_area(_slots[DISCARD_TARGET]).grow(6)])
	await _say("Arquivar é a pilha do descarte. Cada carta jogada ali acende uma vela, até o limite de duas.")
	stop_pointing()
	_spot.clear()
	await _play_step("Arraste um Husk até Arquivar e acenda mais uma vela.", &"husk", DISCARD_TARGET)
	await _play_step("Agora o Slump na Gaveta II. Mas baixe virado: eu não vou saber o que é.", &"slump", 1, "virada")
	await _end_step("Encerre o turno. Quero ver se eu caio nessa.")

	_spot.focus([_lane_area(BattleManager.PLAYER, 1)])
	await _say("Atacada, a carta vira. Em defesa ela não revida, mas nada passa para o seu monte.")
	await _say("Habilidades de entrada disparam quando a carta vira. Você também pode virá-la no seu turno.")
	point_at(_slots[TERRAIN_TARGET].position + _slots[TERRAIN_TARGET].size / 2)
	_spot.focus([_area(_slots[TERRAIN_TARGET]).grow(6)])
	await _say("Ali fica o terreno: só cabe um, vale para os dois lados e dura até alguém baixar outro por cima.")
	stop_pointing()
	_spot.clear()
	await _play_step("Baixe o Jardim no terreno. A cada turno ele cura 2 das cartas de quem vai jogar.", &"jardim", TERRAIN_TARGET)
	await _act_step("Clique no Slump e aperte Virar para pô-lo em ataque.", 1, "posicao")
	await _act_step("Agora segure o Wick e arraste até o meu Lurk.", 0, "atacar", 1)
	await _say("Em ataque, os dois se ferem. Se o golpe derruba a carta e ainda sobra dano, a sobra apaga cartas do monte de quem a perdeu.")
	await _say("E repare: a minha mesa ficou vazia.")
	await _act_step("Sem ninguém na frente, o golpe vai no monte. Arraste o Slump até o meu.", 1, "atacar", BattleManager.DIRECT)
	await _say("Resistir 2 turnos ou derrubar alguém deixa a lembrança mais nítida: ela evolui e fica mais forte.")
	_spot.focus([_pile_area(BattleManager.ENEMY)])
	await _say("Resumindo: puxe, baixe, ataque e encerre o turno. Agora é com você.")
	await _say("Lá fora é mais difícil: cada rival tem uma regra própria, e você ganha cartas novas, terrenos e pedras. Leia tudo o que aparecer.")
	await _say("Chega de aula. Esvazie o meu monte, se conseguir. Dessa vez eu jogo de verdade.", BUBBLE_TOP, 1.4)
	await _free_duel()


# O duelo sem roteiro. Enquanto ele dura, uma dica curta por situação, dita uma vez só.
func _free_duel() -> void:
	_bubble.visible = false # o balão não fica na frente
	_spot.clear()
	_enemy_hand.z_index = 1
	_mode = Mode.FREE
	_candles.movable = true
	_busy = false
	_refresh()
	_coach_loop()
	while not battle.is_over():
		await progressed
	await _finish()


func _coach_loop() -> void:
	while not battle.is_over() and _mode == Mode.FREE:
		await _wait(1.4)
		if battle.is_over() or _busy or battle.active != BattleManager.PLAYER or battle.phase == BattleManager.Phase.FIM:
			continue
		var tip := _coach_tip()
		if not tip.is_empty():
			_whisper(tip[1])


# A primeira situação que valeu por duas verificações seguidas (cerca de 3 s parado) vira dica.
func _coach_tip() -> Array:
	var me := BattleManager.PLAYER
	var hand: Array = battle.hands[me]
	var can_place := false
	for i in hand.size():
		for lane in Board.LANES:
			if battle.can_play(me, i, lane):
				can_place = true
	var can_hit := false
	for lane in Board.LANES:
		if not battle.attack_targets(lane).is_empty():
			can_hit = true
	var enemy_face_down := false
	for lane in Board.LANES:
		var other := battle.board.get_creature(BattleManager.ENEMY, lane)
		if other != null and other.face_down:
			enemy_face_down = true
	var has_husk := hand.any(func(card: CardData) -> bool: return card.is_gap)
	var situations := [
		["puxar", battle.can_draw(me), "Seu turno começa puxando uma carta: clique no seu monte."],
		["velas", battle.essence[me] > 0 and can_place, "Você tem velas sobrando. Baixe uma carta numa gaveta livre, ou arquive um Husk para ganhar outra vela."],
		["atacar", can_hit, "Sua carta pode atacar: segure-a e arraste até uma carta do rival. Em ataque os dois se ferem, então compare ataque e vida antes."],
		["virada", enemy_face_down, "Uma carta virada do rival: ninguém sabe o que é. Atacá-la a revela, e ela apanha como se estivesse em defesa."],
		["cheia", hand.size() >= BattleManager.MAX_HAND and has_husk, "Mão cheia. Arquive um Husk para abrir espaço e ainda acender uma vela."],
		["monte", battle.decks[me].size() <= 6, "Seu monte está acabando. Ponha cartas em defesa e derrube quem ataca antes que ele chegue ao fim."],
		["fim", not can_place and not can_hit and not battle.can_draw(me), "Sem mais jogadas? Aperte Encerrar turno, embaixo à direita."],
	]
	for situation: Array in situations:
		var id: String = situation[0]
		if _coach_seen.get(id, 0) < 0:
			continue
		if not situation[1]:
			if _coach_seen.get(id, 0) > 0:
				_coach_seen[id] = 0
			continue
		_coach_seen[id] = _coach_seen.get(id, 0) + 1
		if _coach_seen[id] >= 2:
			_coach_seen[id] = -1
			return [id, situation[2]]
	return []


func _whisper(text: String) -> void:
	_tip_id += 1
	var id := _tip_id
	_bubble.position = BUBBLE_TOP.position
	_bubble.size = BUBBLE_TOP.size
	_bubble.waiting = false
	_bubble.say(text)
	await _wait(7.0)
	if id == _tip_id and _mode == Mode.FREE and not battle.is_over():
		_bubble.visible = false


func _finish() -> void:
	if battle.winner == BattleManager.PLAYER:
		await _say("Nada mau para quem nem lembra o próprio nome.", BUBBLE_TOP, 1.6)
		await _say("Mesa limpa. É assim que tudo termina aqui:\nalguém passa a mão. Mas você ainda não. Tome.", BUBBLE_INTRO, 1.8)
		await _farewell()
	else:
		await _say("Pronto, esqueceu tudo. Respire. Vamos de novo, só o duelo.", BUBBLE_TOP, 1.8)
		RunState.tutorial_retry = true
		Transition.reload()


# Pular poupa a lição, não a despedida. Recarregar derruba a lição que estava no meio.
func _skip_lesson() -> void:
	RunState.tutorial_skipped = true
	Transition.reload()


# A cena final: o Quill limpa a mesa, entrega a carta, se apresenta e explica o trabalho.
func _farewell() -> void:
	await _sweep()
	await _give_card()
	await _explain_job()
	_go_to_duel()


# A mão atravessa a mesa empurrando tudo como objetos: o que está no caminho sai rolando.
func _sweep() -> void:
	_skip.visible = false
	_bubble.visible = false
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


# A mão volta com uma carta, solta na mesa e se apresenta.
func _give_card() -> void:
	_enemy_hand.position = Vector2(860, -420)
	_enemy_hand.scale = Vector2.ONE * INTRO_SCALE
	_enemy_hand.rotation = 0.0
	_enemy_hand.gripping = true
	var card := QuillCard.new()
	card.z_index = 5 # abaixo da mão: os dedos cobrem a ponta da carta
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
	await _say("Ainda não me apresentei.\nMe chamam Quill.", area)
	await _say("Já tive outro nome. Perdeu-se, como o resto.", area)
	await _say("Esta carta é minha. Fique com ela.\nSe um dia ela ainda estiver com você, nós vamos nos encontrar.", area)
	var settle := create_tween().set_parallel()
	settle.tween_property(card, "position", RunState.quill_pos, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	settle.tween_property(card, "rotation", RunState.quill_turn, 0.8)
	_sfx.play(&"passar", 0.0)
	await _say("Guarde onde quiser. A mesa é sua: pode mexer em tudo.", area, 1.8)


func _explain_job() -> void:
	var area := BUBBLE_INTRO
	await _say("Agora escute. Isto é o Arquivo.\nTudo o que alguém esquece vem parar aqui.", area)
	await _say("Não morre: vira bicho, e rosna por ter sido largado.\nTodo dia chega mais um sem nome, sem rosto.", area)
	await _say("Alguém precisa ir buscá-los. Esse alguém é você: o Guia.\nSó quem já perdeu tudo anda entre eles sem se perder.", area)
	await _say("Cada rival é um esquecido. Vença-o e a lembrança dele\nvolta a ser só lembrança. Você fica com um pedaço.", area)
	await _say("Mas cuidado: o seu monte é a sua vida.\nCada Husk é um buraco, e o último engole o Guia.", area)
	await _say("Siga o mapa. Alguém lá embaixo espera por você.\nQuem sabe é você mesmo.", area)


func _go_to_duel() -> void:
	RunState.start_run()
	Transition.to(MAP_SCENE)


# ---- passos ----


# `linger` > 0: depois de escrita, a fala some sozinha após esse tempo (ou antes, se clicar).
func _say(text: String, area := BUBBLE_TOP, linger := 0.0) -> void:
	_bubble.position = area.position
	_bubble.custom_minimum_size = area.size
	_bubble.size = area.size
	_bubble.say(text)
	_bubble.waiting = true
	_waiting_click = true
	_line += 1
	if linger > 0.0:
		_dismiss_later(_line, linger)
	await _clicked
	_bubble.waiting = false


func _dismiss_later(line: int, seconds: float) -> void:
	while _bubble.is_typing():
		await get_tree().process_frame
		if line != _line:
			return
	await _wait(seconds)
	if line == _line and _waiting_click:
		_waiting_click = false
		_clicked.emit()


func _instruct(text: String, hint := "") -> void:
	_bubble.position = BUBBLE_TOP.position
	_bubble.size = BUBBLE_TOP.size
	_bubble.say(text)
	_nudge_id += 1
	if not hint.is_empty():
		_nudge(_nudge_id, hint)


# Quem fica parado diante da instrução ganha uma dica mais detalhada, sem perder a voz.
func _nudge(id: int, hint: String) -> void:
	await _wait(12.0)
	if id == _nudge_id and _mode != Mode.LOCKED and _mode != Mode.FREE:
		_bubble.say(hint)


# A carta que acabou de sair do monte, explicada peça por peça.
func _teach_card() -> void:
	_spot.focus(_card_areas(&"wick"))
	await _say("Esta é uma lembrança. A pena embaixo, à esquerda, é o ataque. O lacre vermelho é a vida.")
	await _say("As gotas no alto são o custo, em velas. O símbolo do meio é a habilidade. Passe o mouse para ler.")
	await _say("Ao baixar, ela entra em ATAQUE (aberta, bate no turno seguinte) ou VIRADA (de costas, só se defende).")
	_spot.clear()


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


# O turno começa puxando uma carta do monte.
func _draw_step() -> void:
	if not battle.can_draw(BattleManager.PLAYER):
		return
	_instruct("Todo turno, puxe uma carta do monte. Na mão cabem cinco." if _draws_taught == 0 else "Puxe mais uma.", "Dica: clique uma vez no monte que está brilhando.")
	_draws_taught += 1
	_mode = Mode.DRAW
	_busy = false
	_refresh()
	point_at(Vector2(PILE_X, PILE_Y[BattleManager.PLAYER]))
	_spot.focus([_pile_area(BattleManager.PLAYER)])
	await progressed
	stop_pointing()
	_spot.clear()
	_mode = Mode.LOCKED
	_busy = true
	_refresh()


func _play_step(text: String, card_id: StringName, target: int, action := "", intro := Callable()) -> void:
	await _draw_step()
	if intro.is_valid():
		# A carta fica acesa para a explicação, mas o jogo segue travado até ela acabar.
		_wanted_card = card_id
		_mode = Mode.PLAY
		_refresh()
		await intro.call()
	_instruct(text, "Dica: segure o botão do mouse sobre a carta acesa, arraste até o lugar iluminado e solte.")
	_mode = Mode.PLAY
	_wanted_card = card_id
	_wanted_target = target
	_wanted_action = action
	_busy = false
	_refresh()
	point_at(_slots[target].position + _slots[target].size / 2)
	# Aceso: a carta pedida e o lugar para onde ela vai.
	_spot.focus(_card_areas(card_id) + [_area(_slots[target]).grow(6)])
	await progressed
	stop_pointing()
	_spot.clear()
	_mode = Mode.LOCKED
	_busy = true
	_refresh()


# O jogador clica numa carta da mesa e faz a ação pedida.
func _act_step(text: String, lane: int, action: String, target := NO_TARGET) -> void:
	await _draw_step()
	_instruct(text, "Dica: clique na carta e aperte o botão que aparece embaixo, à direita." if action == "posicao" else "Dica: segure o botão sobre a carta e arraste até o alvo iluminado.")
	_mode = Mode.ACT
	_wanted_lane = lane
	_wanted_action = action
	_wanted_target = target
	_busy = false
	_refresh()
	point_at(_lane_center(BattleManager.PLAYER, lane))
	var areas: Array = [_lane_area(BattleManager.PLAYER, lane)]
	if target == BattleManager.DIRECT:
		areas.append(_pile_area(BattleManager.ENEMY))
	elif target != NO_TARGET:
		areas.append(_lane_area(BattleManager.ENEMY, target))
	_spot.focus(areas)
	await progressed
	stop_pointing()
	_spot.clear()
	_mode = Mode.LOCKED
	_busy = true
	_refresh()


func _end_step(text: String) -> void:
	await _draw_step()
	_instruct(text, "Dica: aperte o botão Encerrar turno, embaixo, à direita.")
	_mode = Mode.END_TURN
	_busy = false
	_refresh()
	_spot.focus([_end_button.get_global_rect().grow(10)])
	# A luz volta inteira para o jogador assistir ao combate.
	_end_button.pressed.connect(_spot.clear, CONNECT_ONE_SHOT)
	await progressed
	_spot.clear()
	_mode = Mode.LOCKED
	_busy = true
	_refresh()


# ---- áreas para o foco de luz ----


func _area(node: Control) -> Rect2:
	return node.get_transform() * Rect2(Vector2.ZERO, node.size)


func _pile_area(side: int) -> Rect2:
	var pile: Control = _pile_counts[side]
	return Rect2(pile.position - Vector2(22, 30), pile.size + Vector2(46, 80))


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
	var key: bool = event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_SPACE or event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER)
	if not key:
		if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			return
		# Deixa o lacre de ajustes e o botão de pular funcionarem.
		if Settings.over_seal(event.position):
			return
		if _skip.visible and _skip.get_global_rect().has_point(event.position):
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


func _is_allowed(hand_index: int, target: int) -> bool:
	if _mode == Mode.FREE:
		return true
	if _mode != Mode.PLAY or target != _wanted_target:
		return false
	return battle.hands[BattleManager.PLAYER][hand_index].id == _wanted_card


func _is_action_allowed(lane: int, action: String) -> bool:
	if _mode == Mode.FREE:
		return true
	if _mode == Mode.PLAY:
		return action == _wanted_action
	return _mode == Mode.ACT and lane == _wanted_lane and action == _wanted_action


func _is_attack_allowed(lane: int, target: int) -> bool:
	if _mode == Mode.FREE:
		return true
	return _mode == Mode.ACT and lane == _wanted_lane and target == _wanted_target


# O tutorial tem as próprias falas de vitória e derrota.
func _show_result() -> void:
	pass


# No tutorial só o roteiro fala.
func _react(_kind: StringName) -> void:
	pass


func _can_click_pile() -> bool:
	return _mode == Mode.DRAW or _mode == Mode.FREE


func _can_end_turn() -> bool:
	return _mode == Mode.END_TURN or _mode == Mode.FREE


# Cartas que não servem no passo atual ficam apagadas.
func _refresh() -> void:
	super()
	if _mode == Mode.FREE:
		return
	var cards: Array = battle.hands[BattleManager.PLAYER]
	for i in _hand.get_child_count():
		var wanted: bool = _mode == Mode.PLAY and cards[i].id == _wanted_card
		_hand.get_child(i).modulate = Color.WHITE if wanted else Color(0.42, 0.42, 0.42)


func _play_enemy_turn() -> void:
	if _enemy_turns >= ENEMY_SCRIPT.size():
		if _mode == Mode.FREE:
			await super()
		return
	var before := _enemy_lanes()
	var step: Dictionary = ENEMY_SCRIPT[_enemy_turns]
	for move in step["plays"]:
		var hand: Array = battle.hands[BattleManager.ENEMY]
		for i in hand.size():
			if hand[i].id == StringName(move[0]):
				battle.play_card(BattleManager.ENEMY, i, move[1])
				break
	_enemy_queue = step["attacks"].duplicate()
	_enemy_turns += 1
	await _enemy_reach(before)


func _next_enemy_attack() -> Array:
	if not _enemy_queue.is_empty():
		return _enemy_queue.pop_front()
	return super() if _mode == Mode.FREE else []
