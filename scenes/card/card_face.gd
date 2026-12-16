class_name CardFace
extends Control

# Face da carta, desenhada a nanquim sobre papel velho.
# Enquanto não houver art/cartas/<id>.png, o retrato é um ponto de interrogação.
# Sem carta definida, desenha o verso.
const SIZE := Vector2(300, 420)
const ART := Rect2(34, 80, 232, 180)
const INK := Color("1f140e")
const PAPER := Color("d9bd8c")
const GAP_PAPER := Color("a89b7f")
const GOLD_PAPER := Color("e2b53e") # a carta que virou ouro
const WAX := Color("8a2b20")
const BUFF := Color("1f7a1f") # ataque aumentado por um terreno
const TINTS := { # lavagem de cor da emoção, atrás do retrato
	&"saudade": Color("b98a2e"), &"euforia": Color("c0612c"), &"luto": Color("6a5577"),
	&"raiva": Color("9c2f20"), &"ansiedade": Color("6f7a2e"), &"medo": Color("35427a"),
	&"desespero": Color("b2461a"), &"melancolia": Color("43708c"), &"vazio": Color("6b675e"),
	&"culpa": Color("6e4b34"), &"alivio": Color("4f8a76"), &"inveja": Color("4d7a2a"),
	&"vergonha": Color("a04f5c"), &"panico": Color("7d4f9a"), &"cansaco": Color("4f5872"),
	&"tedio": Color("7d7568"), &"timidez": Color("8a6f86"), &"furia": Color("a8321c"),
	&"teimosia": Color("7a6230"), &"pavor": Color("3a3f6e"), &"tristeza": Color("466a8a"),
	&"rancor": Color("66782a"), &"susto": Color("cc7a28"), &"curiosidade": Color("348a7c"),
	&"apego": Color("a83a5a"),
}
# COMPLETA é a do jogo; LAYOUT serve para exportar a moldura vazia.
enum Mode { COMPLETA, LAYOUT }

var card: CardData
var hp := -1
var atk_bonus := 0
var mode := Mode.COMPLETA

var _title: Font
var _typed: Font
var _random := RandomNumberGenerator.new()


func _init() -> void:
	size = SIZE
	_title = UiStyle.title_font(0.7)
	_typed = UiStyle.typed_font()


func _draw() -> void:
	if card == null:
		_draw_back()
		return
	_random.seed = hash(card.id)
	if card.id == &"tesouro" or String(card.id).ends_with("_ouro"):
		_draw_paper(GOLD_PAPER)
	else:
		_draw_paper(GAP_PAPER if card.is_gap else PAPER)
	_draw_frame()
	if card.is_gap and mode == Mode.COMPLETA:
		# A Lacuna (Husk) é só o ponto de interrogação, ocupando a carta: sem nome, arte, texto, ataque nem vida.
		_draw_question(Vector2(150, 210), 1.55, TINTS[&"vazio"], 260.0)
		_draw_cost()
		return
	_draw_portrait()
	_draw_title()
	_draw_cost()
	_draw_ability()
	_draw_stats()


# ---- traços básicos ----


func _jitter(amount: float) -> Vector2:
	return Vector2(_random.randf_range(-amount, amount), _random.randf_range(-amount, amount))


# Linha de pena: levemente tremida, nunca reta demais.
func _ink(points: Array, width := 3.0, color := INK, shake := 1.2) -> void:
	var path := PackedVector2Array()
	for i in points.size() - 1:
		var steps := maxi(int(points[i].distance_to(points[i + 1]) / 14.0), 1)
		for step in steps:
			path.append(points[i].lerp(points[i + 1], float(step) / steps) + _jitter(shake))
	path.append(points[-1])
	draw_polyline(path, color, width, true)


func _poly(points: Array, color := INK) -> void:
	draw_colored_polygon(PackedVector2Array(points), color)


func _ring(center: Vector2, radius: float, width := 3.0, color := INK) -> void:
	draw_arc(center, radius, 0.0, TAU, 40, color, width, true)


func _write(font: Font, text: String, at: Vector2, width: float, font_size: int, color := INK) -> void:
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, Idioma.fit(font, text, width, font_size), color)


# Folha com borda irregular, poucas manchas e beiradas queimadas de tempo.
func _draw_paper(color: Color) -> void:
	var edge := PackedVector2Array()
	var corners := [Vector2(5, 5), Vector2(SIZE.x - 5, 5), SIZE - Vector2(5, 5), Vector2(5, SIZE.y - 5)]
	for i in 4:
		for step in 18:
			edge.append(corners[i].lerp(corners[(i + 1) % 4], step / 18.0) + _jitter(3.2))
	draw_colored_polygon(edge, color)
	edge.append(edge[0])
	for layer in [[26.0, 0.07], [16.0, 0.10], [8.0, 0.16]]:
		draw_polyline(edge, Color(0.35, 0.18, 0.06, layer[1]), layer[0], true)
	# Duas ou três manchas largas e fracas de umidade; nada de pontinhos espalhados.
	for i in 3:
		var at := Vector2(_random.randf_range(60, SIZE.x - 60), _random.randf_range(60, SIZE.y - 60))
		for ring in 6:
			draw_circle(at, 70.0 - ring * 9.0, Color(0.45, 0.27, 0.1, 0.018))
	draw_polyline(edge, INK, 4.0, true)


