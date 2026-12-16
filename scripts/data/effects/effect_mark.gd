class_name EffectMark
extends Effect


static func target(battle: BattleManager, side: int) -> int:
	var pick := -1
	for lane in Board.LANES:
		var foe := battle.board.get_creature(1 - side, lane)
		if foe == null or foe.marked or foe.gilded or foe.data.is_gap:
			continue
		if pick < 0 or foe.data.atk > battle.board.get_creature(1 - side, pick).data.atk:
			pick = lane
	return pick


func on_cast(battle: BattleManager, side: int) -> void:
	var lane := target(battle, side)
	if lane >= 0:
		var foe := battle.board.get_creature(1 - side, lane)
		foe.marked = true
		battle.announce(&"fx_marca", Vector2i(side, lane), Vector2i(1 - side, lane), 0)
		battle.logged.emit("%s está marcada" % foe.data.title, side)


func ai_value(battle: BattleManager, side: int) -> int:
	return 6 if target(battle, side) >= 0 else -1000


func describe() -> String:
	return Idioma.t("Contrato: a carta rival mais forte leva +1 de dano")


func explain() -> String:
	return Idioma.t("Contrato: magia. A carta de maior ataque do adversário fica marcada e leva 1 de dano a mais de qualquer fonte.")
