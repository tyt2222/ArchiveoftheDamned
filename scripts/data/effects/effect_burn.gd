class_name EffectBurn
extends Effect


func on_summon(battle: BattleManager, side: int, lane: int) -> void:
	battle.announce(&"susto", Vector2i(side, lane), Vector2i(1 - side, -1), amount)
	battle.wound(1 - side, amount)


func describe() -> String:
	return Idioma.t("Susto: %d de dano na mão do rival") % amount


func explain() -> String:
	return Idioma.t("Susto: ao entrar ou ser revelada, causa %d de dano na mão do rival.") % amount
