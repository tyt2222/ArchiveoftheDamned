class_name FingerMarks
extends Control

# Cinco lacres ao lado de cada mão: um por dedo. O lacre vai sumindo conforme o dedo é ferido.
const GAP := 27.0
const RADIUS := 10.0

var resist := 3
var life := 15:
	set(value):
		life = value
		queue_redraw()
var calling := false: # a mão é o alvo do ataque
	set(value):
		calling = value
		_watch()
var preview := -1: # a vida depois do golpe que está para vir; -1 sem prévia
	set(value):
		preview = value
		_watch()
var tired := 0: # o que o cansaço vai tirar no próximo turno
	set(value):
		tired = value
		_watch()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_watch()


func _watch() -> void:
	set_process(calling or _after() >= 0)
	queue_redraw()


# A vida que a prévia mostra: a do golpe, se houver; senão a do cansaço; -1 sem nenhuma.
func _after() -> int:
	if preview >= 0 and preview < life:
		return preview
	if tired > 0:
		return maxi(life - tired, 0)
	return -1


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
	var after := _after()
	for i in 5:
		var at := Vector2(i * GAP, 0.0)
		if calling:
			draw_circle(at, RADIUS + 3.0 + beat * 4.0, Color(1.0, 0.83, 0.35, 0.18 + beat * 0.3))
		draw_circle(at + Vector2(2, 3), RADIUS + 1.0, Color(0, 0, 0, 0.45))
		draw_circle(at, RADIUS, Color("2a1c14"))
		if after >= 0: # o que vai se perder pisca, claro, por baixo do que fica
			_wax(at, float(life - i * resist) / resist, Color(1.0, 0.78, 0.55, 0.35 + beat * 0.5))
			_wax(at, float(after - i * resist) / resist, UiStyle.WAX)
		else:
			_wax(at, float(life - i * resist) / resist, UiStyle.WAX)
		draw_arc(at, RADIUS, 0.0, TAU, 32, Color("e8c88a", 0.75), 1.6, true)
	if after >= 0:
		var text := "-%d" % (life - after)
		if not (preview >= 0 and preview < life):
			text = Idioma.t("-%d cansaço") % (life - after)
		var font := UiStyle.title_font(0.6)
		draw_string(font, Vector2(-RADIUS + 2, RADIUS + 26), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0, 0, 0, 0.55))
		draw_string(font, Vector2(-RADIUS, RADIUS + 24), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("ff8a6a"))


# O lacre cheio até `part` (0 a 1), em fatia de relógio.
func _wax(at: Vector2, part: float, color: Color) -> void:
	part = clampf(part, 0.0, 1.0)
	if part >= 1.0:
		draw_circle(at, RADIUS, color)
	elif part > 0.0:
		var slice := PackedVector2Array([at])
		for step in 25:
			slice.append(at + Vector2.from_angle(-PI / 2 + TAU * part * step / 24.0) * RADIUS)
		draw_colored_polygon(slice, color)
