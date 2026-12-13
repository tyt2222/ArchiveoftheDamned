class_name CardFace
extends Control

# Face da carta, desenhada a nanquim sobre papel velho.
# Enquanto não houver art/cartas/<id>.png, o retrato é um ponto de interrogação.
# Sem carta definida, desenha o verso.
const SIZE := Vector2(300, 420)
const ART := Rect2(34, 80, 232, 190)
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
const EMOTIONS := { # o nome de cada emoção, com acento
	&"alivio": "Alívio", &"ansiedade": "Ansiedade", &"apego": "Apego", &"cansaco": "Cansaço", &"culpa": "Culpa",
	&"curiosidade": "Curiosidade", &"desespero": "Desespero", &"euforia": "Euforia", &"furia": "Fúria", &"inveja": "Inveja",
	&"luto": "Luto", &"medo": "Medo", &"melancolia": "Melancolia", &"panico": "Pânico", &"pavor": "Pavor",
	&"raiva": "Raiva", &"rancor": "Rancor", &"saudade": "Saudade", &"susto": "Susto", &"tedio": "Tédio",
	&"teimosia": "Teimosia", &"timidez": "Timidez", &"tristeza": "Tristeza", &"vazio": "Vazio", &"vergonha": "Vergonha",
}
# Cartas que repetem uma habilidade usam o mesmo símbolo.
const SYMBOLS := {"thorn": "knot", "murmur": "wick", "jolt": "rust", "gloom": "slump",
		"pry": "creak", "quake": "maw", "spite": "gnash"}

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
	_draw_portrait()
	_draw_emotion_name()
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
	_ink([Vector2(23, 74), Vector2(277, 74)], 2.5)
	_ink([Vector2(23, 332), Vector2(277, 332)], 3.0)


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
	var center := ART.get_center() + Vector2(0, 6)
	for i in 22:
		draw_circle(center + _jitter(26), _random.randf_range(30, 66), Color(tint, 0.045))
	# Hachuras em volta, como uma gravura inacabada.
	for i in 70:
		var ray := Vector2.from_angle(_random.randf() * TAU)
		var from := center + ray * _random.randf_range(74, 88)
		draw_line(from, from + ray * _random.randf_range(5, 17), Color(INK, 0.55), 1.5, true)
	_write(_title, "?", Vector2(ART.position.x, center.y + 52) + Vector2(3, 3), ART.size.x, 150, Color(tint, 0.7))
	_write(_title, "?", Vector2(ART.position.x, center.y + 52), ART.size.x, 150)


# Para quem não distingue as cores: o nome da emoção escrito no canto do retrato (ajuste de acessibilidade).
func _draw_emotion_name() -> void:
	if mode == Mode.LAYOUT or not Settings.emotion_names or card.is_special() or card.is_gap:
		return
	var text := Idioma.t(EMOTIONS.get(card.emotion, String(card.emotion).capitalize()))
	var size := Idioma.fit(_typed, text, ART.size.x - 16, 17)
	var at := ART.position + Vector2(8, ART.size.y - 9)
	draw_string_outline(_typed, at, text, HORIZONTAL_ALIGNMENT_LEFT, ART.size.x - 16, size, 6, Color(PAPER, 0.95))
	draw_string(_typed, at, text, HORIZONTAL_ALIGNMENT_LEFT, ART.size.x - 16, size, INK)


func _draw_ability() -> void:
	if mode == Mode.LAYOUT:
		return
	var text := card.effects_text()
	if text.is_empty():
		_write(_typed, Idioma.t("quem era?"), Vector2(30, 306), 240, 21)
		return
	if card.effects.size() > 1:
		_draw_two_abilities()
		return
	var parts := text.split(": ")
	_write(_title, parts[0].to_upper(), Vector2(30, 291), 240, 21)
	if parts.size() > 1:
		draw_multiline_string(_typed, Vector2(34, 310), parts[1], HORIZONTAL_ALIGNMENT_CENTER, 232, Idioma.fit_lines(_typed, parts[1], 232, 16, 2), 2, INK)


# Com duas habilidades, cada uma ocupa um nome e uma linha curta.
func _draw_two_abilities() -> void:
	var tall := TranslationServer.get_locale().begins_with("zh") # ideogramas ocupam mais altura
	for i in 2:
		var parts: PackedStringArray = card.effects[i].describe().split(": ")
		_write(_title, parts[0].to_upper(), Vector2(30, (283 if tall else 284) + i * 25), 240, 13 if tall else 15)
		if parts.size() > 1:
			_write(_typed, parts[1], Vector2(28, (295 if tall else 296) + i * 25), 244, 11 if tall else 13)


