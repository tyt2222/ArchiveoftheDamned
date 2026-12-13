class_name EffectLeak
extends Effect

const EVERY := 3


func on_turn_start(battle: BattleManager, side: int, _lane: int) -> void:
	if battle.terrain_age % EVERY == 0:
		battle.dripped.emit(amount)
		battle.burn(1 - side, amount)
		battle.burn(side, amount)


func describe() -> String:
	return Idioma.t("Pinga: os dois perdem %d a cada 3 turnos") % amount


func explain() -> String:
	return Idioma.t("Pinga: a cada 3 turnos, os dois lados perdem %d carta do monte.") % amount
