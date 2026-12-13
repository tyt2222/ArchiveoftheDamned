class_name EffectSlam
extends Effect


func on_summon(battle: BattleManager, side: int, lane: int) -> void:
	battle.strike(&"estrondo", Vector2i(side, lane), Vector2i(1 - side, lane), amount)


func describe() -> String:
	return Idioma.t("Estrondo: %d de dano à frente") % amount


func explain() -> String:
	return Idioma.t("Estrondo: quando entra aberta ou é revelada, causa %d de dano na carta da frente.") % amount
