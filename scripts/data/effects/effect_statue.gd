class_name EffectStatue
extends Effect


func on_cast(battle: BattleManager, side: int) -> void:
	battle.gild_one(side, BattleManager.FROM_SPELL)


func ai_value(battle: BattleManager, side: int) -> int:
	for lane in Board.LANES:
		var foe := battle.board.get_creature(1 - side, lane)
		if foe != null and foe.gilded:
			return -1000
		if foe != null and not foe.data.is_gap:
			return 6
	return -1000


func describe() -> String:
	return Idioma.t("Estátua: transforma em ouro uma carta do adversário")


func explain() -> String:
	return Idioma.t("Estátua: magia. Uma carta do adversário, ao acaso, vira ouro: mantém a vida, mas não ataca nem usa a habilidade.")
