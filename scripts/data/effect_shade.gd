class_name EffectShade
extends Effect


func direct_bonus() -> int:
	return amount


func describe() -> String:
	return "Vulto: +%d em gaveta vazia" % amount


func explain() -> String:
	return "Vulto: se a gaveta da frente estiver vazia, apaga %d carta a mais." % amount
