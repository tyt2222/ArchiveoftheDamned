class_name BattleManager
extends RefCounted

signal logged(text: String, side: int)
signal drew(side: int, amount: int)
signal hurt(side: int, amount: int) # a mão de um lado foi ferida
signal mended(side: int, amount: int)
signal reshuffled(side: int) # o baralho acabou e as cartas usadas voltaram para ele
signal evolved(side: int, lane: int)
signal revived(side: int)
signal tide(amount: int)
signal tired(side: int) # o duelo passou do turno 15 e o cansaço feriu a mão deste lado
signal rule_used # o rival acabou de usar a habilidade dele
signal dripped(amount: int) # a Goteira pingou nas duas mãos
signal bloomed(side: int, lane: int, amount: int) # o Jardim curou uma carta
# Uma habilidade agiu, para a interface animar: {kind, from, to, amount, killed}.
# `from` e `to` são Vector2i(lado, gaveta); gaveta -1 é a mão, a vida daquele lado.
signal acted(event: Dictionary)
signal relic_used(id: StringName) # uma relíquia do jogador acabou de agir

enum Phase { INICIO, COMPRA, PRINCIPAL, BATALHA, FIM }

const PLAYER := 0
const ENEMY := 1
const DIRECT := -1 # alvo do ataque que vai na mão
const MAX_ESSENCE := 2
const FROM_ROOM := -1
const FROM_SPELL := -2
const MAX_HAND := 5
const STARTING_HAND := 4
const STARTING_MEMORIES := 2
const FINGERS := 5 # a vida de cada lado são os dedos da mão
const REVIVE_FINGERS := 2 # quantos a carta do Quill reabre
const RAGE_FINGERS := 3
const OFFER_CARDS := 2 # o que vale fechar um dedo por vontade própria
const LOCKED_LANE := 2
const TIDE_EVERY := 3
const TIDE_AMOUNT := 1
const FATIGUE_TURN := 15 # depois do 15º turno de um lado, a mão dele leva 1 de dano por turno
const GILD_EVERY := 5 # turnos do rival entre uma carta virar ouro e a próxima
const GILD_RAGE := 3
const STRING_EVERY := 4 # o Marionetista prende uma carta sua a cada tantos turnos dele
const STRING_RAGE := 3
const MEND_EVERY := 3 # a Atadura limpa cura a cada tantos turnos seus

var board := Board.new()
var terrain: CardData # um só na mesa, valendo para os dois lados
var terrain_age := 0 # turnos desde que ele entrou
var _terrain_side := PLAYER
var decks: Array = []
var used: Array = [[], []] # o que já saiu de jogo; volta ao baralho quando ele acaba
var claimed: Array = [] # [lado, carta] de quem caiu, mas já tem outro destino (a mão, o baralho de alguém)
var resist: Array = [3, 3] # quanto de dano cada dedo aguenta, por lado. Definir antes de start().
var life: Array = [15, 15]
var rage := &"" # como o rival muda com três dedos ou menos; ver EnemyData.rage
var offered := false # o jogador já fechou um dedo neste turno
var hands: Array = [[], []]
var essence: Array = [0, 0]
var active := PLAYER
var phase := Phase.INICIO
var winner := -1
# Lado que compra clicando no monte (a interface define); os outros compram sozinhos.
var manual_side := -1
var pending_draw := 0
var second_life := false # a carta do Quill está na mesa
# Regra do rival (EnemyData.rule); vazio = duelo comum. Definir antes de start().
var rule := &""
var ai_style := &"" # o jeito de jogar do rival; ver EnemyAI.STYLES
var ai_memory := {} # o que a IA já fez neste turno
var _enemy_turn_count := 0
var late_returns: Array = [] # [lado, carta]: voltam ao topo do monte quando o golpe termina
var turn_serial := 0 # conta os turnos de cada lado, do primeiro em diante
var chosen := -1 # a gaveta que o jogador escolheu para uma magia (Banquete)
var fallen: CardData # a última carta que saiu da mesa, para quem volta ao cair
# Terreno próprio do rival (EnemyData.vault): entra no primeiro turno dele e não sai mais.
var vault: CardData
var _vault_turns := 0
var traps: Array = [null, null] # a armadilha armada de cada lado, virada
var casts := 0 # quantas magias já foram usadas
var casting := 0 # o número da magia que está agindo: os efeitos que ela causa saem marcados com ele
var sprung: CardData # a última armadilha que disparou, para a interface mostrar
var hold_trap := false # o dono da armadilha escolheu deixar o próximo ataque passar
var _turns_taken := [0, 0] # turnos já jogados por cada lado
var relics: Array = [] # as relíquias que o jogador usa (ids de Relics). Definir antes de start().
var _spent := {} # relíquias que só agem uma vez por duelo e já agiram


# As regras próprias do rival. Chamar antes de start().
func face(enemy: EnemyData) -> void:
	rule = enemy.rule
	ai_style = enemy.ai
	vault = enemy.vault
	rage = enemy.rage
	resist[ENEMY] = enemy.resist


