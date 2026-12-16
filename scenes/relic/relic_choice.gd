class_name RelicChoice
extends Control

# A tira de uma relíquia encontrada, embaixo da tela; a peça fica à vista na cena. Com lugar na mão: usar ou recusar.
# Sem lugar, aparecem as que podem sair, e clicar numa faz a troca.
signal decided(wear: bool, out: StringName) # `out`: a que sai para dar lugar; vazio se havia lugar

const STRIP := Rect2(340, 572, 600, 136)
const PIECE := 76.0
const GAP := 92.0

var _id: StringName
var _swaps: Array = []
var _sfx: Sfx
var _note := HintNote.new()
var _done := false


func _init(id: StringName, owned: Array, sfx: Sfx) -> void:
	_id = id
	Collection.see_relic(id)
	_swaps = Relics.swaps(id, owned)
	_sfx = sfx
	size = Vector2(1280, 720)
	z_index = 8
	mouse_filter = Control.MOUSE_FILTER_STOP
	modulate.a = 0.0


func _ready() -> void:
	var y := STRIP.position.y + 78
	if _swaps.is_empty():
		_button("Usar", Color("c08a3c"), Rect2(458, y, 172, 42), _choose.bind(true, &""))
		_button("Recusar", UiStyle.PAPER, Rect2(650, y, 172, 42), _choose.bind(false, &""))
	else:
		for i in _swaps.size():
			_add_piece(_swaps[i], Vector2(STRIP.position.x + 116 + i * GAP, y - 20))
		_button("Recusar", UiStyle.PAPER, Rect2(STRIP.end.x - 162, y + 2, 138, 38), _choose.bind(false, &""), 19)
	add_child(_note)
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)


# Uma das suas: cresce sob o mouse e diz o que faz; clicar tira ela e põe a nova no lugar.
func _add_piece(id: StringName, at: Vector2) -> void:
	var view := RelicView.new(id, PIECE)
	view.position = at
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	view.mouse_entered.connect(func() -> void:
		_sfx.play(&"passar", 0.15)
		view.scale = Vector2.ONE * 1.25
		_note.present(Idioma.t("Tirar: %s") % Idioma.t(Relics.title(id)), [[Relics.text(id), UiStyle.INK]])
		_note.position = Vector2(at.x + PIECE / 2 - _note.size.x / 2, STRIP.position.y - 6 - _note.size.y))
	view.mouse_exited.connect(func() -> void:
		view.scale = Vector2.ONE
		_note.visible = false)
	view.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_choose(true, id))
	add_child(view)


func _button(text: String, tone: Color, area: Rect2, action: Callable, font_size := 22) -> void:
	var button := PaperButton.new(text, tone, UiStyle.INK, font_size)
	button.position = area.position
	button.size = area.size
	button.pressed.connect(action)
	add_child(button)


func _choose(wear: bool, out: StringName) -> void:
	if _done:
		return
	_done = true
	_sfx.play(&"pegar" if wear else &"passar", 0.0)
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, 0.2)
	await fade.finished
	decided.emit(wear, out)
	queue_free()


func _draw() -> void:
	UiStyle.draw_paper(self, STRIP, UiStyle.PAPER, 31, Vector2(4, 6))
	var left := STRIP.position.x + 24
	var width := STRIP.size.x - 48
	_line(Relics.title(_id), Vector2(left, STRIP.position.y + 32), width, 25, UiStyle.title_font(0.7), UiStyle.INK, HORIZONTAL_ALIGNMENT_CENTER)
	_line(Relics.text(_id), Vector2(left, STRIP.position.y + 57), width, 19, UiStyle.text_font(), UiStyle.INK, HORIZONTAL_ALIGNMENT_CENTER)
	if not _swaps.is_empty():
		_line("Tirar:", Vector2(left, STRIP.position.y + 105), 130, 19, UiStyle.title_font(0.7), UiStyle.WAX, HORIZONTAL_ALIGNMENT_LEFT)
	if _swaps.size() == 1: # há espaço para o nome ao lado
		_line(Relics.title(_swaps[0]), Vector2(left + 176, STRIP.position.y + 105), 210, 18, UiStyle.title_font(0.7), UiStyle.INK, HORIZONTAL_ALIGNMENT_LEFT)


func _line(text: String, at: Vector2, width: float, font_size: int, font: Font, tone: Color, align: HorizontalAlignment) -> void:
	var shown := Idioma.t(text)
	draw_string(font, at, shown, align, width, Idioma.fit(font, shown, width, font_size), tone)
