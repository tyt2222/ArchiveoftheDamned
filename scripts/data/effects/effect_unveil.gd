class_name EffectUnveil
extends Effect


func on_cast(battle: BattleManager, _side: int) -> void:
	battle.reveal_all()


func ai_value(battle: BattleManager, side: int) -> int:
	var hidden := 0
	for lane in Board.LANES:
		var foe := battle.board.get_creature(1 - side, lane)
		var mine := battle.board.get_creature(side, lane)
		if foe != null and foe.face_down:
			hidden += 1
		if mine != null and mine.face_down:
			hidden -= 1
	return 5 if hidden > 0 else -1000


func describe() -> String:
	return Idioma.t("Gazua: vira todas as cartas")


func explain() -> String:
	return Idioma.t("Gazua: magia. Todas as cartas viradas da mesa, dos dois lados, são reveladas sem ativar o efeito delas.")
