class_name Creature
extends RefCounted

const TURNS_TO_EVOLVE := 2

var data: CardData
var hp: int
var turns_alive := 0
var can_attack := false


func _init(card: CardData) -> void:
	data = card
	hp = card.hp


func evolve() -> bool:
	if data.evolves_to == null:
		return false
	data = data.evolves_to
	hp = data.hp
	turns_alive = 0
	return true
