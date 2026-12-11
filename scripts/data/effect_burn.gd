class_name EffectBurn
extends Effect


func on_summon(battle: BattleManager, side: int, _lane: int) -> void:
	battle.burn(1 - side, amount)


func describe() -> String:
	return "Susto: o rival esquece %d" % amount


func explain() -> String:
	return "Susto: quando entra aberta ou é revelada, o adversário perde %d carta do monte." % amount