func start(player_cards: Array, enemy_cards: Array, shuffle := true) -> void:
	if relics.has(&"atadura_velha"):
		resist[PLAYER] += 1
	if relics.has(&"anel_ouro"):
		essence[PLAYER] = 1
	life = [FINGERS * resist[PLAYER], FINGERS * resist[ENEMY]]
	decks = [Deck.new(player_cards), Deck.new(enemy_cards)]
	for side in [PLAYER, ENEMY]:
		if shuffle:
			decks[side].shuffle()
			decks[side].guarantee_memories(STARTING_HAND, STARTING_MEMORIES + (1 if side == PLAYER and relics.has(&"anel_prata") else 0))
		draw_cards(side, STARTING_HAND)
	_begin_turn(PLAYER)


func is_over() -> bool:
	return winner != -1


static func damage_against(attacker: CardData, defender: CardData) -> int:
	var damage := attacker.atk
	for effect in defender.effects:
		damage -= effect.damage_reduction()
	return maxi(damage, 0)


static func direct_damage(attacker: CardData) -> int:
	var damage := attacker.atk
	for effect in attacker.effects:
		damage += effect.direct_bonus()
	return damage


# A relíquia ainda pode agir neste duelo? `_spend` gasta a vez dela.
func _ready_relic(id: StringName) -> bool:
	return relics.has(id) and not _spent.has(id)


func _spend(id: StringName) -> void:
	_spent[id] = true
	relic_used.emit(id)


# Corrente de ferro: com a mão quase fechada, as cartas do jogador batem mais forte.
# Turnos que `side` já jogou neste duelo (o cansaço começa depois do FATIGUE_TURN).
func turns_taken(side: int) -> int:
	return _turns_taken[side]


func _relic_attack(side: int) -> int:
	return 1 if side == PLAYER and relics.has(&"corrente_ferro") and fingers(PLAYER) <= RAGE_FINGERS else 0


# Dano do golpe de uma carta contra outra, contando o terreno. `side` é o lado de quem bate; `guarded`, se quem apanha está em defesa.
func hit(attacker: CardData, defender: CardData, side := -1, guarded := false) -> int:
	if attacker.atk <= 0:
		return 0
	var damage := attacker.atk + _terrain_attack() + _relic_attack(side) + _scepter_attack(side)
	if side == ENEMY and guarded and relics.has(&"corrente_cadeado"):
		damage -= 1
	for effect in defender.effects:
		damage -= effect.damage_reduction()
	if terrain != null:
		for effect in terrain.effects:
			damage -= effect.damage_reduction()
	return maxi(damage, 0)


# Dano de um ataque direto. `side` é o lado de quem ataca.
func direct_hit(attacker: CardData, side := -1) -> int:
	if attacker.atk <= 0:
		return 0
	var damage := direct_damage(attacker) + _terrain_attack() + _relic_attack(side) + _scepter_attack(side)
	if side == PLAYER and relics.has(&"anel_prego"):
		damage += 1
	if side == ENEMY and _ready_relic(&"anel_ferro"):
		damage = maxi(damage - 2, 0)
	return damage


# O que cada um leva quando a carta `card` de `side`, com `hp` de vida, ataca `foe`: x é o golpe, y é o revide.
# `wary` falso: a conta de quem não sabe das relíquias que esperam a vez, como o rival ao escolher o ataque.
func blows(side: int, card: CardData, hp: int, foe: Creature, wary := true) -> Vector2i:
	var open := foe.position == Creature.Position.ATAQUE
	var damage := hit(card, foe.data, side, not open)
	var counter := hit(foe.data, card, 1 - side) if open else 0
	if not wary:
		return Vector2i(damage, counter)
	if side == ENEMY and _ready_relic(&"anel_ferro"):
		damage = maxi(damage - 2, 0)
	if relics.has(&"anel_cobre_velho"):
		if side == ENEMY and damage >= foe.hp and not foe.data.is_gap:
			counter += 1
		elif side == PLAYER and counter >= hp and damage < foe.hp and not card.is_gap:
			damage += 1
	return Vector2i(damage, counter)


func _terrain_attack() -> int:
	var bonus := 0
	if terrain != null:
		for effect in terrain.effects:
			bonus += effect.attack_bonus()
	return bonus


# O Cetro aberto na mesa de `side` soma ao ataque de todas as cartas desse lado, ele incluído.
func _scepter_attack(side: int) -> int:
	if side < 0:
		return 0
	var bonus := 0
	for lane in Board.LANES:
		var creature := board.get_creature(side, lane)
		if creature != null and not creature.face_down and not creature.gilded:
			for effect in creature.data.effects:
				bonus += effect.ally_attack_bonus()
	return bonus


# Quanto o terreno (e o Cetro) soma ao ataque desta carta, para ela mostrar o número novo.
func attack_bonus(card: CardData, side := -1) -> int:
	return _terrain_attack() + _relic_attack(side) + _scepter_attack(side) if card != null and not card.is_special() and card.atk > 0 else 0


func announce(kind: StringName, from: Vector2i, to: Vector2i, amount: int, killed := false, card: CardData = null) -> void:
	acted.emit({"kind": kind, "from": from, "to": to, "amount": amount, "killed": killed, "card": card, "cast": casting})


static func pierces(card: CardData) -> bool:
	return card.effects.any(func(effect: Effect) -> bool: return effect.pierces())


