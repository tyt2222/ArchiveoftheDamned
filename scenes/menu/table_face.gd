class_name TableFace
extends CardFace

# A frente das cartas do menu: os níveis de dificuldade e as melhorias da loja. O mesmo papel e a mesma moldura das cartas
# do jogo, com os desenhos a nanquim do mapa.
const SEAL := preload("res://art/mapa/lacre_2.png")

var heading := ""
var picture: Texture2D
var region := Rect2() # o pedaço da imagem; vazio = ela toda
var inked := true # a imagem é só o traço, em branco: pinta de tinta
var note: Control # desenho no lugar da imagem
var question := false # o ponto de interrogação dos Vazios
var body := ""
var foot := ""
var foot_tone := CardFace.WAX
var pips := Vector2i.ZERO # quantos lacres já tem, e de quantos
var sealed := false # um lacre grande no canto: nível já vencido


func _ready() -> void:
	if note != null:
		note.position = ART.get_center() - note.size / 2
		add_child(note)


func _draw() -> void:
	_random.seed = hash(heading)
	_draw_paper(PAPER)
	_draw_frame()
	_write(_title, Idioma.t(heading).to_upper(), Vector2(28, 56), 244, 32)
	if question:
		_draw_question(ART.get_center() + Vector2(0, 4), 0.95, TINTS[&"vazio"], ART.size.x)
	elif picture != null:
		var from := region if region.has_area() else Rect2(Vector2.ZERO, picture.get_size())
		var grown := minf((ART.size.x - 24) / from.size.x, (ART.size.y - 16) / from.size.y)
		var area := from.size * grown
		draw_texture_rect_region(picture, Rect2(ART.get_center() - area / 2, area), from, INK if inked else Color.WHITE)
	if body != "":
		var text := Idioma.t(body)
		var lines := 3 if pips.y > 0 else 4 # embaixo ainda vêm os lacres
		draw_multiline_string(_typed, Vector2(32, 294), text, HORIZONTAL_ALIGNMENT_CENTER, 236, Idioma.fit_lines(_typed, text, 236, 20, lines), -1, INK)
	for i in pips.y:
		var at := Vector2(50 + i * 34, 376)
		if i < pips.x:
			draw_texture_rect(SEAL, Rect2(at - Vector2(21, 21), Vector2(44, 44)), false)
		else:
			_ring(at, 11, 2.0, Color(INK, 0.55))
	if foot != "":
		_write(_title, foot, Vector2(170, 388) if pips.y > 0 else Vector2(28, 388), 100 if pips.y > 0 else 244, 38 if pips.y > 0 else 25, foot_tone)
	if sealed:
		draw_texture_rect(SEAL, Rect2(206, 190, 84, 84), false)
