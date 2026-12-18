class_name Effect
extends Resource

# Habilidade de uma lembrança. Cada uma sobrescreve só o que precisa.
@export var amount: int = 1


func on_summon(_battle: BattleManager, _side: int, _lane: int) -> void:
	pass


# Só ao ser revelada; os efeitos de entrada (on_summon) também disparam nessa hora.
# `cause_lane` é a gaveta de quem atacou, ou -1.
func on_flip(_battle: BattleManager, _side: int, _lane: int, _cause_lane: int) -> void:
	pass


func on_turn_start(_battle: BattleManager, _side: int, _lane: int) -> void:
	pass


# Magia: age ao ser usada.
func on_cast(_battle: BattleManager, _side: int) -> void:
	pass


# Armadilha: uma carta do rival atacou. Devolve true se o ataque falha.
func on_attacked(_battle: BattleManager, _side: int, _attacker_side: int, _attacker_lane: int, _target: int) -> bool:
	return false


func on_death(_battle: BattleManager, _side: int, _lane: int) -> void:
	pass


# Esta carta derrubou outra (e continua na mesa).
func on_kill(_battle: BattleManager, _side: int, _lane: int) -> void:
	pass


# Esta carta bateu direto no monte.
func on_direct(_battle: BattleManager, _side: int, _lane: int) -> void:
	pass


# Quanto a nota da IA sobe quando esta carta é jogada agora. Abaixo de -99, a IA nem tenta.
func ai_value(_battle: BattleManager, _side: int) -> int:
	return 0


# Quanto a mais o golpe causa.
# Enquanto a carta com este efeito está aberta na mesa, as cartas do dono atacam com isto a mais (o Cetro).
func ally_attack_bonus() -> int:
	return 0


func attack_bonus() -> int:
	return 0


# O dano que sobra passa para o monte mesmo contra defesa.
func pierces() -> bool:
	return false


# Quanto de dano recebido é ignorado.
func damage_reduction() -> int:
	return 0


# Dano a mais no ataque direto.
func direct_bonus() -> int:
	return 0


func describe() -> String:
	return ""


# A mesma habilidade explicada por extenso, para o bilhete que aparece sobre a carta.
func explain() -> String:
	return describe()
