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
var gilded := false # virou ouro: enfeite que cai com um golpe
var bond: Creature # a aliada que esta protege com o Elo


func _init(card: CardData) -> void:
	data = card
	hp = card.hp


func can_strike() -> bool:
	return can_attack and not attacked and not face_down and position == Position.ATAQUE and data.atk > 0


func can_flip() -> bool:
	return face_down and not fresh and not gilded


func can_change_position() -> bool:
	return not face_down and not fresh and not moved and not attacked and not gilded


# A lembrança vira uma peça de ouro, deitada: sem ataque, sem habilidade, 1 de vida.
func gild() -> void:
	var statue: CardData = data.duplicate()
	statue.id = StringName("%s_ouro" % data.id)
	statue.atk = 0
	statue.hp = 1
	statue.evolves_to = null
	statue.is_gap = true # derrubar um enfeite não faz ninguém evoluir
	statue.effects = [EffectGilded.new()]
	data = statue
	hp = 1
	gilded = true
	face_down = false
	position = Position.DEFESA


func evolve() -> bool:
	if data.evolves_to == null:
		return false
	data = data.evolves_to
	hp = data.hp
	turns_alive = 0
	return true
