class_name EffectShelter
extends Effect


func damage_reduction() -> int:
	return amount


func describe() -> String:
	return "Abrigo: todos sofrem %d a menos" % amount


func explain() -> String:
	return "Abrigo: todo golpe, em qualquer lado, causa %d de dano a menos." % amount