# Gaveta livre e destrancada. O Desenterrado, com raiva, abre a trancada só para ele.
func is_open(side: int, lane: int) -> bool:
	return board.is_free(side, lane) and (not is_locked(lane) or (side == ENEMY and enraged(&"cova")))


func is_locked(lane: int) -> bool:
	return rule == &"trancada" and lane == LOCKED_LANE


func can_play(side: int, hand_index: int, lane: int) -> bool:
	if is_over() or side != active or phase != Phase.PRINCIPAL:
		return false
	if hand_index < 0 or hand_index >= hands[side].size():
		return false
	var card: CardData = hands[side][hand_index]
	return not card.is_special() and is_open(side, lane) and cost_of(side, card) <= essence[side]


# O que a carta custa agora: a Fita com laço tira 1 da primeira que o jogador põe na mesa.
func cost_of(side: int, card: CardData) -> int:
	if side == PLAYER and card.cost > 0 and not card.is_gap and _ready_relic(&"fita_laco"):
		return card.cost - 1
	return card.cost


func can_play_terrain(side: int, hand_index: int) -> bool:
	if is_over() or side != active or phase != Phase.PRINCIPAL:
		return false
	if hand_index < 0 or hand_index >= hands[side].size():
		return false
	var card: CardData = hands[side][hand_index]
	return card.is_terrain and card.cost <= essence[side] and not terrain_locked()


func can_cast(side: int, hand_index: int) -> bool:
	if is_over() or side != active or phase != Phase.PRINCIPAL:
		return false
	if hand_index < 0 or hand_index >= hands[side].size():
		return false
	var card: CardData = hands[side][hand_index]
	return card.is_spell and card.cost <= essence[side]


# Magia: o efeito vem na hora e a carta se gasta.
func cast(side: int, hand_index: int, pick := -1) -> bool:
	if not can_cast(side, hand_index):
		return false
	chosen = pick
	var card: CardData = hands[side].pop_at(hand_index)
	essence[side] -= card.cost
	logged.emit("%s usa %s" % [_side_name(side), card.title], side)
	casts += 1
	casting = casts
	for effect in card.effects:
		effect.on_cast(self, side)
	casting = 0
	chosen = -1
	used[side].append(card)
	return true


func can_arm(side: int, hand_index: int) -> bool:
	if is_over() or side != active or phase != Phase.PRINCIPAL:
		return false
	if hand_index < 0 or hand_index >= hands[side].size():
		return false
	var card: CardData = hands[side][hand_index]
	return card.is_trap and card.cost <= essence[side] and traps[side] == null


# Armadilha: fica virada, num espaço só por jogador, até o rival atacar.
func arm(side: int, hand_index: int) -> bool:
	if not can_arm(side, hand_index):
		return false
	var card: CardData = hands[side].pop_at(hand_index)
	essence[side] -= card.cost
	traps[side] = card
	logged.emit("%s arma uma armadilha" % _side_name(side), side)
	return true


func terrain_locked() -> bool:
	return vault != null and terrain == vault


# Só há um terreno: o novo toma o lugar do antigo, seja de quem for.
func play_terrain(side: int, hand_index: int) -> bool:
	if not can_play_terrain(side, hand_index):
		return false
	var card: CardData = hands[side].pop_at(hand_index)
	essence[side] -= card.cost
	if terrain != null:
		used[_terrain_side].append(terrain)
	terrain = card
	_terrain_side = side
	terrain_age = 0
	logged.emit("%s prepara o terreno: %s" % [_side_name(side), card.title], side)
	return true


# Virada para baixo, a carta entra em defesa e nenhuma habilidade dispara ainda.
func play_card(side: int, hand_index: int, lane: int, face_down := false) -> bool:
	if not can_play(side, hand_index, lane):
		return false
	var card: CardData = hands[side].pop_at(hand_index)
	essence[side] -= card.cost
	var creature := Creature.new(card)
	if side == PLAYER and not card.is_gap:
		if _ready_relic(&"anel_cobre_torcido"):
			creature = Creature.new(card.strengthened(1))
			creature.origin = card
			_spend(&"anel_cobre_torcido")
		if card.cost > 0 and _ready_relic(&"fita_laco"):
			essence[side] += 1
			_spend(&"fita_laco")
	creature.fresh = true
	board.place(side, lane, creature)
	if face_down:
		creature.face_down = true
		creature.position = Creature.Position.DEFESA
		logged.emit("%s baixa uma carta virada" % _side_name(side), side)
		return true
	logged.emit("%s invoca %s" % [_side_name(side), card.title], side)
	for effect in card.effects:
		effect.on_summon(self, side, lane)
	tie(side)
	return true


func can_flip(side: int, lane: int) -> bool:
	if is_over() or side != active or phase != Phase.PRINCIPAL:
		return false
	var creature := board.get_creature(side, lane)
	return creature != null and creature.can_flip()


# Virar por conta própria: a carta fica em ataque.
func flip(side: int, lane: int) -> bool:
	if not can_flip(side, lane):
		return false
	var creature := board.get_creature(side, lane)
	creature.position = Creature.Position.ATAQUE
	creature.moved = true
	_reveal(side, lane, -1)
	return true


