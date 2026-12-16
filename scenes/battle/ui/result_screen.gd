class_name ResultScreen
extends Control

# Ficha de fim de combate: recompensa na vitória, resumo da run e nova chance na derrota.
signal next_fight(reward: CardData)
signal retry
signal restart
signal endless

const SHEET := Rect2(260, 60, 760, 600)
const CARD_SCALE := 0.64
const CARD_Y := 372.0
const CARD_GAP := 222.0
const LEDGER := Rect2(400, 238, 480, 44) # primeira linha do resumo; as outras descem
const SHARDS := preload("res://art/loja/fragmentos.png")
const MENU_SCENE := "res://scenes/menu/menu.tscn"

var _title := ""
var _subtitle := ""
var _stamp := ""
var _stamp_at := Vector2(868, 108)
var _cards: Array = [] # CardSprite
var _rewards: Array = []
var _picked := -1
var _hovered := -1
var _next: PaperButton
var _first: PaperButton
var _fragments := 0
var _ashes := 0
var _ledger: Array = [] # [rótulo, valor]
var _sfx: Sfx


func _init(sfx: Sfx) -> void:
	_sfx = sfx
	size = Vector2(1280, 720)
	z_index = 8
	mouse_filter = Control.MOUSE_FILTER_STOP
	modulate.a = 0.0


func _ready() -> void:
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)


func show_victory(rival: String, rewards: Array, faces: CardFaces, fragments := 0, ashes := 0) -> void:
	_fragments = fragments
	_ashes = ashes
	show_reward("Vitória", Idioma.t("%s caiu. Escolha uma lembrança: ela toma o lugar de um Husk.") % Idioma.t(rival), "vencido", rewards, faces, "Voltar ao mapa")


# Escolha de 1 entre 3 lembranças; serve para a vitória e para as salas de lembrança.
func show_reward(title: String, subtitle: String, stamp: String, rewards: Array, faces: CardFaces, button: String) -> void:
	_title = title
	_subtitle = subtitle
	_stamp = stamp
	_rewards = rewards
	for i in rewards.size():
		var card := CardSprite.new(faces.texture(rewards[i]))
		add_child(card)
		card.scale = Vector2.ONE * CARD_SCALE
		card.position = Vector2(640 + (i - 1) * CARD_GAP, CARD_Y) - CardFace.SIZE / 2
		card.flip_in()
		_cards.append(card)
	_next = _add_button(button, Color("c08a3c"), 584, func() -> void: next_fight.emit(_rewards[_picked]))
	_next.disabled = true
	queue_redraw()


# `last`: no nível em que perder encerra a run, não há nova tentativa.
func show_defeat(rival: String, last := false) -> void:
	_title = "Derrota"
	_subtitle = Idioma.t("A sua mão se fechou. %s venceu.") % Idioma.t(rival)
	_stamp = "esquecido"
	_ledger = _summary()
	if not last:
		_add_button("Tentar de novo", Color("c08a3c"), 458, func() -> void: retry.emit())
	_add_button("Nova run", UiStyle.PAPER, 520, func() -> void: restart.emit())
	_add_button("Menu principal", UiStyle.PAPER, 582, func() -> void: Transition.to(MENU_SCENE))
	_first.grab_focus.call_deferred()
	queue_redraw()


# `opened`: o nível de dificuldade que esta vitória abriu, ou 0.
func show_run_won(opened := 0) -> void:
	_title = "Fim do caminho"
	_subtitle = "Você venceu o último rival."
	if opened > 0:
		_subtitle = Idioma.t(_subtitle) + " " + Idioma.t("O nível %d se abriu.") % opened
	_stamp = "completo"
	_ledger = _summary()
	_add_button("Modo infinito", Color("c08a3c"), 458, func() -> void: endless.emit())
	_add_button("Jogar de novo", UiStyle.PAPER, 520, func() -> void: restart.emit())
	_add_button("Menu principal", UiStyle.PAPER, 582, func() -> void: Transition.to(MENU_SCENE))
	_first.grab_focus.call_deferred()
	queue_redraw()


func _summary() -> Array:
	var run := RunState.summary()
	return [
		["Rivais vencidos", str(run["defeated"])],
		["Salas atravessadas", Idioma.t("%d de %d") % [run["rooms"], run["total"]]],
		["Lembranças no baralho", str(run["memories"])],
		["Fragmentos", str(run["fragments"])],
		["Cinzas ganhas", str(RunState.ashes)],
	]


func _add_button(text: String, tone: Color, y: float, action: Callable) -> PaperButton:
	var button := PaperButton.new(text, tone)
	button.focus_mode = Control.FOCUS_ALL
	button.position = Vector2(490, y)
	button.size = Vector2(300, 50)
	button.pressed.connect(func() -> void:
		_sfx.play(&"carimbo")
		action.call())
	add_child(button)
	if _first == null:
		_first = button
	return button


