class_name EnemyAI
extends RefCounted

# IA gulosa: vira e reposiciona o que tem, baixa as melhores cartas e depois ataca.
# Não espia: uma carta virada do adversário é um palpite.
const UNKNOWN_HP := 2
const TERRAIN := -1 # "gaveta" da jogada que baixa um terreno


# Fase principal. Os ataques vêm depois, um por vez, com next_attack().
static func play_turn(battle: BattleManager) -> void:
	var side := battle.active
	_gain_focus(battle, side)
	_flip_cards(battle, side)
	_set_positions(battle, side)
	while not battle.is_over():
		var move := _best_move(battle, side)
		if move.is_empty():
			break
		if move[1] == TERRAIN:
			battle.play_terrain(side, move[0])
		else:
			battle.play_card(side, move[0], move[1], move[2])
	if not battle.is_over():
		_make_room(battle, side)


# O melhor ataque disponível como [gaveta, alvo], ou [] se nenhum compensa.
static func next_attack(battle: BattleManager) -> Array:
	var side := battle.active
	var best: Array = []
	var best_score := 0
	for lane in Board.LANES:
		for target in battle.attack_targets(lane):
			var attacker := battle.board.get_creature(side, lane)
			var score := _attack_score(battle, side, attacker.data, attacker.hp, target)
			if score > best_score:
				best = [lane, target]
				best_score = score
	return best


# Quanto vale atacar o alvo; zero ou menos não compensa.
static func _attack_score(battle: BattleManager, side: int, card: CardData, hp: int, target: int) -> int:
	if card.atk <= 0:
		return 0
	if target == BattleManager.DIRECT:
		return 50 + battle.direct_hit(card)
	var foe := battle.board.get_creature(1 - side, target)
	if foe.face_down:
		return 15 if card.atk >= UNKNOWN_HP else 5
	var damage := battle.hit(card, foe.data)
	var open := foe.position == Creature.Position.ATAQUE
	var counter := battle.hit(foe.data, card) if open else 0
	var kills := damage >= foe.hp
	var dies := counter >= hp
	var overflow := damage - foe.hp if kills and (open or BattleManager.pierces(card)) else 0
	if kills and not dies:
		return 100 + overflow * 5 + foe.data.cost
	if kills:
		return 30 + overflow if foe.data.cost >= card.cost or overflow >= 2 else 0
	if dies or damage <= 0 or damage < counter:
		return 0
	return 10 + damage


static func _best_attack_score(battle: BattleManager, side: int, card: CardData, hp: int) -> int:
	var best := 0
	var empty := true
	for lane in Board.LANES:
		if battle.board.get_creature(1 - side, lane) != null:
			empty = false
			best = maxi(best, _attack_score(battle, side, card, hp, lane))
	return _attack_score(battle, side, card, hp, BattleManager.DIRECT) if empty else best


# Alguma carta aberta do adversário derrubaria esta?
static func _would_die(battle: BattleManager, side: int, card: CardData, hp: int) -> bool:
	for lane in Board.LANES:
		var foe := battle.board.get_creature(1 - side, lane)
		if foe != null and not foe.face_down and foe.data.atk > 0 \
				and battle.hit(foe.data, card) >= hp:
			return true
	return false


static func _has_attackers(battle: BattleManager, side: int) -> bool:
	for lane in Board.LANES:
		var foe := battle.board.get_creature(1 - side, lane)
		if foe != null and (foe.face_down or foe.data.atk > 0):
			return true
	return false


static func _has_effect(card: CardData, kind: Script) -> bool:
	return card.effects.any(func(effect: Effect) -> bool: return effect.get_script() == kind)


static func _flip_cards(battle: BattleManager, side: int) -> void:
	for lane in Board.LANES:
		if battle.can_flip(side, lane) and _worth_flipping(battle, side, lane):
			battle.flip(side, lane)


static func _worth_flipping(battle: BattleManager, side: int, lane: int) -> bool:
	var creature := battle.board.get_creature(side, lane)
	var card := creature.data
	var attack := _best_attack_score(battle, side, card, creature.hp)
	# A emboscada vale mais escondida, a não ser que o monte do rival esteja exposto.
	if _has_effect(card, EffectAmbush):
		return attack >= 50
	if _has_effect(card, EffectBurn) or _has_effect(card, EffectDraw):
		return true
	if _has_effect(card, EffectSlam) and battle.board.get_creature(1 - side, lane) != null:
		return true
	return attack >= 15


# Quem morreria aberto se defende; quem tem um bom ataque se levanta.
static func _set_positions(battle: BattleManager, side: int) -> void:
	for lane in Board.LANES:
		if not battle.can_change_position(side, lane):
			continue
		var creature := battle.board.get_creature(side, lane)
		var attack := _best_attack_score(battle, side, creature.data, creature.hp)
		if creature.position == Creature.Position.ATAQUE:
			if attack <= 0 and _would_die(battle, side, creature.data, creature.hp):
				battle.change_position(side, lane)
		elif attack > 0:
			battle.change_position(side, lane)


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


# Devolve [carta na mão, gaveta, virada] ou [] se nada vale a pena.
static func _best_move(battle: BattleManager, side: int) -> Array:
	var best: Array = []
	var best_score := 0
	for i in battle.hands[side].size():
		var card: CardData = battle.hands[side][i]
		if card.cost > battle.essence[side]:
			continue
		if card.is_terrain:
			# Só quando não há nenhum: trocar um pelo outro gasta foco à toa.
			var worth := _terrain_score(battle, side)
			if worth > best_score:
				best = [i, TERRAIN, false]
				best_score = worth
			continue
		for lane in Board.LANES:
			if not battle.is_open(side, lane):
				continue
			var score := _score(battle, side, card, lane)
			if score > best_score:
				best = [i, lane, _should_hide(battle, side, card, lane)]
				best_score = score
	return best


# O terreno vale para os dois: só compensa para quem tem mais cartas na mesa.
# Havendo um, trocar gasta foco à toa.
static func _terrain_score(battle: BattleManager, side: int) -> int:
	if battle.terrain != null:
		return 0
	var lead := 0
	for lane in Board.LANES:
		if battle.board.get_creature(side, lane) != null:
			lead += 1
		if battle.board.get_creature(1 - side, lane) != null:
			lead -= 1
	return 7 if lead > 0 else 3


# Lacunas só para segurar golpes. A gaveta só importa para o Estrondo.
static func _score(battle: BattleManager, side: int, card: CardData, lane: int) -> int:
	if card.is_gap:
		return 2 if _has_attackers(battle, side) else 0
	var score := 4 + card.cost
	var front := battle.board.get_creature(1 - side, lane)
	if front != null and _has_effect(card, EffectSlam):
		score += 3
		for effect in card.effects:
			if effect is EffectSlam and not front.face_down and effect.amount >= front.hp:
				score += 3
	return score


# Vira para baixo o que prepara emboscada ou morreria se entrasse aberto.
static func _should_hide(battle: BattleManager, side: int, card: CardData, lane: int) -> bool:
	if card.is_gap:
		return true
	if _has_effect(card, EffectAmbush):
		return _has_attackers(battle, side)
	if not _would_die(battle, side, card, card.hp):
		return false
	if _has_effect(card, EffectHaste) and _best_attack_score(battle, side, card, card.hp) > 0:
		return false
	var front := battle.board.get_creature(1 - side, lane)
	for effect in card.effects:
		if effect is EffectSlam and front != null and not front.face_down and effect.amount >= front.hp:
			return false
	return true
