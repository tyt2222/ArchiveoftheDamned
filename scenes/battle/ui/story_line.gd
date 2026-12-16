class_name StoryLine
extends Control

# Uma fala que importa para a história: o duelo para, a mesa escurece em volta da mão, ela bate na mesa e fala. O papel
# sai de perto dela, com o nome do rival, e a frase se escreve à mão.
# É a mesma letra com que ela fica anotada no livro. Um clique termina de escrever; outro segue o jogo.
signal finished

const LETTERS := 17.0 # por segundo
const HOLD := 2.6
const QUIET := -14.0 # quanto a música baixa
const PAPER := Rect2(300, 96, 600, 190)
const MOUTH := Vector2(206, 214) # a ponta do papel, encostada na mão
const EDGE := Vector2(34, 26)

var _dark := TextureRect.new()
var _paper := Control.new()
var _label := Label.new()
var _speaker := ""
var _hand: HandRig # a única coisa que continua se mexendo
var _note := Label.new()
var _murmur := Murmur.new()
var _shown := 0.0
var _spoken := 0
var _left := HOLD
var _speaking := false
var _leaving := false
var _music := AudioServer.get_bus_index("Musica")
var _loud := 0.0


func _init(text: String, speaker: String, voice: int, hand: HandRig) -> void:
	_speaker = Idioma.t(speaker)
	_hand = hand
	process_mode = Node.PROCESS_MODE_ALWAYS # o resto fica parado
	size = Vector2(1280, 720)
	z_index = 30
	mouse_filter = Control.MOUSE_FILTER_STOP
	modulate.a = 0.0
	var fade := Gradient.new()
	fade.set_color(0, Color(0.02, 0.01, 0.0, 0.0))
	fade.set_color(1, Color(0.02, 0.01, 0.0, 0.93))
	fade.add_point(0.35, Color(0.02, 0.01, 0.0, 0.12)) # a mão de quem fala continua à vista
	var hole := GradientTexture2D.new()
	hole.width = 320
	hole.height = 180
	hole.gradient = fade
	hole.fill = GradientTexture2D.FILL_RADIAL
	hole.fill_from = Vector2(155, 215) / size
	hole.fill_to = hole.fill_from + Vector2(0.36, 0)
	_dark.texture = hole
	_dark.size = size
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dark)
	var font := UiStyle.hand_font()
	var words := Idioma.t(text)
	UiStyle.ink_label(_label, font, Idioma.fit_count(font, words, PAPER.size.x - EDGE.x * 2.0, UiStyle.hand_size(54), 2))
	_label.add_theme_constant_override("line_spacing", -34)
	_label.text = words
	_label.position = EDGE - Vector2(0, 10)
	_label.size = PAPER.size - EDGE * 2.0
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_label.visible_characters = 0
	# O papel cresce a partir da mão.
	_paper.position = PAPER.position
	_paper.size = PAPER.size
	_paper.pivot_offset = MOUTH - PAPER.position
	_paper.scale = Vector2.ONE * 0.2
	_paper.modulate.a = 0.0
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.draw.connect(_draw_paper)
	add_child(_paper)
	_paper.add_child(_label)
	UiStyle.ink_label(_note, UiStyle.typed_font(), 17, Color(0.85, 0.76, 0.6, 0.7))
	_note.text = "Anotado no livro"
	_note.position = Vector2(PAPER.position.x, PAPER.end.y + 14)
	_note.size = Vector2(PAPER.size.x, 26)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.modulate.a = 0.0
	add_child(_note)
	_murmur.voice = voice
	add_child(_murmur)


func _ready() -> void:
	get_tree().paused = true
	_loud = AudioServer.get_bus_volume_db(_music)
	AudioServer.set_bus_volume_db(_music, _loud + QUIET)
	_hand.process_mode = Node.PROCESS_MODE_ALWAYS
	var enter := create_tween()
	enter.tween_property(self, "modulate:a", 1.0, 0.4)
	enter.tween_callback(_hand.slap)
	enter.tween_interval(0.35)
	enter.tween_property(_paper, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	enter.parallel().tween_property(_paper, "modulate:a", 1.0, 0.12)
	enter.tween_callback(func() -> void: _speaking = true)


# Sair da cena no meio da fala não pode deixar o jogo parado nem a música baixa.
func _exit_tree() -> void:
	get_tree().paused = false
	if is_instance_valid(_hand):
		_hand.process_mode = Node.PROCESS_MODE_INHERIT
	AudioServer.set_bus_volume_db(_music, _loud)


func _process(delta: float) -> void:
	if _leaving or not _speaking:
		return
	if _label.visible_characters >= 0:
		_shown += delta * LETTERS / maxf(Engine.time_scale, 0.01)
		var at := mini(int(_shown), _label.text.length()) - 1
		_label.visible_characters = at + 1
		if at >= _spoken and not _label.text[at] in " .,!?":
			_murmur.speak()
			_spoken = at + 4
		if _shown >= _label.text.length():
			_written()
		return
	_left -= delta / maxf(Engine.time_scale, 0.01)
	if _left <= 0.0:
		_leave()


# O mesmo papel das falas comuns, maior, com a ponta virada para a mão e a etiqueta de quem fala.
func _draw_paper() -> void:
	var tip := PackedVector2Array([Vector2(6, 62), MOUTH - PAPER.position, Vector2(6, 104)])
	var dark := PackedVector2Array()
	for point in tip:
		dark.append(point + Vector2(5, 7))
	_paper.draw_colored_polygon(dark, Color(0, 0, 0, 0.42))
	_paper.draw_polyline(tip, UiStyle.INK, 6.0, true)
	UiStyle.draw_paper(_paper, Rect2(Vector2.ZERO, PAPER.size), UiStyle.PAPER, 11)
	_paper.draw_colored_polygon(tip, UiStyle.PAPER)
	var font := UiStyle.title_font()
	var wide := font.get_string_size(_speaker, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 30.0
	_paper.draw_set_transform(Vector2(26, -2), -0.04)
	UiStyle.draw_paper(_paper, Rect2(0, -17, wide, 32), UiStyle.WAX, 4, Vector2(3, 4))
	_paper.draw_string(font, Vector2(0, 8), _speaker, HORIZONTAL_ALIGNMENT_CENTER, wide, 24, UiStyle.CHALK)
	_paper.draw_set_transform(Vector2.ZERO)


func _written() -> void:
	_label.visible_characters = -1
	create_tween().tween_property(_note, "modulate:a", 1.0, 0.4)


func _leave() -> void:
	_leaving = true
	var out := create_tween()
	out.tween_property(self, "modulate:a", 0.0, 0.4)
	await out.finished
	finished.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	var go: bool = event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel") or (event is InputEventMouseButton and event.pressed)
	if not event is InputEventMouseMotion:
		get_viewport().set_input_as_handled()
	if not go or _leaving or not _speaking:
		return
	if _label.visible_characters >= 0:
		_written()
	else:
		_leave()
