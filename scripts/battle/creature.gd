class_name Creature
extends RefCounted

enum Position { ATAQUE, DEFESA }

const TURNS_TO_EVOLVE := 2

var data: CardData
var hp: int
var turns_alive := 0
var can_attack := false
var position := Position.ATAQUE
var face_down := false # virada para baixo: sempre em defesa
var attacked := false # já atacou neste turno
var moved := false # já virou ou mudou de posição neste turno
var fresh := false # entrou neste turno


func _init(card: CardData) -> void:
	data = card
	hp = card.hp


func can_strike() -> bool:
	return can_attack and not attacked and not face_down and position == Position.ATAQUE and data.atk > 0


func can_flip() -> bool:
	return face_down and not fresh


func can_change_position() -> bool:
	return not face_down and not fresh and not moved and not attacked


func evolve() -> bool:
	if data.evolves_to == null:
		return false
	data = data.evolves_to
	hp = data.hp
	turns_alive = 0
	return true
