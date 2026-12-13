class_name EffectRain
extends Effect


func on_turn_start(battle: BattleManager, side: int, lane: int) -> void:
	battle.announce(&"garoa", Vector2i(side, lane), Vector2i(1 - side, -1), amount)
	battle.burn(1 - side, amount)


func describe() -> String:
	return Idioma.t("Garoa: apaga %d por turno") % amount


func explain() -> String:
	return Idioma.t("Garoa: no começo de cada turno do dono, o adversário perde %d carta do monte.") % amount
