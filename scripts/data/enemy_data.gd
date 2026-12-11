class_name EnemyData
extends Resource

@export var title: String
@export var cards: Array = []
@export var rule: StringName # regra própria do duelo; ver BattleManager
@export var rule_text: String
@export var backgrounds: Array[Texture2D] = [] # fundos de mesa deste rival, um por duelo
@export var table_shadow: Color # os três tons que colorem o fundo: sombra, meio e luz
@export var table_mid: Color
@export var table_high: Color
@export var hand: HandProfile
@export var voice := 1 # voz de murmúrio, de 1 a Murmur.DUEL_VOICES
@export var lines: Dictionary = {} # falas por momento: entrada, perdeu, nitida, monte
