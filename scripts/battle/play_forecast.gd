class_name PlayForecast
extends RefCounted

# O que acontece se o jogador baixar uma carta ou atacar, sem mexer no duelo.
# Cartas viradas do rival são desconhecidas: a prévia não as entrega.
const GOOD := 1
const NEUTRAL := 0
const BAD := -1


# Baixar `card` aberta na gaveta `lane`.
# {"lines": [[texto, tom], ...], "kills": a carta da frente cai por causa desta jogada}
static func of_summon(battle: BattleManager, card: CardData, lane: int) -> Dictionary:
	var lines: Array = []
	var foe := battle.board.get_creature(BattleManager.ENEMY, lane)
	var kills := false
	var haste := false
	for effect in card.effects:
		if effect is EffectHaste:
			haste = true
		elif effect is EffectSlam and foe != null:
			if foe.face_down:
				lines.append([Idioma.t("Estrondo: %d na carta virada") % effect.amount, GOOD])
			elif effect.amount >= foe.hp:
				kills = true
				lines.append([Idioma.t("Estrondo derruba %s") % Idioma.t(foe.data.title), GOOD])
			else:
				lines.append([Idioma.t("Estrondo: %d em %s") % [effect.amount, Idioma.t(foe.data.title)], GOOD])
		elif effect is EffectBurn:
			lines.append([Idioma.t("O rival esquece %d") % effect.amount, GOOD])
		elif effect is EffectDraw:
			var left: int = battle.decks[BattleManager.PLAYER].size()
			if left > 0 and left <= effect.amount and battle.revive_pool.is_empty():
				lines.append(["Compra a última carta: você perde", BAD])
			else:
				lines.append([Idioma.t("Você compra %d") % effect.amount, GOOD])
		elif effect is EffectComfort:
			lines.append([Idioma.t("Cura as suas outras em %d") % effect.amount, GOOD])
		elif effect is EffectRain:
			lines.append([Idioma.t("Todo turno o rival esquece %d") % effect.amount, GOOD])

	if card.atk <= 0:
		lines.append(["Ela não ataca", NEUTRAL])
	elif haste:
		lines.append(["Já pode atacar", GOOD])
	else:
		lines.append(["Ataca a partir do próximo turno", NEUTRAL])

	for other in Board.LANES:
		var threat := battle.board.get_creature(BattleManager.ENEMY, other)
		if threat == null or threat.face_down or (kills and other == lane):
			continue
		if threat.data.atk > 0 and battle.hit(threat.data, card) >= card.hp:
			lines.append([Idioma.t("Em ataque, cai para %s") % Idioma.t(threat.data.title), BAD])
			break
	return {"lines": lines, "kills": kills}


# Baixar um terreno.
static func of_terrain(battle: BattleManager, card: CardData) -> Dictionary:
	var lines: Array = []
	for effect in card.effects:
		lines.append([effect.explain(), NEUTRAL])
	if battle.terrain != null:
		lines.append([Idioma.t("Toma o lugar de %s") % Idioma.t(battle.terrain.title), NEUTRAL])
	return {"lines": lines, "kills": false}


# Atacar `target` (gaveta rival ou BattleManager.DIRECT) com a sua carta da gaveta `lane`.
# {"lines": [...], "kills": o alvo cai, "dies": a sua carta cai}
static func of_attack(battle: BattleManager, lane: int, target: int) -> Dictionary:
	var mine := battle.board.get_creature(BattleManager.PLAYER, lane)
	if target == BattleManager.DIRECT:
		return {"lines": [[Idioma.t("Apaga %d do monte rival") % battle.direct_hit(mine.data), GOOD]], "kills": false, "dies": false}
	var foe := battle.board.get_creature(BattleManager.ENEMY, target)
	if foe.face_down:
		return {"lines": [["Carta virada: desconhecida", NEUTRAL]], "kills": false, "dies": false}
	var lines: Array = []
	var damage := battle.hit(mine.data, foe.data)
	var kills := damage >= foe.hp
	var dies := false
	if kills:
		lines.append([Idioma.t("Derruba %s") % Idioma.t(foe.data.title), GOOD])
	else:
		lines.append([Idioma.t("Causa %d em %s (fica com %d)") % [damage, Idioma.t(foe.data.title), foe.hp - damage], NEUTRAL])
	var open := foe.position == Creature.Position.ATAQUE
	if kills and damage > foe.hp and (open or BattleManager.pierces(mine.data)):
		lines.append([Idioma.t("O rival esquece %d") % (damage - foe.hp), GOOD])
	if not open:
		lines.append(["Em defesa: não revida", NEUTRAL])
	else:
		var counter := battle.hit(foe.data, mine.data)
		dies = counter >= mine.hp
		if dies:
			lines.append([Idioma.t("%s cai no revide") % Idioma.t(mine.data.title), BAD])
		elif counter > 0:
			lines.append([Idioma.t("Revide: você fica com %d") % (mine.hp - counter), NEUTRAL])
	return {"lines": lines, "kills": kills, "dies": dies}
