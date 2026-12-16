class_name EffectMarrow
extends Effect


func on_death(battle: BattleManager, side: int, lane: int) -> void:
	battle.announce(&"fx_osso", Vector2i(side, lane), Vector2i(side, lane), 0, false, battle.fallen)
	battle.announce(&"susto", Vector2i(side, lane), Vector2i(1 - side, -1), amount, false, battle.fallen)
	battle.burn(1 - side, amount)


func describe() -> String:
	return Idioma.t("Tutano: ao cair, o rival esquece %d") % amount


func explain() -> String:
	return Idioma.t("Tutano: quando é derrubada, o adversário perde %d cartas do monte.") % amount