func can_change_position(side: int, lane: int) -> bool:
	if is_over() or side != active or phase != Phase.PRINCIPAL:
		return false
	var creature := board.get_creature(side, lane)
	return creature != null and creature.can_change_position()


func change_position(side: int, lane: int) -> bool:
	if not can_change_position(side, lane):
		return false
	var creature := board.get_creature(side, lane)
	var defending := creature.position == Creature.Position.ATAQUE
	creature.position = Creature.Position.DEFESA if defending else Creature.Position.ATAQUE
	creature.moved = true
	logged.emit("%s passa para %s" % [creature.data.title, "defesa" if defending else "ataque"], side)
	return true


# `cause_lane` é a gaveta de quem atacou a carta, ou -1 se ela foi virada pelo dono.
func _reveal(side: int, lane: int, cause_lane: int) -> void:
	var creature := board.get_creature(side, lane)
	creature.face_down = false
	logged.emit("%s é revelado" % creature.data.title, side)
	for effect in creature.data.effects:
		effect.on_summon(self, side, lane)
		effect.on_flip(self, side, lane, cause_lane)
	tie(side)


func can_discard(side: int, hand_index: int) -> bool:
	if is_over() or side != active or phase != Phase.PRINCIPAL:
		return false
	if hand_index < 0 or hand_index >= hands[side].size():
		return false
	return true


func discard(side: int, hand_index: int) -> bool:
	if not can_discard(side, hand_index):
		return false
	var card: CardData = hands[side].pop_at(hand_index)
	used[side].append(card)
	essence[side] = mini(essence[side] + 1, MAX_ESSENCE)
	logged.emit("%s arquiva %s" % [_side_name(side), card.title], side)
	if side == PLAYER and _ready_relic(&"dedal_latao"):
		_spend(&"dedal_latao")
		draw_cards(PLAYER, 1, true)
	return true


# Alvos da criatura ativa na gaveta: qualquer carta rival ou, com a mesa dele vazia, a mão.
func attack_targets(lane: int) -> Array:
	var attacker := board.get_creature(active, lane)
	if is_over() or attacker == null or not attacker.can_strike():
		return []
	if phase != Phase.PRINCIPAL and phase != Phase.BATALHA:
		return []
	if can_draw(active): # primeiro a compra, depois a batalha
		return []
	var targets: Array = []
	for other in Board.LANES:
		if board.get_creature(1 - active, other) != null:
			targets.append(other)
	return targets if not targets.is_empty() else [DIRECT]


func can_attack_target(side: int, lane: int, target: int) -> bool:
	return side == active and target in attack_targets(lane)


func end_turn() -> void:
	if is_over():
		return
	phase = Phase.FIM
	pending_draw = 0
	_begin_turn(1 - active)


# `ability`: compra causada por uma carta; essa passa do limite da mão.
func draw_cards(side: int, amount: int, ability := false) -> void:
	var drawn := 0
	for i in amount:
		if hands[side].size() >= MAX_HAND and not ability:
			break
		if decks[side].is_empty():
			_reshuffle(side)
		if decks[side].is_empty():
			break
		hands[side].append(decks[side].take_top())
		drawn += 1
	if drawn > 0:
		drew.emit(side, drawn)


# Mão cheia não compra: a carta continua no monte.
func can_draw(side: int) -> bool:
	if is_over() or side != active or phase != Phase.PRINCIPAL or pending_draw <= 0:
		return false
	return hands[side].size() < MAX_HAND and not (decks[side].is_empty() and used[side].is_empty())


func draw_pending(side: int) -> bool:
	if not can_draw(side):
		return false
	pending_draw -= 1
	draw_cards(side, 1)
	return true


# Quanto de um golpe na mão do jogador passa pelos dedais.
func shielded(amount: int) -> int:
	if _ready_relic(&"dedal_ferro"):
		amount -= 2
	if relics.has(&"dedal_prata"): # fecha o dedo da vez e no máximo fere o próximo
		amount = mini(amount, (life[PLAYER] - 1) % resist[PLAYER] + resist[PLAYER])
	return maxi(amount, 0)


# A vida que `side` teria depois de levar `amount` na mão, já com as relíquias que protegem. Para a prévia.
func life_after(side: int, amount: int) -> int:
	if side == PLAYER:
		amount = shielded(amount)
	return maxi(life[side] - maxi(amount, 0), 0)


# O que o ataque da carta de `side` em `lane` contra `target` leva à mão do outro lado:
# o golpe direto, ou o que passa da carta derrubada. Carta virada que o jogador não vê conta 0.
func hand_damage(side: int, lane: int, target: int) -> int:
	var attacker := board.get_creature(side, lane)
	if attacker == null:
		return 0
	if target == DIRECT:
		return direct_hit(attacker.data, side)
	var foe := board.get_creature(1 - side, target)
	if foe == null or (foe.face_down and side == PLAYER and not relics.has(&"sinete_olho")):
		return 0
	var damage := blows(side, attacker.data, attacker.hp, foe).x
	if damage > foe.hp and (foe.position == Creature.Position.ATAQUE or pierces(attacker.data)):
		return damage - foe.hp
	return 0


