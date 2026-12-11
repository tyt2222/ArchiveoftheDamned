class_name EffectAmbush
extends Effect


func on_flip(battle: BattleManager, side: int, lane: int, cause_lane: int) -> void:
	if cause_lane >= 0:
		battle.strike(&"emboscada", Vector2i(side, lane), Vector2i(1 - side, cause_lane), amount)


func describe() -> String:
	return Idioma.t("Emboscada: %d de dano em quem atacar") % amount


func explain() -> String:
	return Idioma.t("Emboscada: se for atacada enquanto está virada, causa %d de dano em quem atacou.") % amount
