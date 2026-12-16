class_name Bookmark
extends Control

# Um marcador do livro: uma tira de couro que sai de trás da folha. O da parte aberta fica mais para fora.
# Só se vê até a beirada da folha: quem corta é o pai, que termina ali.
signal pressed

const SIZE := Vector2(160, 60)
const REST := 24.0
const OVER := 14.0
const CHOSEN := 4.0
const TEXT := Vector2(18, 103) # onde o nome começa e a largura dele, com o marcador em repouso

var chosen := false
var _name: String
var _leather: Texture2D
var _over := false


func _init(label: String, leather: Texture2D) -> void:
	_name = label
	_leather = leather
	size = SIZE
	position.x = REST + TEXT.x + TEXT.y # começa escondido atrás da folha
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func() -> void: _over = true)
	mouse_exited.connect(func() -> void: _over = false)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var goal := CHOSEN if chosen else (OVER if _over else REST)
	if absf(position.x - goal) > 0.05:
		position.x = lerpf(position.x, goal, 1.0 - exp(-14.0 * delta))
	var light := Color.WHITE if chosen else (Color(0.88, 0.86, 0.84) if _over else Color(0.66, 0.63, 0.6))
	if not modulate.is_equal_approx(light):
		modulate = modulate.lerp(light, 1.0 - exp(-14.0 * delta))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		pressed.emit()


func _draw() -> void:
	draw_texture_rect(_leather, Rect2(Vector2.ZERO, SIZE), false)
	var font := UiStyle.title_font(0.5)
	var text := Idioma.t(_name)
	var tall := Idioma.fit(font, text, TEXT.y, 19)
	var at := Vector2(TEXT.x, 28.0 + tall * 0.33)
	draw_string(font, at + Vector2(0, 1.5), text, HORIZONTAL_ALIGNMENT_CENTER, TEXT.y, tall, Color(0.05, 0.02, 0.01, 0.8))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, TEXT.y, tall, Color("ecd9b0"))