# Quanto o cansaço tira de `side` no começo do próximo turno dele.
func fatigue_next(side: int) -> int:
	return 1 if _turns_taken[side] >= FATIGUE_TURN else 0


# Fere a mão de um lado. `willing`: foi o próprio jogador que fechou o dedo.
func wound(side: int, amount: int, willing := false) -> void:
	if amount <= 0 or is_over():
		return
	if side == PLAYER and not willing:
		var raw := amount
		amount = shielded(amount)
		if _ready_relic(&"dedal_ferro"):
			raw -= 2
			_spend(&"dedal_ferro")
		if amount < raw:
			relic_used.emit(&"dedal_prata")
		if amount <= 0:
			return
	var before := fingers(side)
	var lost := mini(amount, life[side])
	life[side] -= lost
	logged.emit("%s leva %d de dano na mão" % [_side_name(side), lost], side)
	hurt.emit(side, lost)
	var closed := before - fingers(side)
	_check_defeat(side)
	if side == PLAYER and closed > 0 and not is_over() and relics.has(&"atadura_sangue"):
		relic_used.emit(&"atadura_sangue")
		draw_cards(PLAYER, closed, true)


func mend(side: int, amount: int) -> void:
	var gained := mini(amount, FINGERS * resist[side] - life[side])
	if gained <= 0 or is_over():
		return
	life[side] += gained
	mended.emit(side, gained)


# Quantos dedos ainda estão abertos: o ferido, mas não fechado, conta.
func fingers(side: int) -> int:
	return ceili(float(life[side]) / resist[side])


# Com três dedos ou menos, o rival muda de jeito (EnemyData.rage).
func enraged(kind: StringName) -> bool:
	return rage == kind and fingers(ENEMY) <= RAGE_FINGERS


func can_offer() -> bool:
	return not is_over() and active == PLAYER and phase == Phase.PRINCIPAL and not offered and life[PLAYER] > resist[PLAYER]


# O jogador fecha um dedo por vontade própria, em troca das velas cheias ou de cartas.
func offer(candles: bool) -> bool:
	if not can_offer():
		return false
	offered = true
	wound(PLAYER, resist[PLAYER], true)
	if candles:
		essence[PLAYER] = MAX_ESSENCE
	else:
		draw_cards(PLAYER, offer_cards(), true)
	return true


func offer_cards() -> int:
	return OFFER_CARDS + (1 if relics.has(&"fita_no") else 0)


# O baralho acabou: as cartas que já saíram de jogo voltam embaralhadas.
func _reshuffle(side: int) -> void:
	if used[side].is_empty():
		return
	for card: CardData in used[side]:
		decks[side].put_bottom(card)
	used[side].clear()
	decks[side].shuffle()
	reshuffled.emit(side)


# Compra causada por uma habilidade; só avisa se a carta de fato veio.
func draw_by_ability(side: int, lane: int, amount: int) -> void:
	var spot := Vector2i(side, lane)
	var coming := mini(amount, decks[side].size() + used[side].size())
	if coming > 0:
		announce(&"compra", spot, spot, coming)
	draw_cards(side, amount, true)


# Golpe de uma habilidade contra a carta em `to`.
func strike(kind: StringName, from: Vector2i, to: Vector2i, amount: int) -> void:
	var target := board.get_creature(to.x, to.y)
	if target == null:
		return
	announce(kind, from, to, amount, amount >= target.hp)
	damage_creature(to.x, to.y, amount)


# O rival furta uma carta sua da mesa: ela vai para o fundo do monte dele, sem ser derrubada.
func steal(lane: int) -> CardData:
	var creature := board.get_creature(PLAYER, lane)
	if creature == null:
		return null
	board.remove(PLAYER, lane)
	decks[ENEMY].put_bottom(creature.data)
	logged.emit("O rival furta %s" % creature.data.title, ENEMY)
	return creature.data


# Dano fora do combate, causado por habilidades.
func damage_creature(side: int, lane: int, amount: int) -> void:
	var creature := board.get_creature(side, lane)
	if creature == null:
		return
	creature.hp -= amount
	if creature.hp <= 0 and not _rescue(side, lane):
		board.remove(side, lane)
		_farewell(side, lane, creature)
		_flush_returns()


# Cada carta com Elo que está sem par se liga à outra aliada de maior ataque.
func tie(side: int) -> void:
	for lane in Board.LANES:
		var keeper := board.get_creature(side, lane)
		if keeper == null or keeper.face_down or not _bonds(keeper.data) or _lane_of(side, keeper.bond) >= 0:
			continue
		keeper.bond = null
		for other in Board.LANES:
			var friend := board.get_creature(side, other)
			if friend == null or friend == keeper or _bonds(friend.data):
				continue
			if keeper.bond == null or friend.data.atk > keeper.bond.data.atk:
				keeper.bond = friend


# A carta em `lane` ia cair: se alguém tem Elo com ela, cai no lugar.
func _rescue(side: int, lane: int) -> bool:
	var saved := board.get_creature(side, lane)
	for other in Board.LANES:
		var keeper := board.get_creature(side, other)
		if keeper == null or keeper == saved or keeper.face_down or keeper.bond != saved or not _bonds(keeper.data):
			continue
		saved.hp = 1
		board.remove(side, other)
		logged.emit("%s cai no lugar de %s" % [keeper.data.title, saved.data.title], side)
		announce(&"elo", Vector2i(side, other), Vector2i(side, lane), 0)
		_farewell(side, other, keeper)
		return true
	return false


