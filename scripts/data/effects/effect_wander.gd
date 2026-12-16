class_name EffectWander
extends Effect


func on_turn_start(battle: BattleManager, side: int, lane: int) -> void:
	var creature := battle.board.get_creature(side, lane)
	# Ao mudar para uma gaveta mais à frente, a carta seria visitada de novo no mesmo começo de turno.
	if creature.wandered_at == battle.turn_serial:
		return
	var free: Array = []
	for other in Board.LANES:
		if other != lane and battle.is_open(side, other):
			free.append(other)
	if free.is_empty():
		return
	creature.wandered_at = battle.turn_serial
	var to: int = free.pick_random()
	battle.announce(&"fx_giro", Vector2i(side, lane), Vector2i(side, to), 0)
	battle.board.remove(side, lane)
	battle.board.place(side, to, creature)
	battle.logged.emit("%s muda de gaveta" % creature.data.title, side)


func describe() -> String:
	return Idioma.t("Roda: muda de gaveta sozinha")


func explain() -> String:
	return Idioma.t("Roda: no começo do turno do dono, vai para uma gaveta livre ao acaso.")
