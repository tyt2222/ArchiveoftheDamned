class_name EffectTribute
extends Effect


# Quem recebe o tributo: a aliada aberta de maior ataque, ou -1.
static func heir(battle: BattleManager, side: int) -> int:
	var pick := -1
	for lane in Board.LANES:
		var ally := battle.board.get_creature(side, lane)
		if ally == null or ally.face_down or ally.gilded or ally.data.is_gap:
			continue
		if pick < 0 or ally.data.atk > battle.board.get_creature(side, pick).data.atk:
			pick = lane
	return pick


func on_death(battle: BattleManager, side: int, lane: int) -> void:
	var to := heir(battle, side)
	if to < 0:
		return # sem ninguém a quem servir, cai como qualquer carta
	var ally := battle.board.get_creature(side, to)
	ally.data = ally.data.strengthened(amount)
	ally.hp += amount
	battle.announce(&"fx_tributo", Vector2i(side, lane), Vector2i(side, to), amount, false, battle.fallen)
	battle.logged.emit("O tributo foi pago", side)


func describe() -> String:
	return Idioma.t("Tributo: ao cair, a aliada mais forte ganha +%d de ataque e vida") % amount


func explain() -> String:
	return Idioma.t("Tributo: quando é derrubada, a carta aberta de maior ataque do dono ganha +%d de ataque e de vida.") % amount
