class_name EffectRain
extends Effect


func on_turn_start(battle: BattleManager, side: int, _lane: int) -> void:
	battle.burn(1 - side, amount)


func describe() -> String:
	return "Drizzle: erases %d per turn" % amount
