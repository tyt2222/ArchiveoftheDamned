class_name EffectPierce
extends Effect


func pierces() -> bool:
	return true


func describe() -> String:
	return Idioma.t("Perfurar: atravessa a defesa")


func explain() -> String:
	return Idioma.t("Perfurar: ao destruir uma carta em defesa, o dano que sobra fere a mão do rival.")