static func _bonds(card: CardData) -> bool:
	return card.effects.any(func(effect: Effect) -> bool: return effect is EffectBond)


func _lane_of(side: int, creature: Creature) -> int:
	if creature != null:
		for lane in Board.LANES:
			if board.get_creature(side, lane) == creature:
				return lane
	return -1


# Habilidades de quem acabou de sair da mesa.
func _farewell(side: int, lane: int, creature: Creature) -> void:
	fallen = creature.data
	for effect in creature.data.effects:
		effect.on_death(self, side, lane)
	var owner := [side, creature.data]
	if claimed.has(owner):
		claimed.erase(owner)
	elif side == PLAYER and not creature.origin.is_gap and _ready_relic(&"anel_cobre_martelado"):
		_spend(&"anel_cobre_martelado")
		announce(&"fx_retorno", Vector2i(side, lane), Vector2i(side, -1), 1, false, creature.origin)
		hands[side].append(creature.origin)
	else:
		used[side].append(creature.origin)


func _begin_turn(side: int) -> void:
	if is_over():
		return
	active = side
	turn_serial += 1
	offered = false
	phase = Phase.INICIO
	essence[side] = mini(essence[side] + 1, MAX_ESSENCE)
	for lane in Board.LANES:
		var creature := board.get_creature(side, lane)
		if creature == null:
			continue
		creature.can_attack = creature.buried <= 0
		if creature.buried > 0:
			creature.buried -= 1
		elif creature.stuck:
			creature.stuck = false
			announce(&"fx_solta", Vector2i(side, lane), Vector2i(side, lane), 0)
		creature.attacked = false
		creature.moved = false
		creature.fresh = false
		# Virada, a carta fica parada no tempo: não amadurece nem age.
		if creature.face_down:
			continue
		creature.turns_alive += 1
		if creature.turns_alive >= Creature.TURNS_TO_EVOLVE:
			_try_evolve(side, lane)
		for effect in creature.data.effects:
			effect.on_turn_start(self, side, lane)
	tie(side)
	if side == ENEMY and vault != null:
		_run_vault()
	if terrain != null:
		terrain_age += 1
		for effect in terrain.effects:
			effect.on_turn_start(self, side, -1)
	if side == ENEMY and rule == &"mare" and not is_over():
		_enemy_turn_count += 1
		if _enemy_turn_count % TIDE_EVERY == 0:
			logged.emit("A maré sobe", side)
			tide.emit(TIDE_AMOUNT)
			rule_used.emit()
			wound(PLAYER, TIDE_AMOUNT)
	if side == ENEMY and rule == &"fios" and not is_over():
		_enemy_turn_count += 1
		_pull_strings()
		if _enemy_turn_count % (STRING_RAGE if enraged(&"fios") else STRING_EVERY) == 0:
			_hang_string()
	if side == ENEMY and enraged(&"birra") and not is_over():
		_throw_tantrum()
	if is_over():
		return
	# Duelo longo demais: o cansaço fere a mão, um pouco por turno.
	_turns_taken[side] += 1
	if _turns_taken[side] > FATIGUE_TURN:
		tired.emit(side)
		wound(side, 1)
		if is_over():
			return
	if side == PLAYER and relics.has(&"atadura_limpa") and _turns_taken[side] % MEND_EVERY == 0 and life[side] < FINGERS * resist[side]:
		mend(side, 1)
		relic_used.emit(&"atadura_limpa")
	phase = Phase.COMPRA
	if side == manual_side:
		pending_draw = 1
	else:
		draw_cards(side, 2 if side == ENEMY and enraged(&"ligeiro") else 1)
	phase = Phase.PRINCIPAL


# A birra do Menino: ele bate na mesa e fere uma carta sua, ao acaso.
func _throw_tantrum() -> void:
	var lanes := range(Board.LANES).filter(func(lane: int) -> bool: return board.get_creature(PLAYER, lane) != null)
	if lanes.is_empty():
		return
	rule_used.emit()
	strike(&"birra", Vector2i(ENEMY, -1), Vector2i(PLAYER, lanes.pick_random()), 1)