func _card_at(at: Vector2) -> int:
	for i in _cards.size():
		var card: Control = _cards[i]
		if Rect2(Vector2.ZERO, card.size).has_point(card.get_transform().affine_inverse() * at):
			return i
	return -1


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var over := _card_at(event.position)
		if over != _hovered:
			_hovered = over
			if over >= 0:
				_sfx.play(&"passar", 0.15)
			_arrange()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var clicked := _card_at(event.position)
		if clicked >= 0:
			_choose(clicked)


# Setas escolhem a carta; Enter confirma pelo botão, que fica marcado.
func _input(event: InputEvent) -> void:
	if _cards.is_empty():
		return
	var step := 0
	if event.is_action_pressed("ui_left"):
		step = -1
	elif event.is_action_pressed("ui_right"):
		step = 1
	if step == 0:
		return
	get_viewport().set_input_as_handled()
	if _picked < 0:
		_choose(0 if step > 0 else _cards.size() - 1)
	else:
		_choose(wrapi(_picked + step, 0, _cards.size()))


func _choose(index: int) -> void:
	_picked = index
	_next.disabled = false
	_next.grab_focus()
	_sfx.play(&"baixar")
	_arrange()
	queue_redraw()


# A escolhida sobe; as outras apagam um pouco.
func _arrange() -> void:
	for i in _cards.size():
		var card: CardSprite = _cards[i]
		var raised := i == _picked or i == _hovered
		card.lift = 0.8 if raised else 0.0
		card.position.y = CARD_Y - CardFace.SIZE.y / 2 - (18 if raised else 0)
		card.modulate = Color.WHITE if _picked < 0 or i == _picked else Color(0.55, 0.5, 0.45)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.01, 0.0, 0.78))
	UiStyle.draw_paper(self, SHEET, UiStyle.PAPER, 41, Vector2(10, 14))
	var heading := UiStyle.title_font(0.8)
	var headline := Idioma.t(_title)
	draw_string(heading, Vector2(SHEET.position.x, 134), headline, HORIZONTAL_ALIGNMENT_CENTER, SHEET.size.x, Idioma.fit(heading, headline, SHEET.size.x - 60, 54), UiStyle.INK)
	draw_line(Vector2(340, 154), Vector2(940, 154), UiStyle.INK, 2.5)
	var below := Idioma.t(_subtitle)
	draw_string(UiStyle.text_font(), Vector2(SHEET.position.x, 188), below, HORIZONTAL_ALIGNMENT_CENTER, SHEET.size.x, Idioma.fit(UiStyle.text_font(), below, SHEET.size.x - 40, 22), UiStyle.INK)
	if not _cards.is_empty():
		var hint := Idioma.t("Clique numa lembrança ou use as setas")
		if _picked >= 0:
			hint = Idioma.t("%s vai para o seu baralho") % Idioma.t(_rewards[_picked].title)
		draw_string(UiStyle.typed_font(), Vector2(SHEET.position.x, 560), hint, HORIZONTAL_ALIGNMENT_CENTER, SHEET.size.x, 16, Color(UiStyle.INK, 0.7))
	if _fragments > 0:
		draw_texture_rect_region(SHARDS, Rect2(306, 588, 40, 40), Rect2(0, 0, 256, 256))
		draw_string(UiStyle.title_font(0.7), Vector2(350, 618), "+%d" % _fragments, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, UiStyle.INK)
	if _ashes > 0:
		draw_string(UiStyle.typed_font(), Vector2(310, 644), Idioma.t("+%d cinzas") % _ashes, HORIZONTAL_ALIGNMENT_LEFT, 170, 18, UiStyle.INK)
	_draw_ledger()
	if not _stamp.is_empty():
		draw_set_transform(_stamp_at, 0.16)
		draw_rect(Rect2(-96, -22, 192, 40), UiStyle.WAX, false, 4.0)
		var mark := Idioma.t(_stamp).to_upper()
		draw_string(UiStyle.typed_font(), Vector2(-96, 6), mark, HORIZONTAL_ALIGNMENT_CENTER, 192, Idioma.fit(UiStyle.typed_font(), mark, 180, 17), UiStyle.WAX)
		draw_set_transform(Vector2.ZERO)


# Resumo em forma de livro-caixa: rótulo, pontilhado e valor batido à máquina.
func _draw_ledger() -> void:
	var label_font := UiStyle.text_font()
	var value_font := UiStyle.typed_font()
	for i in _ledger.size():
		var y := LEDGER.position.y + i * LEDGER.size.y
		var label := Idioma.t(_ledger[i][0])
		var value: String = _ledger[i][1]
		draw_string(label_font, Vector2(LEDGER.position.x, y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, UiStyle.INK)
		var value_width := value_font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var x := LEDGER.position.x + label_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x + 12.0
		while x < LEDGER.end.x - value_width - 12.0:
			draw_circle(Vector2(x, y - 5), 1.3, Color(UiStyle.INK, 0.5))
			x += 9.0
		draw_string(value_font, Vector2(LEDGER.end.x - value_width, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UiStyle.INK)
