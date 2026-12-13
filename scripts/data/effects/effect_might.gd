class_name EffectMight
extends Effect


func attack_bonus() -> int:
	return amount


func describe() -> String:
	return Idioma.t("Brasa: todos atacam com +%d") % amount


func explain() -> String:
	return Idioma.t("Brasa: todas as cartas, dos dois lados, causam %d de dano a mais.") % amount