# As cartas presas desde o turno anterior passam para o lado dele, para sempre. Sem gaveta livre do lado dele, atacam a
# sua carta aberta mais fraca por ele (sem carta, a sua mão).
func _pull_strings() -> void:
	var puppets: Array = []
	for lane in Board.LANES:
		var puppet := board.get_creature(PLAYER, lane)
		if puppet != null and puppet.strung >= 0:
			puppet.strung += 1
			if puppet.strung >= 1 and not puppet.face_down:
				puppets.append(lane)
	for lane in puppets:
		var puppet := board.get_creature(PLAYER, lane)
		if puppet == null or is_over():
			continue
		var home := _free_lane(ENEMY, lane)
		if home >= 0:
			board.remove(PLAYER, lane)
			puppet.strung = -1
			puppet.tied = true
			puppet.can_attack = false
			puppet.fresh = true
			board.place(ENEMY, home, puppet)
			logged.emit("%s passa para o lado dele" % puppet.data.title, ENEMY)
			rule_used.emit()
			announce(&"leva", Vector2i(PLAYER, lane), Vector2i(ENEMY, home), 0)
			continue
		var amount := maxi(puppet.data.atk, 1)
		var weakest := -1
		for other in Board.LANES:
			var target := board.get_creature(PLAYER, other)
			if other == lane or target == null or target.gilded:
				continue
			if weakest < 0 or target.hp < board.get_creature(PLAYER, weakest).hp:
				weakest = other
		rule_used.emit()
		if weakest < 0:
			logged.emit("%s ataca a sua mão" % puppet.data.title, ENEMY)
			wound(PLAYER, 1)
			continue
		logged.emit("%s ataca por ele" % puppet.data.title, ENEMY)
		strike(&"fio", Vector2i(PLAYER, lane), Vector2i(PLAYER, weakest), amount)


# A gaveta livre do lado dele, de preferência a de mesmo número.
func _free_lane(side: int, preferred: int) -> int:
	if is_open(side, preferred):
		return preferred
	for lane in Board.LANES:
		if is_open(side, lane):
			return lane
	return -1


# Gazua: vira de uma vez todas as cartas viradas, dos dois lados, sem disparar o que elas fazem ao entrar ou ao se revelar.
func reveal_all() -> void:
	for side in [PLAYER, ENEMY]:
		for lane in Board.LANES:
			var creature := board.get_creature(side, lane)
			if creature != null and creature.face_down and not creature.gilded:
				announce(&"fx_revelar", Vector2i(side, lane), Vector2i(side, lane), 0)
				creature.position = Creature.Position.ATAQUE
				creature.face_down = false
				logged.emit("%s é revelado" % creature.data.title, side)
		tie(side)


func hang_string() -> void:
	_hang_string()


# O fio desce na sua carta aberta de maior ataque que ainda está livre.
func _hang_string() -> void:
	var best := -1
	for lane in Board.LANES:
		var target := board.get_creature(PLAYER, lane)
		if target == null or target.face_down or target.gilded or target.strung >= 0:
			continue
		if best < 0 or target.data.atk > board.get_creature(PLAYER, best).data.atk:
			best = lane
	if best < 0:
		return
	var puppet := board.get_creature(PLAYER, best)
	puppet.strung = 0
	logged.emit("Um fio prende %s" % puppet.data.title, ENEMY)
	rule_used.emit()
	announce(&"prende", Vector2i(ENEMY, -1), Vector2i(PLAYER, best), 0)


# No primeiro turno do rival a sala aparece; depois, de tempos em tempos, ela doura uma carta.
func _run_vault() -> void:
	_vault_turns += 1
	if terrain != vault:
		terrain = vault
		terrain_age = 0
		logged.emit("O rival abre a %s" % vault.title, ENEMY)
		announce(&"cofre", Vector2i(ENEMY, -1), Vector2i(ENEMY, -1), 0)
	elif _vault_turns % (GILD_RAGE if enraged(&"ouro") else GILD_EVERY) == 0:
		gild_one(ENEMY, FROM_ROOM)


# Uma carta ao acaso do adversário de `side` vira ouro. Só existe uma estátua por vez em cada lado:
# se já houver uma, ela se quebra e cai, para o ouro não parar de vez com uma estátua guardada na mesa.
# `source` diz de onde parte o brilho: FROM_ROOM, a Sala do Tesouro; FROM_SPELL, a magia que está em cena.
func gild_one(side: int, source: int) -> void:
	var foe := 1 - side
	var lanes: Array = []
	var old := -1
	for lane in Board.LANES:
		var creature := board.get_creature(foe, lane)
		if creature == null:
			continue
		if creature.gilded:
			old = lane
		elif not creature.data.is_gap:
			lanes.append(lane)
	if lanes.is_empty():
		return
	if old >= 0:
		var statue := board.get_creature(foe, old)
		logged.emit("%s se quebra" % statue.data.title, side)
		strike(&"quebra", Vector2i(side, source), Vector2i(foe, old), statue.hp)
		if is_over():
			return
		# A queda pode levar outra junto (o Elo): escolhe só entre as que continuam na mesa.
		lanes = lanes.filter(func(at: int) -> bool: return board.get_creature(foe, at) != null and not board.get_creature(foe, at).gilded)
		if lanes.is_empty():
			return
	var lane: int = lanes.pick_random()
	var creature := board.get_creature(foe, lane)
	logged.emit("%s vira ouro" % creature.data.title, side)
	creature.gild()
	announce(&"ouro", Vector2i(side, source), Vector2i(foe, lane), 0)


# Ataca o alvo com a criatura da gaveta e informa o que aconteceu, para a interface.
# O primeiro ataque encerra a fase principal.
func attack(lane: int, target: int) -> Dictionary:
	var report := _resolve_attack(lane, target)
	_flush_returns()
	return report


