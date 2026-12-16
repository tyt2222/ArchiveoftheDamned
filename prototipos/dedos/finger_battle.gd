extends BattleManager

# Protótipo: a vida de cada lado são os cinco dedos da mão. O que apagava cartas do monte passa a ferir a mão.
signal hurt(side: int, amount: int)

const FINGERS := 5

var resist := [3, 3] # quanto de dano cada dedo aguenta, por lado
var life := [15, 15]
var swift := false # o Gatuno: com três dedos ou menos, compra uma carta a mais por turno
var pain := 0 # cartas que um lado compra quando perde um dedo
var open_lanes := false # o espaço em frente vazio já deixa acertar a mão
var offered := false # o jogador já fechou um dedo de propósito neste turno
var _source: Array = [[], []] # o baralho inteiro de cada lado, para as cartas usadas voltarem


func start(player_cards: Array, enemy_cards: Array, shuffle := true) -> void:
	_source = [player_cards.duplicate(), enemy_cards.duplicate()]
	life = [FINGERS * resist[PLAYER], FINGERS * resist[ENEMY]]
	super(player_cards, enemy_cards, shuffle)


# Quantos dedos ainda estão abertos (um dedo ferido, mas não fechado, conta).
func fingers(side: int) -> int:
	return ceili(float(life[side]) / resist[side])


func burn(side: int, amount: int) -> void:
	if amount <= 0 or is_over():
		return
	var before := fingers(side)
	life[side] = maxi(life[side] - amount, 0)
	hurt.emit(side, amount)
	_check_defeat(side)
	if pain > 0 and fingers(side) < before and not is_over():
		draw_cards(side, pain * (before - fingers(side)), true)


func _check_defeat(side: int) -> void:
	if not is_over() and life[side] <= 0:
		winner = 1 - side


# Com a regra do espaço aberto, a carta alcança a mão quando não há ninguém bem na frente dela.
func attack_targets(lane: int) -> Array:
	var targets := super(lane)
	if open_lanes and not targets.is_empty() and not targets.has(DIRECT) and board.get_creature(1 - active, lane) == null:
		targets.append(DIRECT)
	return targets


func can_offer() -> bool:
	return not is_over() and active == PLAYER and phase == Phase.PRINCIPAL and not offered and life[PLAYER] > resist[PLAYER]


# Fecha um dedo do jogador em troca das velas cheias ou de duas cartas.
func offer(candles: bool) -> bool:
	if not can_offer():
		return false
	offered = true
	life[PLAYER] -= resist[PLAYER]
	hurt.emit(PLAYER, resist[PLAYER])
	if candles:
		essence[PLAYER] = MAX_ESSENCE
	else:
		draw_cards(PLAYER, 2, true)
	return true


func _begin_turn(side: int) -> void:
	offered = false
	super(side)
	if swift and side == ENEMY and fingers(ENEMY) <= 3 and not is_over():
		draw_cards(ENEMY, 1)


func draw_cards(side: int, amount: int, ability := false) -> void:
	if decks[side].size() < amount:
		_refill(side)
	super(side, amount, ability)


# O baralho acabou: em vez de as lembranças se apagarem, as cartas usadas voltam embaralhadas.
func _fade(side: int) -> void:
	_refill(side)


func _refill(side: int) -> void:
	var out: Array = decks[side].cards.duplicate() + hands[side]
	for lane in Board.LANES:
		var creature := board.get_creature(side, lane)
		if creature != null:
			out.append(creature.shown())
	if traps[side] != null:
		out.append(traps[side])
	var back: Array = _source[side].duplicate()
	for card: CardData in out:
		var at := back.find_custom(func(other: CardData) -> bool: return String(card.id).begins_with(String(other.id)))
		if at >= 0:
			back.remove_at(at)
	back.shuffle()
	for card: CardData in back:
		decks[side].put_bottom(card)
