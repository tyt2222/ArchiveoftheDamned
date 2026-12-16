class_name EffectBury
extends Effect


func on_attacked(battle: BattleManager, _side: int, attacker_side: int, attacker_lane: int, _target: int) -> bool:
	var attacker := battle.board.get_creature(attacker_side, attacker_lane)
	if attacker != null:
		attacker.buried = amount
		attacker.stuck = true
		battle.announce(&"fx_terra", Vector2i(attacker_side, attacker_lane), Vector2i(attacker_side, attacker_lane), amount)
	return false


func describe() -> String:
	return Idioma.t("Cova: quem atacar não ataca no turno seguinte")


func explain() -> String:
	return Idioma.t("Cova: armadilha. Quem atacar fica enterrado e não pode atacar no próximo turno.")
