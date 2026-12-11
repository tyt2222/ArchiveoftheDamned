class_name EffectShelter
extends Effect


func damage_reduction() -> int:
	return amount


func describe() -> String:
	return Idioma.t("Abrigo: todos sofrem %d a menos") % amount


func explain() -> String:
	return Idioma.t("Abrigo: todo golpe entre cartas, dos dois lados, causa %d de dano a menos. Ataque direto e habilidades não mudam.") % amount
