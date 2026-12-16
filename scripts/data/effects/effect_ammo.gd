class_name EffectAmmo
extends Effect


func on_cast(battle: BattleManager, _side: int) -> void:
	battle.shot_bonus += amount


func ai_value(battle: BattleManager, _side: int) -> int:
	return 5 if battle.rule == &"cacada" and battle.shot_bonus == 0 else -1000


func describe() -> String:
	return Idioma.t("Munição: o próximo tiro vale +%d") % amount


func explain() -> String:
	return Idioma.t("Munição: magia. O próximo tiro da Mercenária causa %d de dano a mais.") % amount
