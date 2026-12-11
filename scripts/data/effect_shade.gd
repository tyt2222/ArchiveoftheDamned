class_name EffectShade
extends Effect


func direct_bonus() -> int:
	return amount


func describe() -> String:
	return "Vulto: +%d no ataque direto" % amount


func explain() -> String:
	return "Vulto: no ataque direto, apaga %d carta a mais." % amount
