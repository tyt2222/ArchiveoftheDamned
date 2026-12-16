class_name EnemyAI
extends RefCounted

# IA gulosa: vira e reposiciona o que tem, baixa as melhores cartas e depois ataca.
# Não espia: uma carta virada do adversário é um palpite.
const UNKNOWN_HP := 2
const TERRAIN := -1 # "gaveta" da jogada que baixa um terreno
const CAST := -2 # a jogada que usa uma magia
const ARM := -3 # a jogada que arma uma armadilha
# O jeito de jogar de cada rival: ajustes sobre a IA-base, que o estilo vazio mantém.
# O lado do jogador, nas simulações, sempre joga com a IA-base.
#   noise: sorteio somado à nota de cada jogada        reckless: chance de atacar mesmo sem compensar
#   lazy: chance de nem atacar no turno                 max_attacks: ataques por turno
#   direct: valor de bater no monte (base 50)           prize: peso do custo da carta derrubada (base 1)
#   focus: peso do ataque da carta derrubada            trade: aceita trocar a própria carta por qualquer uma
#   careful: só ataca sem sofrer revide                 open: nunca esconde as cartas, só as Lacunas
#   bluff: chance de esconder a carta mesmo sem motivo  flip_at: nota mínima do ataque para revelar (base 15)
#   turtle: fica em defesa e só se levanta para um ataque com nota maior que esta   atk_love: peso do ataque ao baixar
#   hold: custo mínimo das cartas que baixa (guarda as baratas)  terrain_bonus: nota extra para baixar o terreno
#   trick: nota extra para usar magias e armar armadilhas
const STYLES := {
	# Criança: joga por impulso, esquece de atacar e às vezes ataca sem pensar.
	&"menino": {"noise": 4, "reckless": 0.2, "lazy": 0.1, "open": true, "direct": 60},
	# Oportunista: esconde cartas, só ataca sem risco e persegue as lembranças mais caras.
	&"gatuno": {"prize": 12, "bluff": 0.5, "trick": 3},
	# Voraz: baixa tudo aberto, troca de carta sem medo e vai direto no monte.
	&"faminto": {"trade": true, "direct": 80, "atk_love": 2, "open": true},
	# Muralha: fica em defesa, esconde tudo e só ataca para derrubar sem perder, uma carta por turno.
	&"desenterrado": {"turtle": 12, "flip_at": 15, "bluff": 0.3, "direct": 40, "max_attacks": 3, "trick": 4},
	# Dona do jogo: guarda as cartas baratas, abre com o terreno e só ataca quando não paga nada.
	&"nobre": {"hold": 2, "terrain_bonus": 12, "prize": 8, "careful": true, "trick": 2},
	# Caçadora: baixa aberto e foca sempre a carta mais forte do adversário.
	&"mercenaria": {"focus": 12, "atk_love": 1, "open": true, "direct": 40},
	# Titereiro: joga com calma, esconde cartas e só ataca quando não perde nada.
	&"marionetista": {"focus": 12, "atk_love": 1, "open": true, "direct": 40, "trick": 4},
}


# O ajuste `key` do estilo do rival; os outros lados e rivais sem estilo ficam com `fallback`.
static func _k(battle: BattleManager, side: int, key: String, fallback: Variant) -> Variant:
	if side != BattleManager.ENEMY:
		return fallback
	return STYLES.get(battle.ai_style, {}).get(key, fallback)


