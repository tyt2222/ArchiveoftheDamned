class_name EnemyData
extends Resource

@export var title: String
@export var cards: Array = []
@export var generic := false # NPC sem nome: o nome fica sempre borrado, e a mão varia a cada duelo
@export var rule: StringName # regra própria do duelo; ver BattleManager
@export var ai: StringName # jeito de jogar; ver EnemyAI.STYLES
@export var rule_text: String
@export var resist := 3 # quanto de dano cada dedo dele aguenta
@export var rage: StringName # como ele muda com três dedos ou menos; ver BattleManager.enraged
@export var rage_text: String
@export var vault: CardData # terreno só dele, que ninguém consegue trocar
@export var steals := false # a mão tenta furtar uma carta da mesa; um tapa impede
@export var backgrounds: Array[String] = [] # fundos de mesa deste rival, um por duelo; só o escolhido é carregado
@export var table_shadow: Color # os três tons que colorem o fundo: sombra, meio e luz
@export var table_mid: Color
@export var table_high: Color
@export var hand: HandProfile
@export var other_hand: HandProfile # a segunda mão: vencido, ele usa as duas para oferecer uma gema
@export var music := "" # trilha do duelo (res://audio/...); vazio usa a trilha comum da batalha
@export var voice := 1 # voz de murmúrio, de 1 a Murmur.DUEL_VOICES
@export var lines: Dictionary = {} # falas por momento: entrada, perdeu, nitida, monte; "_desconfia" e "_sabe" no fim são os tons do nível

const TONES := [[Difficulty.NO_QUILL, "_desconfia"], [Difficulty.FINGERS, "_sabe"]] # a partir de que nível cada tom vale


# As falas no tom do nível: do 4 ao 6 o rival desconfia, no 7 e no 8 ele sabe. O que não tem versão no tom fica a comum.
func lines_at(level: int) -> Dictionary:
	var out := {}
	for key: StringName in lines:
		if TONES.any(func(tone: Array) -> bool: return String(key).ends_with(tone[1])):
			continue
		out[key] = lines[key]
		for tone: Array in TONES:
			var toned := StringName(String(key) + tone[1])
			if level >= tone[0] and lines.has(toned):
				out[key] = lines[toned]
	return out
