class_name EffectShade
extends Effect


func direct_bonus() -> int:
	return amount


func describe() -> String:
	return Idioma.t("Vulto: +%d no ataque direto") % amount


func explain() -> String:
	return Idioma.t("Vulto: ao atacar a mão do rival, causa %d de dano a mais.") % amount
