class_name EffectScepter
extends Effect


func ally_attack_bonus() -> int:
	return amount


func describe() -> String:
	return Idioma.t("Cetro: suas cartas atacam com +%d") % amount


func explain() -> String:
	return Idioma.t("Cetro: enquanto esta carta está aberta na mesa, todas as cartas do dono, ela também, causam %d de dano a mais.") % amount
