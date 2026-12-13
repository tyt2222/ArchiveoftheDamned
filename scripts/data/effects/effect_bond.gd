class_name EffectBond
extends Effect

# Quem tem o Elo se liga a uma aliada e cai no lugar dela. A regra fica em BattleManager.


func describe() -> String:
	return Idioma.t("Elo: cai no lugar da carta ligada")


func explain() -> String:
	return Idioma.t("Elo: liga-se à sua outra carta de maior ataque. Quando ela fosse cair, esta cai no lugar e ela fica com 1 de vida.")
