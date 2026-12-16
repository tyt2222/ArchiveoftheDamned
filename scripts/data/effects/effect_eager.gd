class_name EffectEager
extends Effect


func on_summon(battle: BattleManager, side: int, lane: int) -> void:
	battle.board.get_creature(side, lane).turns_alive = Creature.TURNS_TO_EVOLVE - 1


func describe() -> String:
	return Idioma.t("Ansiosa: evolui em 1 turno")


func explain() -> String:
	return Idioma.t("Ansiosa: evolui no turno seguinte, em vez de esperar dois.")
