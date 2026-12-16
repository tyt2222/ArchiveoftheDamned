class_name PlayHistory
extends Control

# As últimas cartas jogadas pelos dois lados, da mais nova para a mais antiga. Passar o mouse mostra a carta e o que houve.
const SHOWN := 5
const THUMB := Vector2(28, 39.5)
const STEP := 45.0
const MINE := Color("c08a3c")
const THEIRS := Color("9c2f28")

var _entries: Array = [] # {side, face, title, lines}
var _drop := 0.0 # a mais nova desce até o lugar


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	size = Vector2(THUMB.x, STEP * SHOWN)


# `lines`: [texto, cor], como em HintNote.
func add(side: int, face: Texture2D, title: String, lines: Array) -> void:
	_entries.push_front({"side": side, "face": face, "title": title, "lines": lines})
	if _entries.size() > SHOWN:
		_entries.resize(SHOWN)
	create_tween().tween_method(func(value: float) -> void:
		_drop = value
		queue_redraw(), 1.0, 0.0, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


# A jogada sob o ponto, ou {}.
func entry_at(at: Vector2) -> Dictionary:
	for i in _entries.size():
		if Rect2(position + Vector2(0, i * STEP), THUMB).grow(3).has_point(at):
			return _entries[i]
	return {}


func _draw() -> void:
	for i in _entries.size():
		var entry: Dictionary = _entries[i]
		var area := Rect2(Vector2(0, (i - _drop) * STEP), THUMB)
		var fade := (1.0 - _drop if i == 0 else 1.0) * lerpf(1.0, 0.5, float(i) / SHOWN)
		draw_rect(area.grow(2.5), Color(MINE if entry["side"] == BattleManager.PLAYER else THEIRS, fade))
		draw_texture_rect(entry["face"], area, false, Color(1, 1, 1, fade))
