class_name EnemyAI
extends RefCounted

# IA simples: joga a carta mais cara que puder; Lacunas só para bloquear.


static func play_turn(battle: BattleManager) -> void:
	var side := battle.active
	_gain_focus(battle, side)
	while not battle.is_over():
		var index := _best_card(battle, side)
		if index == -1:
			break
		var lane := _best_lane(battle, side)
		battle.play_card(side, index, lane)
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


static func _best_card(battle: BattleManager, side: int) -> int:
	var lane := _best_lane(battle, side)
	if lane == -1:
		return -1
	var threatened := _is_threatened(battle, side, lane)
	var best := -1
	var best_cost := -1
	for i in battle.hands[side].size():
		var card: CardData = battle.hands[side][i]
		if card.is_gap and not threatened:
			continue
		if card.cost <= battle.essence[side] and card.cost > best_cost:
			best = i
			best_cost = card.cost
	return best


# Prefere a gaveta livre que está sob ataque.
static func _best_lane(battle: BattleManager, side: int) -> int:
	var best := -1
	for lane in Board.LANES:
		if not battle.board.is_free(side, lane):
			continue
		if _is_threatened(battle, side, lane):
			return lane
		if best == -1:
			best = lane
	return best


static func _is_threatened(battle: BattleManager, side: int, lane: int) -> bool:
	var rival := battle.board.get_creature(1 - side, lane)
	return rival != null and rival.data.atk > 0
