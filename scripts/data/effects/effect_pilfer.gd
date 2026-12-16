class_name EffectPilfer
extends Effect

@export var direct := false # false: age ao entrar; true: age ao bater direto no monte


func _take(battle: BattleManager, side: int, lane: int) -> void:
	var other: Array = battle.hands[1 - side]
	if other.is_empty():
		return
	var index := randi() % other.size()
	var card: CardData = other.pop_at(index)
	battle.announce(&"fx_furto", Vector2i(side, lane), Vector2i(1 - side, -1), index, false, card)
	battle.decks[side].put_bottom(card)
	battle.logged.emit("%s leva %s da mão" % [battle._side_name(side), card.title], side)


func on_summon(battle: BattleManager, side: int, lane: int) -> void:
	if not direct:
		_take(battle, side, lane)


func on_direct(battle: BattleManager, side: int, lane: int) -> void:
	if direct:
		_take(battle, side, lane)


func describe() -> String:
	return Idioma.t("Mão-leve: leva uma carta da mão rival ao bater direto") if direct else Idioma.t("Mão-leve: leva uma carta da mão rival")


func explain() -> String:
	if direct:
		return Idioma.t("Mão-leve: ao bater direto no monte, leva uma carta ao acaso da mão do adversário para o fundo do monte do dono.")
	return Idioma.t("Mão-leve: ao entrar, leva uma carta ao acaso da mão do adversário para o fundo do monte do dono.")


func ai_value(battle: BattleManager, side: int) -> int:
	return 3 if not direct and not battle.hands[1 - side].is_empty() else 0
