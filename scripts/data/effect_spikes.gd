class_name EffectSpikes
extends Effect


# A armadilha dispara quando uma carta do rival ataca: o golpe falha e quem atacou leva o dano.
func on_attacked(battle: BattleManager, side: int, attacker_side: int, attacker_lane: int, _target: int) -> bool:
	battle.strike(&"armadilha", Vector2i(side, -1), Vector2i(attacker_side, attacker_lane), amount)
	return true


func describe() -> String:
	return Idioma.t("Pregos: o ataque falha e quem atacou leva %d") % amount


func explain() -> String:
	return Idioma.t("Pregos: fica virada até uma carta do rival atacar. O ataque falha e quem atacou leva %d de dano.") % amount
