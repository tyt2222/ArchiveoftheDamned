class_name EffectGuard
extends Effect


func damage_reduction() -> int:
	return amount


func describe() -> String:
	return "Weight: takes %d less damage" % amount
