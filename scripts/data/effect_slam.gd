class_name EffectSlam
extends Effect


func on_summon(battle: BattleManager, side: int, lane: int) -> void:
	battle.damage_creature(1 - side, lane, amount)


func describe() -> String:
	return "Slam: %d damage ahead" % amount
