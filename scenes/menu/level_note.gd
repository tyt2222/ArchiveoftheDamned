class_name LevelNote
extends Control

# Antes de uma run nova: a folha com os 8 níveis. Clicar numa linha ou as setas escolhem; cada nível soma as regras dos de cima.
signal answered(level: int) # 0 = desistiu

const SHEET := Rect2(300, 40, 680, 640)
const FIRST := 160.0
const LINE := 46.0

var _sfx: Sfx
var _level := 1
var _warning := ""
var _hovered := 0


func _init(sfx: Sfx, level: int, warning := "") -> void:
	_sfx = sfx
	_level = clampi(level, 1, AshBank.top_level())
	_warning = warning
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var start := _add_button("Começar", Color("c08a3c"), 410, func() -> void: answered.emit(_level))
	_add_button("Voltar", UiStyle.PAPER, 650, func() -> void: answered.emit(0))
	start.ready.connect(start.grab_focus)


func _ready() -> void:
	_sfx.play(&"pegar")
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)


func _add_button(text: String, tone: Color, x: float, action: Callable) -> PaperButton:
	var button := PaperButton.new(text, tone)
	button.focus_mode = Control.FOCUS_ALL
	button.position = Vector2(x, 612)
	button.size = Vector2(220, 48)
	button.pressed.connect(action)
	add_child(button)
	return button


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		answered.emit(0)
	elif event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
		get_viewport().set_input_as_handled()
		_choose(_level + (1 if event.is_action_pressed("ui_down") else -1))


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouse:
		return
	var over := 0
	if event.position.x > SHEET.position.x + 30 and event.position.x < SHEET.end.x - 30:
		over = floori((event.position.y - FIRST) / LINE) + 1
	over = over if over >= 1 and over <= AshBank.top_level() else 0
	if over != _hovered:
		_hovered = over
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if over > 0 else CURSOR_ARROW
		queue_redraw()
	if over > 0 and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_choose(over)


func _choose(level: int) -> void:
	level = clampi(level, 1, AshBank.top_level())
	if level == _level:
		return
	_level = level
	_sfx.play(&"passar", 0.15)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.01, 0.0, 0.72))
	UiStyle.draw_paper(self, SHEET, UiStyle.PAPER, 53, Vector2(10, 14))
	var left := SHEET.position.x + 44
	var width := SHEET.size.x - 88
	_line(UiStyle.title_font(0.7), "Dificuldade", Vector2(left, 98), width, 42, UiStyle.INK, HORIZONTAL_ALIGNMENT_CENTER)
	draw_line(Vector2(left + 60, 114), Vector2(left + width - 60, 114), UiStyle.INK, 2.5)
	_line(UiStyle.typed_font(), "Cada nível soma a regra dele às dos anteriores.", Vector2(left, 142), width, 16, Color(UiStyle.INK, 0.7), HORIZONTAL_ALIGNMENT_CENTER)
	for level in range(1, Difficulty.COUNT + 1):
		_draw_level(level, Vector2(left, FIRST + LINE * (level - 1)), width)
	var bonus := Idioma.t("Nível %d") % _level
	if _level > 1:
		bonus += " · " + Idioma.t("+%d%% de cinzas") % roundi(Difficulty.ASH_STEP * (_level - 1) * 100)
	_line(UiStyle.title_font(0.7), bonus, Vector2(left, 566), width, 24, UiStyle.WAX, HORIZONTAL_ALIGNMENT_CENTER)
	if _warning != "":
		_line(UiStyle.text_font(), _warning, Vector2(left, 594), width, 18, UiStyle.INK, HORIZONTAL_ALIGNMENT_CENTER)


# As regras que valem no nível escolhido ficam em tinta cheia; as outras, apagadas.
func _draw_level(level: int, at: Vector2, width: float) -> void:
	var tone := UiStyle.INK if level <= _level else Color(UiStyle.INK, 0.7 if level == _hovered else 0.45)
	if level == _level:
		tone = UiStyle.WAX
	var text: String = Difficulty.RULES[level]
	if level == AshBank.top_level() + 1:
		text = Idioma.t("Vença o nível %d para abrir.") % (level - 1)
	elif level > AshBank.top_level():
		text = "???"
	_line(UiStyle.title_font(0.7), str(level), at + Vector2(0, 32), 30, 28, tone)
	_line(UiStyle.text_font(), text, at + Vector2(40, 30), width - 40, 21, tone)
	draw_line(at + Vector2(0, LINE), at + Vector2(width, LINE), Color(UiStyle.INK, 0.16), 1.0)


func _line(font: Font, text: String, at: Vector2, width: float, font_size: int, tone: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var shown := Idioma.t(text)
	draw_string(font, at, shown, align, width, Idioma.fit(font, shown, width, font_size), tone)
