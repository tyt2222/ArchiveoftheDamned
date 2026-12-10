class_name Effect
extends Resource

# Habilidade de uma lembrança. Cada uma sobrescreve só o que precisa.
@export var amount: int = 1


func on_summon(_battle: BattleManager, _side: int, _lane: int) -> void:
	pass


func on_turn_start(_battle: BattleManager, _side: int, _lane: int) -> void:
	pass


# Quanto de dano recebido é ignorado.
func damage_reduction() -> int:
	return 0


# Dano a mais quando a gaveta da frente está vazia.
func direct_bonus() -> int:
	return 0


func describe() -> String:
	return ""


# A mesma habilidade explicada por extenso, para o bilhete que aparece sobre a carta.
func explain() -> String:
	return describe()
