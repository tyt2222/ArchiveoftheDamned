class_name EffectHaste
extends Effect


func on_summon(battle: BattleManager, side: int, lane: int) -> void:
	battle.board.get_creature(side, lane).can_attack = true


func describe() -> String:
	return "Embalo: ataca na hora"


func explain() -> String:
	return "Embalo: ataca já no turno em que entra, sem esperar o próximo."