# Fase principal. Os ataques vêm depois, um por vez, com next_attack().
static func play_turn(battle: BattleManager) -> void:
	var side := battle.active
	# casts e armed contam o que a IA usou; moves, tudo o que ela jogou, na ordem, para a mão do rival mostrar do mesmo jeito.
	battle.ai_memory = {"attacks": 0, "rested": randf() < float(_k(battle, side, "lazy", 0.0)), "casts": [], "armed": false, "moves": []}
	var moves: Array = battle.ai_memory["moves"]
	_gain_focus(battle, side)
	_flip_cards(battle, side)
	_set_positions(battle, side)
	while not battle.is_over():
		var move := _best_move(battle, side)
		if move.is_empty():
			break
		if move[1] == TERRAIN:
			if battle.play_terrain(side, move[0]):
				moves.append({"kind": &"terrain"})
		elif move[1] == CAST:
			var spell: CardData = battle.hands[side][move[0]]
			var held: int = battle.hands[side].size()
			if battle.cast(side, move[0]):
				battle.ai_memory["casts"].append(spell)
				moves.append({"kind": &"cast", "card": spell, "cast": battle.casts, "drawn": battle.hands[side].size() - held + 1})
		elif move[1] == ARM:
			if battle.arm(side, move[0]):
				battle.ai_memory["armed"] = true
				moves.append({"kind": &"arm"})
		else:
			var there := _creatures(battle, side)
			if battle.play_card(side, move[0], move[1], move[2]):
				for creature in _creatures(battle, side):
					if not there.has(creature):
						moves.append({"kind": &"place", "creature": creature})
	if not battle.is_over():
		_make_room(battle, side)


static func _creatures(battle: BattleManager, side: int) -> Array:
	return range(Board.LANES).map(func(lane: int) -> Creature: return battle.board.get_creature(side, lane)) \
			.filter(func(creature: Creature) -> bool: return creature != null)


# O melhor ataque disponível como [gaveta, alvo], ou [] se nenhum compensa.
static func next_attack(battle: BattleManager) -> Array:
	var side := battle.active
	if battle.ai_memory.get("rested", false) or battle.ai_memory.get("attacks", 0) >= int(_k(battle, side, "max_attacks", 99)):
		return []
	var best: Array = []
	var best_score := 0
	var all: Array = []
	for lane in Board.LANES:
		for target in battle.attack_targets(lane):
			var attacker := battle.board.get_creature(side, lane)
			var score := _attack_score(battle, side, attacker.data, attacker.hp, target)
			if attacker.data.atk > 0:
				all.append([lane, target])
			if score > best_score:
				best = [lane, target]
				best_score = score
	# Quem age sem pensar ataca de vez em quando mesmo sem compensar, uma vez por turno.
	if best.is_empty() and not all.is_empty() and not battle.ai_memory.get("rash", false) \
			and randf() < float(_k(battle, side, "reckless", 0.0)):
		battle.ai_memory["rash"] = true
		best = all[randi() % all.size()]
	if not best.is_empty():
		battle.ai_memory["attacks"] = battle.ai_memory.get("attacks", 0) + 1
	return best


# Quanto vale atacar o alvo; zero ou menos não compensa.
static func _attack_score(battle: BattleManager, side: int, card: CardData, hp: int, target: int) -> int:
	if card.atk <= 0:
		return 0
	if target == BattleManager.DIRECT:
		return int(_k(battle, side, "direct", 50)) + battle.direct_hit(card)
	var foe := battle.board.get_creature(1 - side, target)
	if foe.face_down:
		return 15 if card.atk >= UNKNOWN_HP else 5
	var damage := battle.hit(card, foe.data)
	var open := foe.position == Creature.Position.ATAQUE
	var counter := battle.hit(foe.data, card) if open else 0
	var kills := damage >= foe.hp
	var dies := counter >= hp
	var overflow := damage - foe.hp if kills and (open or BattleManager.pierces(card)) else 0
	var careful: bool = _k(battle, side, "careful", false)
	if kills and not dies:
		return 100 + overflow * 5 + foe.data.cost * int(_k(battle, side, "prize", 1)) + foe.data.atk * int(_k(battle, side, "focus", 0))
	if kills:
		if careful:
			return 0
		if _k(battle, side, "trade", false):
			return 30 + overflow + foe.data.atk
		return 30 + overflow if foe.data.cost >= card.cost or overflow >= 2 else 0
	if dies or damage <= 0 or damage < counter or (careful and counter > 0):
		return 0
	return 10 + damage + foe.data.atk * int(_k(battle, side, "focus", 0))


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
	return attack >= int(_k(battle, side, "flip_at", 15))


