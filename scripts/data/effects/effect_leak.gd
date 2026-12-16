class_name EffectLeak
extends Effect

const EVERY := 3


func on_turn_start(battle: BattleManager, side: int, _lane: int) -> void:
	if battle.terrain_age % EVERY == 0:
		battle.dripped.emit(amount)
		battle.wound(1 - side, amount)
		battle.wound(side, amount)


func describe() -> String:
	return Idioma.t("Pinga: %d de dano nas duas mãos a cada 3 turnos") % amount


func explain() -> String:
	return Idioma.t("Pinga: a cada 3 turnos, causa %d de dano na mão dos dois jogadores.") % amount
