class_name PlayForecast
extends RefCounted

# O que acontece se o jogador baixar `card` na gaveta `lane`, sem mexer no duelo.
const GOOD := 1
const NEUTRAL := 0
const BAD := -1


# {"lines": [[texto, tom], ...], "kills": a carta da frente cai por causa desta jogada}
static func of(battle: BattleManager, card: CardData, lane: int) -> Dictionary:
	var lines: Array = []
	var foe := battle.board.get_creature(BattleManager.ENEMY, lane)
	var foe_hp := foe.hp if foe != null else 0
	var haste := false
	var kills := false
	# Primeiro, o que as habilidades fazem na hora em que a carta entra.
	for effect in card.effects:
		if effect is EffectHaste:
			haste = true
		elif effect is EffectSlam and foe != null:
			foe_hp -= effect.amount
			if foe_hp <= 0:
				kills = true
				lines.append(["Estrondo derruba %s" % foe.data.title, GOOD])
			else:
				lines.append(["Estrondo: %d em %s" % [effect.amount, foe.data.title], GOOD])
		elif effect is EffectBurn:
			lines.append(["O rival esquece %d" % effect.amount, GOOD])
		elif effect is EffectDraw:
			lines.append(["Você compra %d" % effect.amount, GOOD])
		elif effect is EffectComfort:
			lines.append(["Cura as suas outras em %d" % effect.amount, GOOD])
		elif effect is EffectRain:
			lines.append(["Todo turno o rival esquece %d" % effect.amount, GOOD])

	var facing := foe != null and foe_hp > 0
	var attack := ["Ela não ataca", NEUTRAL]
	var drops_foe := false
	if card.atk > 0:
		if not facing:
			attack = ["Apaga %d do monte rival" % BattleManager.direct_damage(card), GOOD]
		else:
			var damage := BattleManager.damage_against(card, foe.data)
			drops_foe = damage >= foe_hp
			if drops_foe:
				attack = ["Derruba %s" % foe.data.title, GOOD]
			else:
				attack = ["Causa %d em %s (fica com %d)" % [damage, foe.data.title, foe_hp - damage], NEUTRAL]

	var defense: Array = []
	var dies := false
	if facing and foe.data.atk > 0:
		var taken := BattleManager.damage_against(foe.data, card)
		dies = taken >= card.hp
		if dies:
			defense = ["Morre para %s" % foe.data.title, BAD]
		else:
			defense = ["Aguenta %s (fica com %d)" % [foe.data.title, card.hp - taken], NEUTRAL]

	# Com Embalo ela bate antes de apanhar; sem ele, o rival joga primeiro.
	if haste:
		lines.append(["Já: " + attack[0], attack[1]])
		kills = kills or drops_foe
		if not defense.is_empty() and not drops_foe:
			lines.append(["No turno dele: " + defense[0], defense[1]])
	else:
		if not defense.is_empty():
			lines.append(["No turno dele: " + defense[0], defense[1]])
		if not dies:
			lines.append(["No seu: " + attack[0], attack[1]])
	return {"lines": lines, "kills": kills}
