class_name EffectDraw
extends Effect


func on_summon(battle: BattleManager, side: int, _lane: int) -> void:
	battle.draw_cards(side, amount)


func describe() -> String:
	return "Eco: compra %d carta" % amount
