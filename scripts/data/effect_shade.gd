class_name EffectShade
extends Effect


func direct_bonus() -> int:
	return amount


func describe() -> String:
	return "Vulto: +%d em gaveta vazia" % amount
