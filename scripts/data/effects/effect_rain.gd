class_name EffectRain
extends Effect


func on_turn_start(battle: BattleManager, side: int, lane: int) -> void:
	battle.announce(&"garoa", Vector2i(side, lane), Vector2i(1 - side, -1), amount)
	battle.wound(1 - side, amount)


func describe() -> String:
	return Idioma.t("Garoa: %d de dano na mão do rival por turno") % amount


func explain() -> String:
	return Idioma.t("Garoa: no começo de cada turno seu, causa %d de dano na mão do rival.") % amount
