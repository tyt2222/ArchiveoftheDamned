class_name Deck
extends RefCounted

# O deck são as memórias que ainda não foram para a mão. O topo é o fim do array.
var cards: Array = []


func _init(source: Array = []) -> void:
	cards = source.duplicate()


func shuffle() -> void:
	cards.shuffle()


func size() -> int:
	return cards.size()


func is_empty() -> bool:
	return cards.is_empty()


func take_top() -> CardData:
	return cards.pop_back()


func put_bottom(card: CardData) -> void:
	cards.push_front(card)


func put_top(card: CardData) -> void:
	cards.push_back(card)


# Troca Lacunas do topo por lembranças do fundo, para a mão inicial não vir vazia.
func guarantee_memories(top: int, minimum: int) -> void:
	var start := maxi(cards.size() - top, 0)
	var found := 0
	for i in range(start, cards.size()):
		if not cards[i].is_gap:
			found += 1
	var low := 0
	for i in range(start, cards.size()):
		if found >= minimum:
			return
		if not cards[i].is_gap:
			continue
		while low < start and cards[low].is_gap:
			low += 1
		if low >= start:
			return
		var swapped: CardData = cards[i]
		cards[i] = cards[low]
		cards[low] = swapped
		found += 1
