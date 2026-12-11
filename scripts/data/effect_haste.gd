class_name EffectHaste
extends Effect


func on_summon(battle: BattleManager, side: int, lane: int) -> void:
	battle.board.get_creature(side, lane).can_attack = true


func describe() -> String:
	return Idioma.t("Embalo: ataca na hora")


func explain() -> String:
	return Idioma.t("Embalo: se entrar aberta, já pode atacar no mesmo turno.")
