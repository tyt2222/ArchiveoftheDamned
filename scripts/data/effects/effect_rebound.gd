class_name EffectRebound
extends Effect

# amount 1: volta para a mão do dono; 2: volta ao topo do monte.


func on_death(battle: BattleManager, side: int, lane: int) -> void:
	var card := battle.fallen
	if card == null:
		return
	# Por efeito de carta a mão pode passar do limite: quem volta para a mão volta sempre, mesmo com ela cheia.
	var to_hand: bool = amount == 1
	battle.claimed.append([side, card])
	battle.announce(&"fx_retorno", Vector2i(side, lane), Vector2i(side, -1), 1 if to_hand else 2, false, card)
	if to_hand:
		# Não avisa como compra do monte: a carta já estava fora dele, e a mão do rival não vai buscá-la lá.
		battle.hands[side].append(card)
	else:
		# Só quando o golpe termina, para a carta chegar por último ao topo.
		battle.late_returns.append([side, card])
	battle.logged.emit("%s volta" % card.title, side)


func describe() -> String:
	return Idioma.t("Volta: ao cair, volta para a mão") if amount == 1 else Idioma.t("Volta: ao cair, volta ao topo do monte")


func explain() -> String:
	if amount == 1:
		return Idioma.t("Volta: quando é derrubada, a carta volta para a mão do dono, mesmo com a mão cheia.")
	return Idioma.t("Volta: quando é derrubada, a carta volta ao topo do monte do dono.")
