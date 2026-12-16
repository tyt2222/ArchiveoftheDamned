class_name MenuSheet
extends SubViewport

# A folha do menu principal, só a tinta: o nome do jogo e as opções escritas uma embaixo da outra. O papel é da mesa 3D (MapTable).
const SIZE := Vector2(1140, 1520)
const SHARPNESS := [0.7, 1.0, 1.4] # um valor por qualidade
const LEFT := 235.0
const RIGHT := 915.0
const FIRST := 500.0 # linha de base da primeira opção
const LAST := 1340.0 # até onde a lista pode descer
const STEP := 112.0
const NOTE_DROP := 52.0 # a nota da opção principal fica embaixo dela

var marked := -1 # a opção marcada
var _entries: Array = [] # {"title", "note", "main", "small"}
var _lines: Array = [] # linha de base de cada opção
var _glow: Array = [] # quanto cada opção já foi marcada, de 0 a 1
var _written := 0.0 # a tinta aparece de cima para baixo ao abrir
var _ink := Control.new()


func _init(entries: Array) -> void:
	_entries = entries
	size_2d_override = Vector2i(SIZE)
	size_2d_override_stretch = true
	transparent_bg = true
	disable_3d = true
	gui_disable_input = true
	_ink.size = SIZE
	_ink.draw.connect(_draw_ink)
	add_child(_ink)
	var room := 0.0
	for entry: Dictionary in entries:
		room += _height(entry)
	var squeeze := minf(1.0, (LAST - FIRST) / (room - _height(entries[-1])))
	var y := FIRST
	for entry: Dictionary in entries:
		_lines.append(y)
		_glow.append(0.0)
		y += _height(entry) * squeeze


func _ready() -> void:
	add_to_group(Quality.GROUP)
	fit_quality()


func fit_quality() -> void:
	size = Vector2i(SIZE * (SHARPNESS[Quality.level] as float))
	_refresh()


func _height(entry: Dictionary) -> float:
	return STEP + (NOTE_DROP if entry["main"] and entry["note"] != "" else 0.0)


# O pedaço da folha que responde ao mouse por uma opção.
func area(index: int) -> Rect2:
	var bottom: float = _lines[index + 1] - 72.0 if index + 1 < _lines.size() else _lines[index] + 36.0
	return Rect2(LEFT - 40.0, _lines[index] - 72.0, RIGHT - LEFT + 80.0, bottom - _lines[index] + 72.0)


func _process(delta: float) -> void:
	var moved := _written < 1.0
	_written = minf(_written + delta / 0.9, 1.0)
	for i in _glow.size():
		var goal := 1.0 if i == marked else 0.0
		if _glow[i] != goal:
			_glow[i] = move_toward(_glow[i], goal, delta * 6.0)
			moved = true
	if moved:
		_refresh()


# O texto de uma opção mudou.
func rewrite() -> void:
	_refresh()


func _refresh() -> void:
	_ink.queue_redraw()
	render_target_update_mode = SubViewport.UPDATE_ONCE


func _shown(y: float) -> float:
	return clampf(_written * 2.2 - y / SIZE.y * 1.2, 0.0, 1.0)


func _draw_ink() -> void:
	var big := UiStyle.title_font(0.7)
	var font := UiStyle.title_font(0.5)
	var typed := UiStyle.typed_font()
	_ink.draw_string(big, Vector2(0, 310), "Mnemo", HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 238, Color(UiStyle.INK, _shown(200)))
	_stroke(Vector2(215, 372), 710.0, 5.0, Color(UiStyle.INK, _shown(372)))
	for i in _entries.size():
		var entry: Dictionary = _entries[i]
		var y: float = _lines[i]
		var glow: float = 1.0 - pow(1.0 - _glow[i], 3.0)
		var tone := Color(UiStyle.INK.lerp(UiStyle.WAX, glow), _shown(y))
		var title := Idioma.t(entry["title"])
		var at := Vector2(LEFT + 14.0 * glow, y)
		var font_size := Idioma.fit(font, title, RIGHT - LEFT, 82 if entry["main"] else (52 if entry["small"] else 68))
		var wide := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		_ink.draw_string(font, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tone)
		if glow > 0.0:
			_stroke(at + Vector2(-4, 18), (wide + 8.0) * glow, 5.0, tone)
		if entry["note"] == "":
			continue
		var note := Idioma.t(entry["note"])
		var faint := Color(UiStyle.INK, 0.75 * _shown(y))
		if entry["main"]:
			_ink.draw_string(typed, Vector2(LEFT + 14.0, y + 64.0), note, HORIZONTAL_ALIGNMENT_LEFT, -1, Idioma.fit(typed, note, RIGHT - LEFT, 34), faint)
		else:
			var room := RIGHT - LEFT - wide - 50.0
			_ink.draw_string(typed, Vector2(RIGHT - room, y - 4.0), note, HORIZONTAL_ALIGNMENT_RIGHT, room, Idioma.fit(typed, note, room, 34), faint)


# Risco de pena: levemente ondulado e mais fino nas pontas.
func _stroke(from: Vector2, length: float, width: float, color: Color) -> void:
	if length < 8.0:
		return
	var points := PackedVector2Array()
	for i in 25:
		var t := i / 24.0
		points.append(from + Vector2(t * length, sin(t * length * 0.021 + from.y) * 2.4 + sin(t * length * 0.057) * 1.2))
	for i in 24:
		_ink.draw_line(points[i], points[i + 1], color, width * (0.45 + 0.55 * sin(PI * (i + 0.5) / 24.0)), true)