# ---- frente ----


# Moldura a pena.
func _draw_frame() -> void:
	_ink([Vector2(17, 17), Vector2(283, 17), Vector2(283, 403), Vector2(17, 403), Vector2(17, 17)], 3.5)
	if card == null or not card.is_gap:
		_ink([Vector2(23, 74), Vector2(277, 74)], 2.5)
		_ink([Vector2(23, 266), Vector2(277, 266)], 2.5)


func _draw_title() -> void:
	var text := Idioma.t(card.title).to_upper() if mode == Mode.COMPLETA else ""
	var font_size := 30
	while font_size > 15 and _title.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > 244:
		font_size -= 1
	_write(_title, text, Vector2(24, 56), 252, font_size)


# Foco necessário: uma pequena chama por ponto.
func _draw_cost() -> void:
	if mode == Mode.LAYOUT:
		return
	for i in card.cost:
		var at := Vector2(258 - i * 24, 96)
		_poly([at + Vector2(0, -15), at + Vector2(8, -1), at + Vector2(7, 8), at + Vector2(0, 12), at + Vector2(-7, 8), at + Vector2(-8, -1)])
		draw_circle(at + Vector2(0, 5), 3.0, Color("e8b45a"))


func _art_path() -> String:
	return "res://art/cartas/%s.png" % String(card.id).trim_suffix("_sharp")


func _draw_portrait() -> void:
	if mode == Mode.LAYOUT:
		draw_rect(ART, Color("ff00ff")) # janela onde a ilustração entra
		return
	if ResourceLoader.exists(_art_path()):
		var picture: Texture2D = load(_art_path())
		var full := Vector2(picture.get_size())
		var crop := ART.size * minf(full.x / ART.size.x, full.y / ART.size.y)
		draw_texture_rect_region(picture, ART, Rect2((full - crop) / 2, crop))
		return
	var tint: Color = TINTS.get(card.emotion, TINTS[&"vazio"])
	_draw_question(ART.get_center() + Vector2(0, 4), ART.size.y / 190.0, tint, ART.size.x)


# O "?" provisório, com o brilho da emoção. `k` é o tamanho (1 = janela de 190 de altura).
func _draw_question(center: Vector2, k: float, tint: Color, width: float) -> void:
	for i in 22:
		draw_circle(center + _jitter(26 * k), _random.randf_range(30, 66) * k, Color(tint, 0.045))
	_write(_title, "?", Vector2(center.x - width / 2.0, center.y + 52 * k) + Vector2(3, 3), width, int(150 * k), Color(tint, 0.7))
	_write(_title, "?", Vector2(center.x - width / 2.0, center.y + 52 * k), width, int(150 * k))


func _draw_ability() -> void:
	if mode == Mode.LAYOUT:
		return
	if card.effects.is_empty():
		_write(_typed, Idioma.t("quem era?"), Vector2(30, 335), 240, 21)
		return
	if card.effects.size() > 1:
		_draw_two_abilities()
		return
	var text := _effect_text(card.effects[0])
	draw_multiline_string(_typed, Vector2(34, 292), text, HORIZONTAL_ALIGNMENT_CENTER, 232, Idioma.fit_lines(_typed, text, 232, 19, 4), 4, INK)


# Só o que a habilidade faz, sem o nome dela ("Rancor: ao cair, ..." vira "Ao cair, ..."), com a primeira letra maiúscula.
func _effect_text(effect: Effect) -> String:
	var parts := effect.describe().split(": ")
	var text := parts[parts.size() - 1]
	return text.substr(0, 1).to_upper() + text.substr(1)


# Com duas habilidades, cada uma ocupa até duas linhas.
func _draw_two_abilities() -> void:
	for i in 2:
		var text := _effect_text(card.effects[i])
		draw_multiline_string(_typed, Vector2(28, 292 + i * 44), text, HORIZONTAL_ALIGNMENT_CENTER, 244, Idioma.fit_lines(_typed, text, 244, 15, 2), 2, INK)


