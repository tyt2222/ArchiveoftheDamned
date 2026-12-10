class_name EnemyAI
extends RefCounted

# IA: pesa cada carta em cada gaveta e faz a melhor jogada; Lacunas só para bloquear.


static func play_turn(battle: BattleManager) -> void:
	var side := battle.active
	_gain_focus(battle, side)
	while not battle.is_over():
		var move := _best_move(battle, side)
		if move.x == -1:
			break
		battle.play_card(side, move.x, move.y)
	if not battle.is_over():
		_make_room(battle, side)


# Arquiva Husks para pagar uma lembrança que ainda não cabe no foco.
static func _gain_focus(battle: BattleManager, side: int) -> void:
	while battle.essence[side] < BattleManager.MAX_ESSENCE:
		var gap := -1
		var wants := false
		for i in battle.hands[side].size():
			var card: CardData = battle.hands[side][i]
			if card.is_gap:
				gap = i
			elif card.cost > battle.essence[side]:
				wants = true
		if gap == -1 or not wants or not battle.discard(side, gap):
			return


# Mão cheia não compra: abre espaço arquivando um Husk ou a carta mais barata.
static func _make_room(battle: BattleManager, side: int) -> void:
	if battle.hands[side].size() < BattleManager.MAX_HAND:
		return
	var worst := 0
	for i in battle.hands[side].size():
		var card: CardData = battle.hands[side][i]
		if card.is_gap:
			worst = i
			break
		if card.cost < battle.hands[side][worst].cost:
			worst = i
	battle.discard(side, worst)


# Devolve (carta na mão, gaveta) ou (-1, -1) se nada vale a pena.
static func _best_move(battle: BattleManager, side: int) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_score := 0
	for i in battle.hands[side].size():
		var card: CardData = battle.hands[side][i]
		if card.cost > battle.essence[side]:
			continue
		for lane in Board.LANES:
			if not battle.is_open(side, lane):
				continue
			var score := _score(battle, side, card, lane)
			if score > best_score:
				best = Vector2i(i, lane)
				best_score = score
	return best


# Gaveta vazia pede dano direto; ocupada, vale derrubar, bloquear e sobreviver.
static func _score(battle: BattleManager, side: int, card: CardData, lane: int) -> int:
	var rival := battle.board.get_creature(1 - side, lane)
	var threat := rival != null and rival.data.atk > 0
	if card.is_gap:
		return 2 if threat else 0
	var score := 4 + card.cost
	if rival == null:
		return score + BattleManager.direct_damage(card) * 2
	if BattleManager.damage_against(card, rival.data) >= rival.hp:
		score += 6
	if threat:
		score += 4
		if card.hp > BattleManager.damage_against(rival.data, card):
			score += 3
	return score
