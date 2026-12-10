class_name BattleManager
extends RefCounted

signal logged(text: String, side: int)
signal drew(side: int, amount: int)
signal evolved(side: int, lane: int)
signal revived(side: int)
signal tide(amount: int)
signal rule_used # o rival acabou de usar a habilidade dele

enum Phase { INICIO, COMPRA, PRINCIPAL, COMBATE, FIM }

const PLAYER := 0
const ENEMY := 1
const MAX_ESSENCE := 2
const MAX_HAND := 5
const STARTING_HAND := 4
const STARTING_MEMORIES := 2
const REVIVE_AMOUNT := 8
const LOCKED_LANE := 2
const TIDE_EVERY := 3
const TIDE_AMOUNT := 2

var board := Board.new()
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
var _enemy_turn_count := 0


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
	return is_open(side, lane) and hands[side][hand_index].cost <= essence[side]


func play_card(side: int, hand_index: int, lane: int) -> bool:
	if not can_play(side, hand_index, lane):
		return false
	var card: CardData = hands[side].pop_at(hand_index)
	essence[side] -= card.cost
	board.place(side, lane, Creature.new(card))
	logged.emit("%s invoca %s" % [_side_name(side), card.title], side)
	for effect in card.effects:
		effect.on_summon(self, side, lane)
	return true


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


# Resolve o turno de uma vez. A interface usa as três etapas para animar.
func end_turn() -> void:
	begin_combat()
	for lane in Board.LANES:
		attack(lane)
	finish_turn()


func begin_combat() -> void:
	if not is_over():
		phase = Phase.COMBATE


func will_attack(lane: int) -> bool:
	var attacker := board.get_creature(active, lane)
	return not is_over() and attacker != null and attacker.can_attack and attacker.data.atk > 0


func finish_turn() -> void:
	if is_over():
		return
	phase = Phase.FIM
	pending_draw = 0
	_begin_turn(1 - active)


func draw_cards(side: int, amount: int) -> void:
	var drawn := 0
	for i in amount:
		if decks[side].is_empty() or hands[side].size() >= MAX_HAND:
			break
		hands[side].append(decks[side].take_top())
		drawn += 1
	if drawn > 0:
		drew.emit(side, drawn)
	_check_defeat(side)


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
	_check_defeat(side)


# Dano fora do combate, causado por habilidades.
func damage_creature(side: int, lane: int, amount: int) -> void:
	var creature := board.get_creature(side, lane)
	if creature == null:
		return
	creature.hp -= amount
	if creature.hp <= 0:
		board.remove(side, lane)


func _begin_turn(side: int) -> void:
	if is_over():
		return
	active = side
	phase = Phase.INICIO
	essence[side] = mini(essence[side] + 1, MAX_ESSENCE)
	for lane in Board.LANES:
		var creature := board.get_creature(side, lane)
		if creature == null:
			continue
		creature.can_attack = true
		creature.turns_alive += 1
		if creature.turns_alive >= Creature.TURNS_TO_EVOLVE:
			_try_evolve(side, lane)
		for effect in creature.data.effects:
			effect.on_turn_start(self, side, lane)
	if side == ENEMY and rule == &"mare" and not is_over():
		_enemy_turn_count += 1
		if _enemy_turn_count % TIDE_EVERY == 0:
			logged.emit("A maré sobe", side)
			tide.emit(TIDE_AMOUNT)
			rule_used.emit()
			burn(PLAYER, TIDE_AMOUNT)
	if is_over():
		return
	phase = Phase.COMPRA
	if side == manual_side:
		pending_draw = 1
	else:
		draw_cards(side, 1)
	phase = Phase.PRINCIPAL


# Ataca com a criatura da gaveta e informa o que aconteceu, para a interface.
func attack(lane: int) -> Dictionary:
	if not will_attack(lane):
		return {}
	var side := active
	var other := 1 - side
	var attacker := board.get_creature(side, lane)
	var defender := board.get_creature(other, lane)
	if defender == null:
		var direct := direct_damage(attacker.data)
		burn(other, direct)
		return {"direct": true, "damage": direct, "killed": false}
	var damage := damage_against(attacker.data, defender.data)
	var report := {"direct": false, "damage": damage, "killed": false}
	defender.hp -= damage
	logged.emit("%s causa %d em %s" % [attacker.data.title, damage, defender.data.title], side)
	if defender.hp > 0:
		return report
	report["killed"] = true
	board.remove(other, lane)
	# Derrubar uma Lacuna não traz lembrança nenhuma.
	if not defender.data.is_gap:
		_try_evolve(side, lane)
		if side == ENEMY and rule == &"colecionador":
			decks[side].put_bottom(defender.data)
			rule_used.emit()
	return report


func _try_evolve(side: int, lane: int) -> void:
	var creature := board.get_creature(side, lane)
	if creature.evolve():
		logged.emit("%s fica %s!" % [creature.data.title, CardData.STAGE_NAMES[creature.data.stage]], side)
		evolved.emit(side, lane)


func _check_defeat(side: int) -> void:
	if is_over() or not decks[side].is_empty():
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


func _side_name(side: int) -> String:
	return "Você" if side == PLAYER else "O rival"