# Ataque junto à ponta de pena, habilidade em símbolo no meio, vida sobre o lacre.
func _draw_stats() -> void:
	if card.is_special():
		var word := "TERRENO" if card.is_terrain else ("MAGIA" if card.is_spell else "ARMADILHA")
		_write(_title, Idioma.t(word) if mode == Mode.COMPLETA else "", Vector2(24, 379), 252, 32 if word.length() < 9 else 26)
		return
	var nib := Vector2(80, 366)
	_poly([nib + Vector2(0, -22), nib + Vector2(13, -1), nib + Vector2(6, 17), nib + Vector2(-6, 17), nib + Vector2(-13, -1)])
	draw_line(nib + Vector2(0, -18), nib + Vector2(0, -2), PAPER, 2.0)
	draw_circle(nib, 3.0, PAPER)
	var seal := Vector2(238, 368)
	var wax := PackedVector2Array()
	for i in 22:
		wax.append(seal + Vector2.from_angle(i * TAU / 22) * (30 if i % 2 == 0 else 26) + _jitter(1.5))
	draw_colored_polygon(wax, Color(WAX, 0.85))
	_ring(seal, 20, 2.0, Color("c0654c"))
	if mode == Mode.LAYOUT:
		return
	_draw_attack()
	_write(_typed, str(card.hp if hp < 0 else hp), seal + Vector2(-30, 13), 60, 40, Color("f3e3bd"))
	_draw_symbol(Vector2(150, 367))
	if card.stage != CardData.Stage.VAGA:
		draw_set_transform(Vector2(66, 100), -0.35)
		draw_rect(Rect2(-42, -15, 84, 27), WAX, false, 3.0)
		_write(_typed, Idioma.t(CardData.STAGE_NAMES[card.stage]).to_upper(), Vector2(-42, 6), 84, 18, WAX)
		draw_set_transform(Vector2.ZERO)


# Aumentado, o número fica verde e maior, sobre um brilho, para saltar aos olhos na mesa.
func _draw_attack() -> void:
	if atk_bonus <= 0:
		_write(_typed, str(card.atk), Vector2(22, 387), 44, 48)
		return
	for i in 5:
		draw_circle(Vector2(44, 370), 36.0 - i * 5.0, Color(0.45, 0.95, 0.25, 0.14))
	var text := str(card.atk + atk_bonus)
	draw_string_outline(_typed, Vector2(18, 390), text, HORIZONTAL_ALIGNMENT_CENTER, 52, 62, 10, Color("e9ffd0"))
	_write(_typed, text, Vector2(18, 390), 52, 62, BUFF)


# Um símbolo próprio para cada habilidade.
func _draw_symbol(at: Vector2) -> void:
	if card.effects.is_empty():
		return
	draw_set_transform(at)
	_ring(Vector2.ZERO, 27, 3.0)
	var shape := String(card.id).trim_suffix("_sharp")
	match SYMBOLS.get(shape, shape):
		"tether": # dois aros presos por um fio
			_ring(Vector2(-12, 7), 7, 3.5)
			_ring(Vector2(12, -7), 7, 3.5)
			draw_line(Vector2(-7, 4), Vector2(7, -4), INK, 3.0, true)
		"wick": # vela
			_poly([Vector2(-6, -2), Vector2(6, -2), Vector2(6, 17), Vector2(-6, 17)])
			_poly([Vector2(0, -19), Vector2(6, -9), Vector2(0, -4), Vector2(-6, -9)])
		"rust": # setas de pressa
			for x in [-12, 0, 12]:
				draw_polyline(PackedVector2Array([Vector2(x - 6, -12), Vector2(x + 5, 0), Vector2(x - 6, 12)]), INK, 4.0, true)
		"slump": # peso de balança
			_poly([Vector2(-15, 15), Vector2(-9, -6), Vector2(9, -6), Vector2(15, 15)])
			_ring(Vector2(0, -11), 6, 3.0)
		"maw": # estalo
			var burst := PackedVector2Array()
			for i in 16:
				burst.append(Vector2.from_angle(i * TAU / 16) * (19 if i % 2 == 0 else 8))
			draw_colored_polygon(burst, INK)
		"creak": # olho
			draw_polyline(PackedVector2Array([Vector2(-18, 0), Vector2(-8, -10), Vector2(8, -10), Vector2(18, 0), Vector2(8, 10), Vector2(-8, 10), Vector2(-18, 0)]), INK, 3.0, true)
			draw_circle(Vector2.ZERO, 6, INK)
		"lurk": # lua minguante
			draw_circle(Vector2.ZERO, 16, INK)
			draw_circle(Vector2(8, -5), 13, PAPER)
		"shriek": # ondas de grito
			draw_circle(Vector2(-12, 0), 5, INK)
			for radius in [11, 19, 27]:
				draw_arc(Vector2(-12, 0), radius, -0.7, 0.7, 12, INK, 3.0, true)
		"knot": # nó
			_ring(Vector2(-7, 0), 10, 4.0)
			_ring(Vector2(7, 0), 10, 4.0)
		"chime": # sino
			_poly([Vector2(-14, 10), Vector2(-8, -8), Vector2(0, -14), Vector2(8, -8), Vector2(14, 10)])
			draw_circle(Vector2(0, 15), 4, INK)
		"gnash": # presa atravessando uma linha
			_poly([Vector2(-8, -18), Vector2(8, -18), Vector2(0, 19)])
			draw_line(Vector2(-18, 3), Vector2(18, 3), INK, 3.0)
		"moth": # asas
			_poly([Vector2(0, 0), Vector2(-19, -13), Vector2(-14, 12)])
			_poly([Vector2(0, 0), Vector2(19, -13), Vector2(14, 12)])
		"wail": # boca aberta
			_ring(Vector2.ZERO, 17, 3.0)
			draw_circle(Vector2(0, 3), 9, INK)
		"dusk": # sol se pondo
			draw_arc(Vector2(0, 5), 13, PI, TAU, 20, INK, 5.0, true)
			for y in [7, 15]:
				draw_line(Vector2(-18, y), Vector2(18, y), INK, 3.0)
		"drip": # gotas
			for drop in [Vector2(-10, -4), Vector2(9, -9), Vector2(3, 10)]:
				_poly([drop + Vector2(0, -9), drop + Vector2(5, 1), drop + Vector2(0, 6), drop + Vector2(-5, 1)])
	draw_set_transform(Vector2.ZERO)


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
