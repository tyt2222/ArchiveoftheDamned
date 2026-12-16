class_name EffectBanquet
extends Effect


# A mais fraca (de menos vida) da própria mesa vira o banquete.
static func weakest(battle: BattleManager, side: int) -> int:
	var pick := -1
	for lane in Board.LANES:
		var creature := battle.board.get_creature(side, lane)
		if creature != null and not creature.gilded and (pick < 0 or creature.hp < battle.board.get_creature(side, pick).hp):
			pick = lane
	return pick


# As gavetas de onde se pode escolher o sacrifício.
static func offerings(battle: BattleManager, side: int) -> Array:
	var lanes: Array = []
	for lane in Board.LANES:
		var creature := battle.board.get_creature(side, lane)
		if creature != null and not creature.gilded:
			lanes.append(lane)
	return lanes


func on_cast(battle: BattleManager, side: int) -> void:
	var lane := battle.chosen if offerings(battle, side).has(battle.chosen) else weakest(battle, side)
	if lane >= 0:
		battle.announce(&"fx_banquete", Vector2i(side, lane), Vector2i(side, lane), 0, false, battle.board.get_creature(side, lane).data)
		battle.damage_creature(side, lane, battle.board.get_creature(side, lane).hp)
	battle.draw_cards(side, amount, true)


func ai_value(battle: BattleManager, side: int) -> int:
	var lane := weakest(battle, side)
	if lane < 0:
		return -1000
	var creature := battle.board.get_creature(side, lane)
	return 6 if creature.data.is_gap or creature.data.atk <= 1 else -1000


func describe() -> String:
	return Idioma.t("Banquete: sacrifica uma das suas, compra %d") % amount


func explain() -> String:
	return Idioma.t("Banquete: magia. Você escolhe uma carta sua na mesa para sacrificar e compra %d cartas.") % amount
