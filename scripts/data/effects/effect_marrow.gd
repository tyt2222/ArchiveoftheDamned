class_name EffectMarrow
extends Effect


func on_death(battle: BattleManager, side: int, lane: int) -> void:
	battle.announce(&"fx_osso", Vector2i(side, lane), Vector2i(side, lane), 0, false, battle.fallen)
	battle.announce(&"susto", Vector2i(side, lane), Vector2i(1 - side, -1), amount, false, battle.fallen)
	battle.wound(1 - side, amount)


func describe() -> String:
	return Idioma.t("Tutano: ao ser destruída, %d de dano na mão do rival") % amount


func explain() -> String:
	return Idioma.t("Tutano: ao ser destruída, causa %d de dano na mão do rival.") % amount
