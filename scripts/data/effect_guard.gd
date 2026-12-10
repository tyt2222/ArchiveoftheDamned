class_name EffectGuard
extends Effect


func damage_reduction() -> int:
	return amount


func describe() -> String:
	return "Peso: sofre %d de dano a menos" % amount
