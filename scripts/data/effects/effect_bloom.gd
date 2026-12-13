class_name EffectBloom
extends Effect


func on_turn_start(battle: BattleManager, side: int, _lane: int) -> void:
	for lane in Board.LANES:
		var creature := battle.board.get_creature(side, lane)
		if creature != null:
			var healed := mini(creature.hp + amount, creature.data.hp) - creature.hp
			if healed > 0:
				creature.hp += healed
				battle.bloomed.emit(side, lane, healed)


func describe() -> String:
	return Idioma.t("Canteiro: cura em %d quem começa o turno") % amount


func explain() -> String:
	return Idioma.t("Canteiro: no começo de cada turno, cura %d nas cartas de quem vai jogar.") % amount
