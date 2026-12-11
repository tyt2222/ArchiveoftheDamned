class_name EffectComfort
extends Effect


func on_summon(battle: BattleManager, side: int, lane: int) -> void:
	for other in Board.LANES:
		var creature := battle.board.get_creature(side, other)
		if other != lane and creature != null:
			var healed := mini(creature.hp + amount, creature.data.hp) - creature.hp
			if healed > 0:
				creature.hp += healed
				battle.announce(&"cura", Vector2i(side, lane), Vector2i(side, other), healed)


func describe() -> String:
	return Idioma.t("Calor: cura os outros em %d") % amount


func explain() -> String:
	return Idioma.t("Calor: quando entra aberta ou é revelada, cura em %d as outras cartas do mesmo lado.") % amount
