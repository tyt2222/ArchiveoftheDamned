class_name EffectGamemaster
extends Effect

# Carta de teste: não sofre dano, entra pronta para atacar e ataca quantas vezes quiser.


func on_summon(battle: BattleManager, side: int, lane: int) -> void:
	battle.board.get_creature(side, lane).can_attack = true


func damage_reduction() -> int:
	return 9999


func describe() -> String:
	return Idioma.t("Mestre: vida infinita, ataca quando e quantas vezes quiser")


func explain() -> String:
	return Idioma.t("Mestre: carta de teste. Não sofre dano e pode atacar quantas vezes quiser em cada turno.")
