class_name EffectThread
extends Effect


func on_summon(battle: BattleManager, side: int, _lane: int) -> void:
	if side == BattleManager.ENEMY:
		battle.hang_string()


func ai_value(battle: BattleManager, _side: int) -> int:
	return 4 if battle.rule == &"fios" else 0


func describe() -> String:
	return Idioma.t("Carretel: prende já um fio")


func explain() -> String:
	return Idioma.t("Carretel: quando entra, desce um fio na carta mais forte do jogador, que passa para o lado dele no turno seguinte.")
