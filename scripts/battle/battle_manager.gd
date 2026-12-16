class_name BattleManager
extends RefCounted

signal logged(text: String, side: int)
signal drew(side: int, amount: int)
signal milled(side: int, cards: Array) # cartas apagadas do monte
signal evolved(side: int, lane: int)
signal revived(side: int)
signal tide(amount: int)
signal rule_used # o rival acabou de usar a habilidade dele
signal dripped(amount: int) # a Goteira pingou nos dois montes
signal bloomed(side: int, lane: int, amount: int) # o Jardim curou uma carta
# Uma habilidade agiu, para a interface animar: {kind, from, to, amount, killed}.
# `from` e `to` são Vector2i(lado, gaveta); gaveta -1 é o monte.
signal acted(event: Dictionary)

enum Phase { INICIO, COMPRA, PRINCIPAL, BATALHA, FIM }

const PLAYER := 0
const ENEMY := 1
const DIRECT := -1 # alvo do ataque que vai no monte
const MAX_ESSENCE := 2
const FROM_ROOM := -1
const FROM_SPELL := -2
const MAX_HAND := 5
const STARTING_HAND := 4
const STARTING_MEMORIES := 2
const REVIVE_AMOUNT := 8
const LOCKED_LANE := 2
const TIDE_EVERY := 3
const TIDE_AMOUNT := 1
const FATIGUE_TURN := 20 # depois do 20º turno de um lado, ele esquece uma carta por turno
const SHOT_EVERY := 2 # a Mercenária mira na carta mais forte a cada tantos turnos dela
const SHOT_AMOUNT := 1
const GILD_EVERY := 5 # turnos do rival entre uma carta virar ouro e a próxima
const STRING_EVERY := 3 # o Marionetista prende uma carta sua a cada tantos turnos dele

var board := Board.new()
var terrain: CardData # um só na mesa, valendo para os dois lados
var terrain_age := 0 # turnos desde que ele entrou
var decks: Array = []
var hands: Array = [[], []]
var essence: Array = [0, 0]
var active := PLAYER
var phase := Phase.INICIO
var winner := -1
# Lado que compra clicando no monte (a interface define); os outros compram sozinhos.
var manual_side := -1
var pending_draw := 0
# Cartas de onde a segunda vida do jogador tira o monte novo; vazio = sem segunda vida.
var revive_pool: Array = []
# Regra do rival (EnemyData.rule); vazio = duelo comum. Definir antes de start().
var rule := &""
var ai_style := &"" # o jeito de jogar do rival; ver EnemyAI.STYLES
var ai_memory := {} # o que a IA já fez neste turno
var _enemy_turn_count := 0
var late_returns: Array = [] # [lado, carta]: voltam ao topo do monte quando o golpe termina
var turn_serial := 0 # conta os turnos de cada lado, do primeiro em diante
var chosen := -1 # a gaveta que o jogador escolheu para uma magia (Banquete)
var fallen: CardData # a última carta que saiu da mesa, para quem volta ao cair
var shot_bonus := 0 # Munição: o próximo tiro da Mercenária vale mais
# Terreno próprio do rival (EnemyData.vault): entra no primeiro turno dele e não sai mais.
var vault: CardData
var _vault_turns := 0
var traps: Array = [null, null] # a armadilha armada de cada lado, virada
var casts := 0 # quantas magias já foram usadas
var casting := 0 # o número da magia que está agindo: os efeitos que ela causa saem marcados com ele
var sprung: CardData # a última armadilha que disparou, para a interface mostrar
var hold_trap := false # o dono da armadilha escolheu deixar o próximo ataque passar
var _turns_taken := [0, 0] # turnos já jogados por cada lado


func start(player_cards: Array, enemy_cards: Array, shuffle := true) -> void:
	decks = [Deck.new(player_cards), Deck.new(enemy_cards)]
	for side in [PLAYER, ENEMY]:
		if shuffle:
			decks[side].shuffle()
			decks[side].guarantee_memories(STARTING_HAND, STARTING_MEMORIES)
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


