class_name EffectDraft
extends Effect


func on_cast(battle: BattleManager, side: int) -> void:
	battle.draw_cards(side, amount, true)


func describe() -> String:
	return Idioma.t("Rascunho: compre %d cartas") % amount


func explain() -> String:
	return Idioma.t("Rascunho: magia que se gasta na hora. Você compra %d cartas, se a mão tiver lugar.") % amount