func _resolve_attack(lane: int, target: int) -> Dictionary:
	if not can_attack_target(active, lane, target):
		return {}
	var side := active
	var other := 1 - side
	var attacker := board.get_creature(side, lane)
	phase = Phase.BATALHA
	attacker.attacked = true
	var report := {"direct": target == DIRECT, "damage": 0, "counter": 0, "overflow": 0,
			"killed": false, "attacker_killed": false, "flipped": false, "negated": false}
	var trap: CardData = null if hold_trap else traps[other]
	hold_trap = false
	if trap != null:
		traps[other] = null
		used[other].append(trap)
		sprung = trap
		logged.emit("%s dispara %s" % [_side_name(other), trap.title], other)
		for effect in trap.effects:
			if effect.on_attacked(self, other, side, lane, target):
				report["negated"] = true
		if report["negated"]:
			report["attacker_killed"] = board.get_creature(side, lane) != attacker
			return report
	if target == DIRECT:
		report["damage"] = direct_hit(attacker.data, side)
		if side == ENEMY and _ready_relic(&"anel_ferro"):
			_spend(&"anel_ferro")
		wound(other, report["damage"])
		for effect in attacker.data.effects:
			effect.on_direct(self, side, lane)
		return report
	var defender := board.get_creature(other, target)
	if defender.face_down:
		report["flipped"] = true
		_reveal(other, target, lane)
		# A revelação pode derrubar quem atacou ou acabar o duelo.
		if board.get_creature(side, lane) != attacker:
			report["attacker_killed"] = true
			return report
		if is_over():
			return report
	var open := defender.position == Creature.Position.ATAQUE
	var defender_card := defender.data
	var attacker_card := attacker.data
	var dealt := blows(side, attacker_card, attacker.hp, defender)
	var damage := dealt.x
	var counter := dealt.y
	if side == ENEMY and _ready_relic(&"anel_ferro"):
		_spend(&"anel_ferro")
	report["damage"] = damage
	report["counter"] = counter
	report["killed"] = damage >= defender.hp
	report["attacker_killed"] = counter >= attacker.hp
	if report["killed"] and (open or pierces(attacker_card)):
		report["overflow"] = damage - defender.hp
	defender.hp -= damage
	attacker.hp -= counter
	logged.emit("%s causa %d em %s" % [attacker_card.title, damage, defender_card.title], side)
	# O Elo age antes de a carta cair.
	if report["killed"] and _rescue(other, target):
		report["killed"] = false
		report["overflow"] = 0
	if report["attacker_killed"] and _rescue(side, lane):
		report["attacker_killed"] = false
	if report["killed"]:
		board.remove(other, target)
	if report["attacker_killed"]:
		board.remove(side, lane)
	if report["killed"]:
		_on_kill(side, lane, defender_card)
		if side == ENEMY:
			_tarnish(attacker, attacker_card, defender_card)
	if report["attacker_killed"]:
		_on_kill(other, target, attacker_card)
		if side == PLAYER:
			_tarnish(defender, defender_card, attacker_card)
	if report["killed"]:
		_farewell(other, target, defender)
	if report["attacker_killed"]:
		_farewell(side, lane, attacker)
	if report["overflow"] > 0:
		wound(other, report["overflow"])
	return report


# Anel azinhavrado: o dano já entrou no golpe (ver blows); aqui só avisa que agiu.
func _tarnish(_killer: Creature, _before: CardData, victim: CardData) -> void:
	if not relics.has(&"anel_cobre_velho") or victim.is_gap:
		return
	relic_used.emit(&"anel_cobre_velho")


func _flush_returns() -> void:
	for pair in late_returns:
		decks[pair[0]].put_top(pair[1])
	late_returns.clear()


func _on_kill(side: int, lane: int, victim: CardData) -> void:
	var killer := board.get_creature(side, lane)
	if killer != null:
		for effect in killer.data.effects:
			effect.on_kill(self, side, lane)
	# Derrubar uma Lacuna não traz lembrança nenhuma: não entra no baralho.
	if victim.is_gap:
		return
	if side == ENEMY and enraged(&"fome"):
		mend(ENEMY, 1)
	if side == ENEMY and rule == &"colecionador":
		decks[side].put_bottom(victim)
		claimed.append([PLAYER, victim])
		rule_used.emit()


func _try_evolve(side: int, lane: int) -> void:
	var creature := board.get_creature(side, lane)
	var before := creature.data
	var hp_before := creature.hp
	if creature.evolve():
		if before.effects.any(func(effect: Effect) -> bool: return effect is EffectEager):
			announce(&"fx_manto", Vector2i(side, lane), Vector2i(side, lane), hp_before, false, before)
		logged.emit("%s fica %s!" % [creature.data.title, CardData.STAGE_NAMES[creature.data.stage]], side)
		evolved.emit(side, lane)


# Perde quem fica com os cinco dedos fechados. A carta do Quill reabre dois, uma vez.
func _check_defeat(side: int) -> void:
	if is_over() or life[side] > 0:
		return
	if side == PLAYER and second_life:
		second_life = false
		life[side] = REVIVE_FINGERS * resist[side]
		logged.emit("A carta se rasga: sua mão se abre outra vez", side)
		revived.emit(side)
		return
	winner = 1 - side


func _has_creatures(side: int) -> bool:
	for lane in Board.LANES:
		if board.get_creature(side, lane) != null:
			return true
	return false


func _side_name(side: int) -> String:
	return "Você" if side == PLAYER else "O rival"