# Dano do golpe de uma carta contra outra, contando o terreno.
func hit(attacker: CardData, defender: CardData) -> int:
	if attacker.atk <= 0:
		return 0
	var damage := attacker.atk + _terrain_attack()
	for effect in defender.effects:
		damage -= effect.damage_reduction()
	if terrain != null:
		for effect in terrain.effects:
			damage -= effect.damage_reduction()
	return maxi(damage, 0)


# Dano de um ataque direto.
func direct_hit(attacker: CardData) -> int:
	return direct_damage(attacker) + _terrain_attack() if attacker.atk > 0 else 0


func _terrain_attack() -> int:
	var bonus := 0
	if terrain != null:
		for effect in terrain.effects:
			bonus += effect.attack_bonus()
	return bonus


# Quanto o terreno soma ao ataque desta carta, para ela mostrar o número novo.
func attack_bonus(card: CardData) -> int:
	return _terrain_attack() if card != null and not card.is_special() and card.atk > 0 else 0


func announce(kind: StringName, from: Vector2i, to: Vector2i, amount: int, killed := false, card: CardData = null) -> void:
	acted.emit({"kind": kind, "from": from, "to": to, "amount": amount, "killed": killed, "card": card, "cast": casting})


static func pierces(card: CardData) -> bool:
	return card.effects.any(func(effect: Effect) -> bool: return effect.pierces())


# Gaveta livre e destrancada.
func is_open(side: int, lane: int) -> bool:
	return board.is_free(side, lane) and not is_locked(lane)


func is_locked(lane: int) -> bool:
	return rule == &"trancada" and lane == LOCKED_LANE


func can_play(side: int, hand_index: int, lane: int) -> bool:
	if is_over() or side != active or phase != Phase.PRINCIPAL:
		return false
	if hand_index < 0 or hand_index >= hands[side].size():
		return false
	var card: CardData = hands[side][hand_index]
	return not card.is_special() and is_open(side, lane) and card.cost <= essence[side]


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
	terrain = card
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
	essence[side] = mini(essence[side] + 1, MAX_ESSENCE)
	logged.emit("%s arquiva %s" % [_side_name(side), card.title], side)
	return true


# Alvos da criatura ativa na gaveta: qualquer carta rival ou, com a mesa dele vazia, o monte.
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
	_check_defeat(active)
	if is_over():
		return
	_begin_turn(1 - active)


# `ability`: compra causada por uma carta; essa passa do limite da mão.
func draw_cards(side: int, amount: int, ability := false) -> void:
	var drawn := 0
	for i in amount:
		if decks[side].is_empty() or (hands[side].size() >= MAX_HAND and not ability):
			break
		hands[side].append(decks[side].take_top())
		drawn += 1
	if drawn > 0:
		drew.emit(side, drawn)


# Mão cheia não compra: a carta continua no monte.
func can_draw(side: int) -> bool:
	if is_over() or side != active or phase != Phase.PRINCIPAL or pending_draw <= 0:
		return false
	return hands[side].size() < MAX_HAND and not decks[side].is_empty()


func draw_pending(side: int) -> bool:
	if not can_draw(side):
		return false
	pending_draw -= 1
	draw_cards(side, 1)
	return true


func burn(side: int, amount: int) -> void:
	var burned: Array = decks[side].burn(amount)
	if not burned.is_empty():
		# Husks não são citados: só as lembranças perdidas importam.
		var lost := {} # nome -> quantas
		for card in burned:
			if not card.is_gap:
				lost[card.title] = lost.get(card.title, 0) + 1
		var names := PackedStringArray()
		for title in lost:
			names.append(title if lost[title] == 1 else "%s ×%d" % [title, lost[title]])
		if names.size() > 2:
			names = PackedStringArray([names[0], names[1], "e mais"])
		var text := "%s perde %d memória%s" % [_side_name(side), burned.size(), "" if burned.size() == 1 else "s"]
		if not names.is_empty():
			text += ": " + ", ".join(names)
		logged.emit(text, side)
		milled.emit(side, burned)
	_check_defeat(side)


