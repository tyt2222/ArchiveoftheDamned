class_name EffectPierce
extends Effect


func pierces() -> bool:
	return true


func describe() -> String:
	return Idioma.t("Perfurar: atravessa a defesa")


func explain() -> String:
	return Idioma.t("Perfurar: ao derrubar uma carta em defesa, o dano que sobra apaga memórias.")
