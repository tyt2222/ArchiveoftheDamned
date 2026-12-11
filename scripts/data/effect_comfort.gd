class_name EffectComfort
extends Effect


func on_summon(battle: BattleManager, side: int, lane: int) -> void:
	for other in Board.LANES:
		var creature := battle.board.get_creature(side, other)
		if other != lane and creature != null:
			creature.hp = mini(creature.hp + amount, creature.data.hp)


func describe() -> String:
	return "Calor: cura os outros em %d" % amount


func explain() -> String:
	return "Calor: quando entra aberta ou é revelada, cura em %d as outras cartas do mesmo lado." % amount
