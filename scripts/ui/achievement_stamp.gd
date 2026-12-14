class_name AchievementStamp
extends Control

# O ícone de uma conquista, como um selo postal: borda picotada, moldura, a arte e um carimbo de correio por cima.
# Sem arte (art/conquistas/<id>.png), o selo mostra um "?"; fechada, ele aparece apagado.
const STAMP := Vector2(88, 104) # o selo, sem a legenda
const TINTS := {
	"menino": Color("5d7fa8"), "gatuno": Color("6b5a8a"), "faminto": Color("a8452f"), "desenterrado": Color("5f7a4a"),
	"mercenaria": Color("8a3a3a"), "nobre": Color("b08a2e"), "estranho": Color("4f6b6b"),
	"final_pena": Color("2f4a6e"), "final_pagina": Color("7a6a55"),
}
const PAPER := Color("efe0b8")
const LOCKED_PAPER := Color("b5a98c")
const INK := Color("1f140e")

var id := ""
var unlocked := false
var caption := ""


func _init(achievement: String, open: bool, with_caption := true) -> void:
	id = achievement
	unlocked = open
	var info := Achievements.entry(id)
	caption = (Idioma.t(info[1]) if open else Idioma.t("Fechada")) if with_caption else ""
	custom_minimum_size = Vector2(STAMP.x + 52, STAMP.y + (40 if with_caption else 0) + 10)
	mouse_filter = Control.MOUSE_FILTER_PASS
	tooltip_text = Idioma.t(info[2])
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED


func _draw() -> void:
	var at := Vector2((size.x - STAMP.x) / 2.0, 4.0)
	paint(self, id, at, 1.0, unlocked)
	if not caption.is_empty():
		var font := UiStyle.text_font()
		var text := caption
		draw_multiline_string(font, Vector2(2, at.y + STAMP.y + 20), text, HORIZONTAL_ALIGNMENT_CENTER, size.x - 4, 15, 2, Color(INK, 1.0 if unlocked else 0.55))


# Desenha o selo com o canto de cima à esquerda em `at`; `scale` o aumenta ou diminui.
static func paint(canvas: CanvasItem, achievement: String, at: Vector2, scale: float, open: bool) -> void:
	var tint: Color = TINTS.get(achievement, Color("6b5a4a")) if open else Color("8a8070")
	canvas.draw_set_transform(at, 0.0, Vector2(scale, scale))
	var rect := Rect2(Vector2.ZERO, STAMP)
	var edge := _scallop(rect)
	var shadow := PackedVector2Array()
	for point in edge:
		shadow.append(point + Vector2(2.5, 3.5))
	canvas.draw_colored_polygon(shadow, Color(0, 0, 0, 0.3))
	canvas.draw_colored_polygon(edge, PAPER if open else LOCKED_PAPER)
	var frame := Rect2(9, 9, STAMP.x - 18, STAMP.y - 18)
	canvas.draw_rect(frame, Color(tint, 0.14 if open else 0.08))
	canvas.draw_rect(frame, Color(tint, 0.9 if open else 0.45), false, 2.0)
	canvas.draw_rect(frame.grow(-4), Color(tint, 0.5 if open else 0.25), false, 1.0)
	var font := UiStyle.title_font(0.5)
	canvas.draw_string(font, Vector2(0, 24), "ARQUIVO", HORIZONTAL_ALIGNMENT_CENTER, STAMP.x, 11, Color(tint, 0.95 if open else 0.5))
	canvas.draw_set_transform(at + Vector2(STAMP.x / 2.0, STAMP.y / 2.0 + 4.0) * scale, 0.0, Vector2(scale, scale))
	var art_path := "res://art/conquistas/%s.png" % achievement
	if open and ResourceLoader.exists(art_path):
		# Arte própria: um PNG por conquista em art/conquistas/<id>.png, que cabe na moldura do selo.
		var art: Texture2D = load(art_path)
		canvas.draw_texture_rect(art, Rect2(-34.0, -40.0, 68.0, 68.0), false)
	else:
		# Enquanto não há arte, o selo leva um "?" (colorido se aberta, apagado se fechada).
		canvas.draw_string(font, Vector2(-30, 18), "?", HORIZONTAL_ALIGNMENT_CENTER, 60, 52, Color(tint, 0.9 if open else 0.55))
	# O carimbo de correio por cima, torto, só nas abertas.
	if open:
		canvas.draw_set_transform(at + Vector2(STAMP.x - 22.0, STAMP.y - 26.0) * scale, -0.3, Vector2(scale, scale))
		var post := Color(INK, 0.38)
		canvas.draw_arc(Vector2.ZERO, 17.0, 0.0, TAU, 28, post, 1.6, true)
		canvas.draw_arc(Vector2.ZERO, 12.0, 0.0, TAU, 24, post, 1.0, true)
		for i in 3:
			canvas.draw_line(Vector2(-34, -6 + i * 6), Vector2(-17, -6 + i * 6), post, 1.4, true)
	canvas.draw_set_transform(Vector2.ZERO)


# Borda picotada: pequenos meios círculos cortados para dentro ao longo dos quatro lados.
static func _scallop(rect: Rect2, pitch := 10.0, radius := 3.0) -> PackedVector2Array:
	var points := PackedVector2Array()
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for i in 4:
		var from: Vector2 = corners[i]
		var to: Vector2 = corners[(i + 1) % 4]
		var length := from.distance_to(to)
		var count := maxi(int(length / pitch), 1)
		var along := (to - from) / length
		var inward := Vector2(-along.y, along.x)
		for k in count:
			points.append(from + along * (k * length / count))
			var middle := from + along * ((k + 0.5) * length / count)
			for step in 9:
				var angle := PI * step / 8.0
				points.append(middle + (-along * cos(angle) + inward * sin(angle)) * radius)
	return points
