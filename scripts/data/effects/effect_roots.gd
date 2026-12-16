class_name EffectRoots
extends Effect


func on_turn_start(battle: BattleManager, side: int, lane: int) -> void:
	for other in [lane - 1, lane + 1]:
		if other < 0 or other >= Board.LANES:
			continue
		var friend := battle.board.get_creature(side, other)
		if friend != null and friend.hp < friend.data.hp:
			friend.hp = mini(friend.hp + amount, friend.data.hp)
			battle.announce(&"fx_raiz", Vector2i(side, lane), Vector2i(side, other), amount)
			battle.logged.emit("%s se cura" % friend.data.title, side)


func describe() -> String:
	return Idioma.t("Raízes: cura %d nas vizinhas") % amount


func explain() -> String:
	return Idioma.t("Raízes: no começo do turno do dono, as cartas ao lado ganham %d de vida, até o máximo.") % amount
