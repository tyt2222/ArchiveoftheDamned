class_name EffectAmbush
extends Effect


func on_flip(battle: BattleManager, side: int, _lane: int, cause_lane: int) -> void:
	if cause_lane >= 0:
		battle.damage_creature(1 - side, cause_lane, amount)


func describe() -> String:
	return "Emboscada: %d de dano em quem atacar" % amount


func explain() -> String:
	return "Emboscada: se for atacada enquanto está virada, causa %d de dano em quem atacou." % amount
