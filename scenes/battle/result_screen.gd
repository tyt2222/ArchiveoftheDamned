class_name ResultScreen
extends Control

# Ficha de fim de combate: recompensa na vitória, nova chance na derrota.
signal next_fight(reward: CardData)
signal retry
signal restart

const SHEET := Rect2(260, 60, 760, 600)
const CARD_SCALE := 0.56

var _title := ""
var _subtitle := ""
var _stamp := ""
var _stamp_at := Vector2(868, 108)
var _cards: Array = [] # CardSprite
var _rewards: Array = []
var _picked := -1
var _hovered := -1
var _next: PaperButton
var _sfx: Sfx


func _init(sfx: Sfx) -> void:
	_sfx = sfx
	size = Vector2(1280, 720)
	z_index = 8
	mouse_filter = Control.MOUSE_FILTER_STOP


func show_victory(rival: String, rewards: Array, faces: CardFaces, fragments := 0) -> void:
	var note := "Escolha uma lembrança. Ela toma o lugar de um Husk."
	if fragments > 0:
		note += "  +%d fragmento%s" % [fragments, "" if fragments == 1 else "s"]
	show_reward("Vitória", note, "%s vencido" % rival, rewards, faces, "Voltar ao mapa")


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
		card.position = Vector2(640 + (i - 1) * 210, 355) - CardFace.SIZE / 2
		card.flip_in()
		_cards.append(card)
	_next = _add_button(button, Color("c08a3c"), 560, func() -> void: next_fight.emit(_rewards[_picked]))
	_next.disabled = true
	queue_redraw()


func show_defeat(rival: String) -> void:
	_title = "Derrota"
	_subtitle = "Você esqueceu tudo diante de %s." % rival
	_add_button("Tentar de novo", Color("c08a3c"), 360, func() -> void: retry.emit())
	_add_button("Recomeçar do primeiro", UiStyle.PAPER, 440, func() -> void: restart.emit())
	queue_redraw()


func show_run_won() -> void:
	_title = "Fim do caminho"
	_subtitle = "Você venceu o último rival."
	_stamp = "completo"
	_stamp_at = Vector2(640, 310)
	_add_button("Jogar de novo", Color("c08a3c"), 460, func() -> void: restart.emit())
	queue_redraw()


func _add_button(text: String, tone: Color, y: float, action: Callable) -> PaperButton:
	var button := PaperButton.new(text, tone)
	button.position = Vector2(490, y)
	button.size = Vector2(300, 52)
	button.pressed.connect(func() -> void:
		_sfx.play(&"carimbo")
		action.call())
	add_child(button)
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
			_picked = clicked
			_next.disabled = false
			_sfx.play(&"baixar")
			_arrange()


# A escolhida sobe; as outras apagam um pouco.
func _arrange() -> void:
	for i in _cards.size():
		var card: CardSprite = _cards[i]
		var raised := i == _picked or i == _hovered
		card.lift = 0.8 if raised else 0.0
		card.position.y = 355 - CardFace.SIZE.y / 2 - (18 if raised else 0)
		card.modulate = Color.WHITE if _picked < 0 or i == _picked else Color(0.55, 0.5, 0.45)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.01, 0.0, 0.78))
	UiStyle.draw_paper(self, SHEET, UiStyle.PAPER, 41, Vector2(10, 14))
	var heading := UiStyle.title_font(0.8)
	draw_string(heading, Vector2(SHEET.position.x, 134), _title, HORIZONTAL_ALIGNMENT_CENTER, SHEET.size.x, 54, UiStyle.INK)
	draw_line(Vector2(340, 154), Vector2(940, 154), UiStyle.INK, 2.5)
	draw_string(UiStyle.text_font(), Vector2(SHEET.position.x, 188), _subtitle, HORIZONTAL_ALIGNMENT_CENTER, SHEET.size.x, 23, UiStyle.INK)
	if not _stamp.is_empty():
		var big := 2.0 if _stamp_at.x == 640 else 1.0
		draw_set_transform(_stamp_at, 0.16, Vector2.ONE * big)
		draw_rect(Rect2(-96, -22, 192, 40), UiStyle.WAX, false, 4.0)
		draw_string(UiStyle.typed_font(), Vector2(-96, 6), _stamp.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 192, 17, UiStyle.WAX)
		draw_set_transform(Vector2.ZERO)
