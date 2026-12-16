class_name CardData
extends Resource

# Cada carta é uma lembrança. Lacunas são os buracos na memória.
enum Stage { VAGA, NITIDA, VIVIDA, ETERNA }

const STAGE_NAMES := ["Vaga", "Nítida", "Vívida", "Eterna"]

@export var id: StringName
@export var title: String
@export var color: Color = Color("5a4632")
@export var is_gap := false
@export var is_terrain := false # fica no espaço de terreno e vale para o dono
@export var is_spell := false # magia: age na hora e se gasta
@export var is_trap := false # armadilha: fica armada, virada, até o rival atacar
@export var emotion: StringName = &"vazio" # o que a criatura carrega por trás
@export var cost: int = 1
@export var atk: int = 1
@export var hp: int = 1
@export var stage: Stage = Stage.VAGA
@export var evolves_to: CardData
@export var effects: Array = []
@export var fed := 0 # quanto de ataque a Fartura já ganhou derrubando cartas; a face mostra isso destacado
@export var gem: StringName = &"" # pedra cravada nesta cópia; vazio = nenhuma


# Terreno, magia e armadilha não são criaturas: não vão para as gavetas.
func is_special() -> bool:
	return is_terrain or is_spell or is_trap


func effects_text() -> String:
	var parts := PackedStringArray()
	for effect in effects:
		parts.append(effect.describe())
	return "\n".join(parts)


# Uma cópia com +`amount` de ataque (destacado na face) e de vida.
func strengthened(amount: int) -> CardData:
	var stronger: CardData = duplicate()
	stronger.atk += amount
	stronger.hp += amount
	stronger.fed += amount
	return stronger