# Ataque junto à ponta de pena, habilidade em símbolo no meio, vida sobre o lacre.
func _draw_stats() -> void:
	if card.is_special():
		var word := "TERRENO" if card.is_terrain else ("MAGIA" if card.is_spell else "ARMADILHA")
		_write(_title, Idioma.t(word) if mode == Mode.COMPLETA else "", Vector2(24, 385), 252, 28 if word.length() < 9 else 24)
		return
	# Ataque no canto de baixo à esquerda, vida no da direita e a emoção no meio, tudo abaixo do texto da carta.
	var nib := Vector2(84, 371)
	draw_set_transform(nib, 0.0, Vector2(0.72, 0.72))
	_poly([Vector2(0, -22), Vector2(13, -1), Vector2(6, 17), Vector2(-6, 17), Vector2(-13, -1)])
	draw_line(Vector2(0, -18), Vector2(0, -2), PAPER, 2.0)
	draw_circle(Vector2.ZERO, 3.0, PAPER)
	draw_set_transform(Vector2.ZERO)
	var seal := Vector2(246, 370)
	var wax := PackedVector2Array()
	for i in 22:
		wax.append(seal + Vector2.from_angle(i * TAU / 22) * (23 if i % 2 == 0 else 20) + _jitter(1.2))
	draw_colored_polygon(wax, Color(WAX, 0.85))
	_ring(seal, 15, 1.6, Color("c0654c"))
	if mode == Mode.LAYOUT:
		return
	_draw_attack()
	_write(_typed, str(card.hp if hp < 0 else hp), seal + Vector2(-24, 11), 48, 32, Color("f3e3bd"))
	if card.stage != CardData.Stage.VAGA:
		draw_set_transform(Vector2(66, 100), -0.35)
		draw_rect(Rect2(-42, -15, 84, 27), WAX, false, 3.0)
		_write(_typed, Idioma.t(CardData.STAGE_NAMES[card.stage]).to_upper(), Vector2(-42, 6), 84, 18, WAX)
		draw_set_transform(Vector2.ZERO)


# Ataque aumentado: o número fica verde e maior, sobre um brilho, para saltar aos olhos na mesa.
func _draw_attack() -> void:
	if atk_bonus <= 0:
		_write(_typed, str(card.atk), Vector2(28, 385), 44, 42)
		return
	for i in 5:
		draw_circle(Vector2(48, 370), 30.0 - i * 4.0, Color(0.45, 0.95, 0.25, 0.14))
	var text := str(card.atk + atk_bonus - card.fed)
	draw_string_outline(_typed, Vector2(24, 387), text, HORIZONTAL_ALIGNMENT_CENTER, 52, 52, 10, Color("e9ffd0"))
	_write(_typed, text, Vector2(24, 387), 52, 52, BUFF)


# ---- verso ----


# Relógio parado em cima, fechadura no centro, ampulheta embaixo e chaves nos cantos.
func _draw_back() -> void:
	_random.seed = 5
	_draw_paper(Color("c3a67c"))
	_ink([Vector2(18, 18), Vector2(282, 18), Vector2(282, 402), Vector2(18, 402), Vector2(18, 18)], 6.0)
	_ink([Vector2(30, 30), Vector2(270, 30), Vector2(270, 390), Vector2(30, 390), Vector2(30, 30)], 2.5)

	var center := Vector2(150, 210)
	_ink([Vector2(150, 48), Vector2(256, 210), Vector2(150, 372), Vector2(44, 210), Vector2(150, 48)], 5.0)

	_ring(center, 56, 6.0)
	_ring(center, 45, 2.0)
	for i in 24:
		var ray := Vector2.from_angle(i * TAU / 24)
		draw_line(center + ray * 62, center + ray * (76 if i % 2 == 0 else 69), INK, 3.0, true)
	draw_circle(center + Vector2(0, -11), 16, INK)
	_poly([center + Vector2(-8, -4), center + Vector2(8, -4), center + Vector2(15, 30), center + Vector2(-15, 30)])

	var clock := Vector2(150, 108)
	_ring(clock, 22, 4.0)
	_ink([clock, clock + Vector2(0, -15)], 4.0, INK, 0.3)
	_ink([clock, clock + Vector2(11, 7)], 4.0, INK, 0.3)

	var glass := Vector2(150, 312)
	_poly([glass + Vector2(-16, -22), glass + Vector2(16, -22), glass])
	_poly([glass + Vector2(-16, 22), glass + Vector2(16, 22), glass])
	for y in [-24, 24]:
		_ink([glass + Vector2(-21, y), glass + Vector2(21, y)], 5.0, INK, 0.3)

	for corner in [[Vector2(66, 70), 0.8], [Vector2(234, 70), 2.35], [Vector2(66, 350), -0.8], [Vector2(234, 350), -2.35]]:
		draw_set_transform(corner[0], corner[1])
		_ring(Vector2(-14, 0), 10, 4.0)
		draw_line(Vector2(-4, 0), Vector2(24, 0), INK, 4.0, true)
		draw_line(Vector2(15, 0), Vector2(15, 10), INK, 4.0)
		draw_line(Vector2(23, 0), Vector2(23, 10), INK, 4.0)
		draw_set_transform(Vector2.ZERO)

	for side in [40, 260]:
		for i in 9:
			draw_line(Vector2(side - 6, 166 + i * 11), Vector2(side + 6, 166 + i * 11), INK, 3.0)
