class_name SpeechBubble
extends PanelContainer

# Bilhete de fala com efeito de máquina de escrever.
const LETTERS_PER_SECOND := 45.0

# Mostra a marca de "continuar" quando espera um clique.
var waiting := false
# A ponta sai pela esquerda (quem fala está ao lado) em vez de por cima.
var tail_left := false

# Nome na etiqueta de quem fala.
var speaker := "???":
	set(value):
		speaker = value
		queue_redraw()

# Qual das vozes do Murmur esse balão usa.
var voice := 1:
	set(value):
		voice = value
		if _voice:
			_voice.voice = value

var _label: Label
var _shown := 0.0
var _voice: Murmur
var _spoken := 0
var _time := 0.0


func _init() -> void:
	var style := StyleBoxEmpty.new()
	style.content_margin_left = 24
	style.content_margin_right = 30
	style.content_margin_top = 10
	style.content_margin_bottom = 8
	add_theme_stylebox_override("panel", style)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiStyle.ink_label(_label, UiStyle.text_font(), 26)
	add_child(_label)
	_voice = Murmur.new()
	add_child(_voice)
	visible = false


func say(text: String) -> void:
	_label.text = Idioma.t(text)
	_fit_text()
	_label.visible_characters = 0
	_shown = 0.0
	_spoken = 0
	visible = true
	queue_redraw()


# Uma tradução mais longa encolhe a letra para o balão não passar da largura combinada.
func _fit_text() -> void:
	var width := maxf(custom_minimum_size.x - 60.0, 200.0)
	var font_size := 26
	for line in _label.text.split("\n"):
		font_size = mini(font_size, Idioma.fit(UiStyle.text_font(), line, width, 26))
	_label.add_theme_font_size_override("font_size", font_size)


func is_typing() -> bool:
	return _label.visible_characters >= 0


func finish() -> void:
	_label.visible_characters = -1


func _draw() -> void:
	# Ponta para cima: a voz vem de quem está do outro lado da mesa.
	var tip := [Vector2(size.x / 2 - 30, 6), Vector2(size.x / 2 + 6, -32), Vector2(size.x / 2 + 26, 6)]
	if tail_left:
		tip = [Vector2(6, size.y * 0.5 - 12), Vector2(-30, size.y * 0.5 + 16), Vector2(6, size.y * 0.5 + 16)]
	draw_colored_polygon(PackedVector2Array([tip[0] + Vector2(5, 7), tip[1] + Vector2(5, 7), tip[2] + Vector2(5, 7)]), Color(0, 0, 0, 0.42))
	draw_polyline(PackedVector2Array(tip), UiStyle.INK, 6.0, true)
	UiStyle.draw_paper(self, Rect2(Vector2.ZERO, size), UiStyle.PAPER, 11)
	draw_colored_polygon(PackedVector2Array(tip), UiStyle.PAPER)
	# Etiqueta com o nome de quem fala.
	draw_set_transform(Vector2(26, -2), -0.05)
	UiStyle.draw_paper(self, Rect2(0, -13, 66, 24), UiStyle.WAX, 4, Vector2(3, 4))
	draw_string(UiStyle.title_font(), Vector2(0, 6), speaker, HORIZONTAL_ALIGNMENT_CENTER, 66, 20, UiStyle.CHALK)
	draw_set_transform(Vector2.ZERO)
	if waiting and not is_typing():
		var at := Vector2(size.x - 20, size.y - 16 + sin(_time * 6.0) * 3.0)
		draw_colored_polygon(PackedVector2Array([at + Vector2(-8, -5), at + Vector2(8, -5), at + Vector2(0, 6)]), UiStyle.WAX)


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	queue_redraw()
	if not is_typing():
		return
	_shown += delta * LETTERS_PER_SECOND
	_label.visible_characters = int(_shown)
	# Uma sílaba a cada poucas letras; pausa em espaços e pontuação.
	var at := mini(int(_shown), _label.text.length()) - 1
	if at >= _spoken and not _label.text[at] in " .,!?":
		_voice.speak()
		_spoken = at + 4
	if _shown >= _label.text.length():
		finish()
