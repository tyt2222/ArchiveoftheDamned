class_name EffectFeast
extends Effect


func on_kill(battle: BattleManager, side: int, lane: int) -> void:
	var creature := battle.board.get_creature(side, lane)
	if creature == null:
		return
	var grown: CardData = creature.data.duplicate()
	grown.atk += amount
	grown.fed += amount
	creature.data = grown
	battle.logged.emit("%s cresce" % grown.title, side)


func describe() -> String:
	return Idioma.t("Fartura: +%d de ataque ao derrubar") % amount


func explain() -> String:
	return Idioma.t("Fartura: cada carta que derruba deixa esta com +%d de ataque, para sempre.") % amount
