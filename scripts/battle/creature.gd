class_name Creature
extends RefCounted

enum Position { ATAQUE, DEFESA }

const TURNS_TO_EVOLVE := 2

var data: CardData
var origin: CardData # a carta como saiu da mão: é ela que volta ao baralho
var hp: int
var turns_alive := 0
var can_attack := false
var position := Position.ATAQUE
var face_down := false # virada para baixo: sempre em defesa
var attacked := false # já atacou neste turno
var moved := false # já virou ou mudou de posição neste turno
var fresh := false # entrou neste turno
var gilded := false # virou ouro: enfeite que não age
var face: CardData # a carta que ela era antes do ouro: é o que a mesa continua mostrando
var bond: Creature # a aliada que esta protege com o Elo
var wandered_at := -1 # o turno em que o Pião rodou, para rodar só uma vez por turno
var buried := 0 # Cova: turnos em que não ataca
var stuck := false # coberta de terra: do golpe que caiu na Cova até poder atacar de novo
var tied := false # já é do Marionetista para sempre: o fio continua nela
var strung := -1 # preso por um fio do Marionetista: -1 livre, depois os turnos dele desde que o fio desceu


func _init(card: CardData) -> void:
	data = card
	origin = card
	hp = card.hp


func can_strike() -> bool:
	var unlimited := data.effects.any(func(effect: Effect) -> bool: return effect is EffectGamemaster)
	return can_attack and (unlimited or not attacked) and not face_down and position == Position.ATAQUE and data.atk > 0


func can_flip() -> bool:
	return face_down and not fresh and not gilded


func can_change_position() -> bool:
	return not face_down and not fresh and not moved and not attacked and not gilded


# A lembrança vira uma peça de ouro, parada na posição em que estava: não ataca nem usa a habilidade, mas mantém a aparência e a vida que tinha.
func gild() -> void:
	face = data
	var statue: CardData = data.duplicate()
	statue.id = StringName("%s_ouro" % data.id)
	statue.atk = 0
	statue.evolves_to = null
	statue.is_gap = true # derrubar um enfeite não faz ninguém evoluir
	statue.effects = [EffectGilded.new()]
	data = statue
	gilded = true
	face_down = false


# A carta como aparece na mesa.
func shown() -> CardData:
	return face if gilded else data


func evolve() -> bool:
	if data.evolves_to == null:
		return false
	var tributes := data.fed # o que os Súditos deram continua com ela
	data = data.evolves_to
	if tributes > 0:
		data = data.strengthened(tributes)
	hp = data.hp
	turns_alive = 0
	return true
