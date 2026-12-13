class_name HintNote
extends Control

# Bilhete de papel com um título e algumas linhas: a prévia da jogada e a explicação das cartas.
const WIDTH := 250.0
const MARGIN := 12.0
const FONT_SIZE := 13
const GAP := 5.0

var _title := ""
var _lines: Array = [] # [texto, cor]


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 7
	visible = false


func present(title: String, lines: Array) -> void:
	_title = Idioma.t(title)
	_lines = lines.map(func(line: Array) -> Array: return [Idioma.t(line[0]), line[1]])
	var height := 34.0
	for line in _lines:
		height += _height_of(line[0]) + GAP
	size = Vector2(WIDTH, height + 6.0)
	visible = true
	queue_redraw()


func _height_of(text: String) -> float:
	return UiStyle.typed_font().get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, WIDTH - MARGIN * 2, FONT_SIZE).y


func _draw() -> void:
	UiStyle.draw_paper(self, Rect2(Vector2.ZERO, size), UiStyle.PAPER, 23, Vector2(4, 6))
	draw_string(UiStyle.title_font(0.7), Vector2(MARGIN, 23), _title, HORIZONTAL_ALIGNMENT_LEFT, WIDTH - MARGIN * 2, Idioma.fit(UiStyle.title_font(0.7), _title, WIDTH - MARGIN * 2, 18), UiStyle.INK)
	draw_line(Vector2(MARGIN, 29), Vector2(WIDTH - MARGIN, 29), Color(UiStyle.INK, 0.5), 1.0)
	var font := UiStyle.typed_font()
	var y := 34.0
	for line in _lines:
		draw_multiline_string(font, Vector2(MARGIN, y + font.get_ascent(FONT_SIZE)), line[0], HORIZONTAL_ALIGNMENT_LEFT, WIDTH - MARGIN * 2, FONT_SIZE, -1, line[1])
		y += _height_of(line[0]) + GAP
