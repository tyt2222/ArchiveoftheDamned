class_name Board
extends RefCounted

const LANES := 3
const LANE_NAMES := ["Gaveta I", "Gaveta II", "Gaveta III"]

var _slots := [[null, null, null], [null, null, null]]


func get_creature(side: int, lane: int) -> Creature:
	return _slots[side][lane]


func place(side: int, lane: int, creature: Creature) -> void:
	_slots[side][lane] = creature


func remove(side: int, lane: int) -> void:
	_slots[side][lane] = null


func is_free(side: int, lane: int) -> bool:
	return _slots[side][lane] == null
