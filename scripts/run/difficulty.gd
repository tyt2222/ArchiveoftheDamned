class_name Difficulty
extends RefCounted

# Os 8 níveis de dificuldade. Cada um soma uma regra às dos anteriores; vencer o último rival abre o seguinte.
# O nome da constante é o nível a partir do qual a regra vale. Quem aplica: RunState e battle.gd.
const STRANGERS := 2
const POOR := 3
const NO_QUILL := 4
const HUSKS := 5
const HARD := 6
const FINGERS := 7
const LAST_CHANCE := 8
const COUNT := 8

const EXTRA_HUSKS := 2
const TOUGH_EVERY := 3 # nos níveis 2 e 6, uma carta em tantas do rival ganha +1 de vida
const ASH_STEP := 0.25 # o que cada nível soma às Cinzas
const RULES := [
	"", # para o nível ser a posição na lista
	"O jogo como ele é.",
	"Uma em cada três cartas dos Estranhos tem 1 de vida a mais.",
	"Você começa sem fragmentos, e o mercador cobra 1 a mais.",
	"O Quill não deixa o bilhete com você.",
	"O seu baralho começa com 2 Vazios a mais.",
	"Nos combates difíceis, uma em cada três cartas do rival tem 1 de vida a mais.",
	"Cada dedo da Nobre aguenta 4 de dano em vez de 3.",
	"Perder um duelo encerra a partida.",
]


static func ashes(base: int, level: int) -> int:
	return roundi(base * (1.0 + ASH_STEP * (level - 1)))
