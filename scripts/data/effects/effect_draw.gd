class_name EffectDraw
extends Effect


func on_summon(battle: BattleManager, side: int, lane: int) -> void:
	battle.draw_by_ability(side, lane, amount)


func describe() -> String:
	return Idioma.t("Eco: compra %d carta") % amount


func explain() -> String:
	return Idioma.t("Eco: quando entra aberta ou é revelada, o dono compra %d carta.") % amount