# Quem morreria aberto se defende; quem tem um bom ataque se levanta.
static func _set_positions(battle: BattleManager, side: int) -> void:
	for lane in Board.LANES:
		if not battle.can_change_position(side, lane):
			continue
		var creature := battle.board.get_creature(side, lane)
		var attack := _best_attack_score(battle, side, creature.data, creature.hp)
		# A muralha só se levanta para derrubar sem perder nada.
		var bar := int(_k(battle, side, "turtle", 0))
		if creature.position == Creature.Position.ATAQUE:
			if (attack <= 0 and _would_die(battle, side, creature.data, creature.hp)) or attack < bar:
				battle.change_position(side, lane)
		elif attack > bar:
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
		if card.is_spell or card.is_trap:
			var trick := _spell_score(battle, side, card) if card.is_spell else _trap_score(battle, side)
			var can := battle.can_cast(side, i) if card.is_spell else battle.can_arm(side, i)
			if can and trick > best_score:
				best = [i, CAST if card.is_spell else ARM, false]
				best_score = trick
			continue
		# Quem guarda as cartas baratas só as baixa com a mão cheia.
		if not card.is_gap and not card.is_terrain and card.cost < int(_k(battle, side, "hold", 0)) \
				and battle.hands[side].size() < BattleManager.MAX_HAND:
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
			if score > 0:
				score += randi() % (int(_k(battle, side, "noise", 0)) + 1)
			if score > best_score:
				best = [i, lane, _should_hide(battle, side, card, lane)]
				best_score = score
	return best


# Magia: quem compra cartas vale se a mão ainda tem lugar para elas; as outras valem pouco, mas valem.
static func _spell_score(battle: BattleManager, side: int, card: CardData) -> int:
	var score := 3
	for effect in card.effects:
		var worth: int = effect.ai_value(battle, side)
		if worth <= -100:
			return 0
		score += worth
		if effect is EffectDraft:
			score += effect.amount
	return score + int(_k(battle, side, "trick", 0))


# Armadilha: só vale a pena havendo uma carta do rival que possa atacar; uma só por vez.
static func _trap_score(battle: BattleManager, side: int) -> int:
	if battle.traps[side] != null:
		return 0
	var foes := 0
	for lane in Board.LANES:
		if battle.board.get_creature(1 - side, lane) != null:
			foes += 1
	return (6 if foes > 0 else 2) + int(_k(battle, side, "trick", 0))


# O terreno vale para os dois: só compensa para quem tem mais cartas na mesa.
# Havendo um, trocar gasta foco à toa.
static func _terrain_score(battle: BattleManager, side: int) -> int:
	if battle.terrain != null:
		return 0
	var bonus := int(_k(battle, side, "terrain_bonus", 0))
	var lead := 0
	for lane in Board.LANES:
		if battle.board.get_creature(side, lane) != null:
			lead += 1
		if battle.board.get_creature(1 - side, lane) != null:
			lead -= 1
	return (7 if lead > 0 else 3) + bonus


# Lacunas só para segurar golpes. A gaveta só importa para o Estrondo.
static func _score(battle: BattleManager, side: int, card: CardData, lane: int) -> int:
	if card.is_gap:
		return 2 if _has_attackers(battle, side) else 0
	var score := 4 + card.cost + card.atk * int(_k(battle, side, "atk_love", 0))
	for effect in card.effects:
		var worth: int = effect.ai_value(battle, side)
		if worth <= -100:
			return 0
		score += worth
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
	if _k(battle, side, "open", false):
		return false
	if randf() < float(_k(battle, side, "bluff", 0.0)):
		return true
	if not _would_die(battle, side, card, card.hp):
		return false
	if _has_effect(card, EffectHaste) and _best_attack_score(battle, side, card, card.hp) > 0:
		return false
	var front := battle.board.get_creature(1 - side, lane)
	for effect in card.effects:
		if effect is EffectSlam and front != null and not front.face_down and effect.amount >= front.hp:
			return false
	return true