# Compra causada por uma habilidade; só avisa se a carta de fato veio.
func draw_by_ability(side: int, lane: int, amount: int) -> void:
	var spot := Vector2i(side, lane)
	var coming := mini(amount, decks[side].size())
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
	_check_defeat(PLAYER)
	return creature.data


# Dano fora do combate, causado por habilidades.
func damage_creature(side: int, lane: int, amount: int) -> void:
	var creature := board.get_creature(side, lane)
	if creature == null:
		return
	creature.hp -= amount + (1 if creature.marked and amount > 0 else 0)
	if creature.hp <= 0 and not _rescue(side, lane):
		board.remove(side, lane)
		_farewell(side, lane, creature.data)
		_flush_returns()
		_check_defeat(side)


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
		_farewell(side, other, keeper.data)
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
func _farewell(side: int, lane: int, card: CardData) -> void:
	fallen = card
	for effect in card.effects:
		effect.on_death(self, side, lane)


func _begin_turn(side: int) -> void:
	if is_over():
		return
	active = side
	turn_serial += 1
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
			burn(PLAYER, TIDE_AMOUNT)
	if side == ENEMY and rule == &"cacada" and not is_over():
		_enemy_turn_count += 1
		if _enemy_turn_count % SHOT_EVERY == 0:
			_take_aim()
	if side == ENEMY and rule == &"fios" and not is_over():
		_enemy_turn_count += 1
		_pull_strings()
		if _enemy_turn_count % STRING_EVERY == 0:
			_hang_string()
	if is_over():
		return
	# Sem monte, as lembranças vão se apagando em husks, uma por turno; só husks sobrando, o lado perde.
	if decks[side].is_empty():
		_fade(side)
	_check_defeat(side)
	if is_over():
		return
	# Duelo longo demais: o cansaço apaga uma carta por turno, do monte e, sem monte, da mão.
	_turns_taken[side] += 1
	if _turns_taken[side] > FATIGUE_TURN:
		if not decks[side].is_empty():
			burn(side, 1)
		elif not hands[side].is_empty():
			var forgotten: CardData = hands[side].pop_at(randi() % hands[side].size())
			logged.emit("O cansaço apaga %s" % forgotten.title, side)
	phase = Phase.COMPRA
	if side == manual_side:
		pending_draw = 1
	else:
		draw_cards(side, 1)
	phase = Phase.PRINCIPAL


# No primeiro turno do rival a sala aparece; depois, de tempos em tempos, ela doura uma carta.
# O contrato: um tiro na carta aberta de maior ataque do jogador.
func _take_aim() -> void:
	var best := -1
	for lane in Board.LANES:
		var target := board.get_creature(PLAYER, lane)
		if target == null or target.face_down:
			continue
		if best < 0 or target.data.atk > board.get_creature(PLAYER, best).data.atk:
			best = lane
	if best < 0:
		return
	logged.emit("Um tiro na sua carta mais forte", ENEMY)
	rule_used.emit()
	strike(&"tiro", Vector2i(ENEMY, best), Vector2i(PLAYER, best), SHOT_AMOUNT + shot_bonus)
	shot_bonus = 0


# As cartas presas desde o turno anterior passam para o lado dele, para sempre. Sem gaveta livre do lado dele, atacam a
# sua carta aberta mais fraca por ele (sem carta, o seu monte).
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
			_check_defeat(PLAYER)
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
			logged.emit("%s puxa o seu monte" % puppet.data.title, ENEMY)
			burn(PLAYER, 1)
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


func _run_vault() -> void:
	_vault_turns += 1
	if terrain != vault:
		terrain = vault
		terrain_age = 0
		logged.emit("O rival abre a %s" % vault.title, ENEMY)
		announce(&"cofre", Vector2i(ENEMY, -1), Vector2i(ENEMY, -1), 0)
	elif _vault_turns % GILD_EVERY == 0:
		gild_one(ENEMY, FROM_ROOM)


