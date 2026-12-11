class_name EffectBurn
extends Effect


func on_summon(battle: BattleManager, side: int, lane: int) -> void:
	battle.announce(&"susto", Vector2i(side, lane), Vector2i(1 - side, -1), amount)
	battle.burn(1 - side, amount)


func describe() -> String:
	return Idioma.t("Susto: o rival esquece %d") % amount


func explain() -> String:
	return Idioma.t("Susto: quando entra aberta ou é revelada, o adversário perde %d carta do monte.") % amount
