class_name EffectGuard
extends Effect


func damage_reduction() -> int:
	return amount


func describe() -> String:
	return Idioma.t("Peso: sofre %d de dano a menos") % amount


func explain() -> String:
	return Idioma.t("Peso: todo golpe que ela recebe causa %d de dano a menos.") % amount
