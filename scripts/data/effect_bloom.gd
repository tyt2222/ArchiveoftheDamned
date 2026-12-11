class_name EffectBloom
extends Effect


func on_turn_start(battle: BattleManager, side: int, _lane: int) -> void:
	for lane in Board.LANES:
		var creature := battle.board.get_creature(side, lane)
		if creature != null:
			creature.hp = mini(creature.hp + amount, creature.data.hp)


func describe() -> String:
	return "Canteiro: cura em %d quem começa o turno" % amount


func explain() -> String:
	return "Canteiro: no começo de cada turno, cura %d nas cartas de quem vai jogar." % amount