# Uma carta ao acaso do adversário de `side` vira ouro. Só existe uma estátua por vez em cada lado.
# `source` diz de onde parte o brilho: FROM_ROOM, a Sala do Tesouro; FROM_SPELL, a magia que está em cena.
func gild_one(side: int, source: int) -> void:
	var foe := 1 - side
	var lanes: Array = []
	for lane in Board.LANES:
		var creature := board.get_creature(foe, lane)
		if creature == null:
			continue
		if creature.gilded:
			return
		if not creature.data.is_gap:
			lanes.append(lane)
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
	# Quem derruba a última lembrança do outro lado vence; se os dois ficam só com husks, vence quem atacou.
	_check_defeat(1 - active)
	_check_defeat(active)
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
		sprung = trap
		logged.emit("%s dispara %s" % [_side_name(other), trap.title], other)
		for effect in trap.effects:
			if effect.on_attacked(self, other, side, lane, target):
				report["negated"] = true
		if report["negated"]:
			report["attacker_killed"] = board.get_creature(side, lane) != attacker
			return report
	if target == DIRECT:
		report["damage"] = direct_hit(attacker.data)
		burn(other, report["damage"])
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
	var damage := hit(attacker_card, defender_card)
	if defender.marked and damage > 0:
		damage += 1
	var counter := hit(defender_card, attacker_card) if open else 0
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
	if report["attacker_killed"]:
		_on_kill(other, target, attacker_card)
	if report["killed"]:
		_farewell(other, target, defender_card)
	if report["attacker_killed"]:
		_farewell(side, lane, attacker_card)
	if report["overflow"] > 0:
		burn(other, report["overflow"])
	return report


# Quem derruba uma lembrança fica mais nítido, se sobreviver ao golpe.
func _flush_returns() -> void:
	for pair in late_returns:
		decks[pair[0]].put_top(pair[1])
	late_returns.clear()


func _on_kill(side: int, lane: int, victim: CardData) -> void:
	var killer := board.get_creature(side, lane)
	if killer != null:
		for effect in killer.data.effects:
			effect.on_kill(self, side, lane)
	# Derrubar uma Lacuna não traz lembrança nenhuma: não evolui nem entra no baralho.
	if victim.is_gap:
		return
	if killer != null:
		_try_evolve(side, lane)
	if side == ENEMY and rule == &"colecionador":
		decks[side].put_bottom(victim)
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


# Perde quem fica sem monte e sem nenhuma lembrança na mão ou na mesa: só husks não bastam.
func _check_defeat(side: int) -> void:
	if is_over() or not decks[side].is_empty() or _memories(side) > 0:
		return
	_defeat(side)


func _memories(side: int) -> int:
	var count := 0
	for card in hands[side]:
		if not card.is_gap and not card.is_terrain:
			count += 1
	for lane in Board.LANES:
		var creature := board.get_creature(side, lane)
		if creature != null and not creature.data.is_gap:
			count += 1
	return count


# Uma lembrança, da mão ou da mesa, ao acaso, vira husk.
func _fade(side: int) -> void:
	var spots: Array = []
	for i in hands[side].size():
		var card: CardData = hands[side][i]
		if not card.is_gap and not card.is_terrain:
			spots.append(Vector2i(-1, i))
	for lane in Board.LANES:
		var creature := board.get_creature(side, lane)
		if creature != null and not creature.data.is_gap:
			spots.append(Vector2i(lane, -1))
	if spots.is_empty():
		return
	var husk: CardData = load("res://data/cards/husk.tres")
	var spot: Vector2i = spots.pick_random()
	var title := ""
	if spot.x < 0:
		title = hands[side][spot.y].title
		hands[side][spot.y] = husk
	else:
		var creature := board.get_creature(side, spot.x)
		title = creature.data.title
		creature.data = husk
		creature.hp = mini(creature.hp, husk.hp)
		creature.gilded = false
	logged.emit("%s se apaga" % title, side)


func _defeat(side: int) -> void:
	if is_over():
		return
	if side == PLAYER and not revive_pool.is_empty():
		var pool := revive_pool.duplicate()
		revive_pool = []
		pool.shuffle()
		decks[side] = Deck.new(pool.slice(0, REVIVE_AMOUNT))
		logged.emit("A carta se rasga: %d memórias voltam" % decks[side].size(), side)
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
