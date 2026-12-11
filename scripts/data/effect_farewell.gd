class_name EffectFarewell
extends Effect


func on_death(battle: BattleManager, side: int, lane: int) -> void:
	battle.draw_by_ability(side, lane, amount)


func describe() -> String:
	return Idioma.t("Despedida: ao cair, compra %d") % amount


func explain() -> String:
	return Idioma.t("Despedida: quando é derrubada, o dono compra %d carta.") % amount
