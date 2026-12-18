class_name DemoNote
extends Control

# Só no navegador: antes do tutorial, avisa que ali se joga apenas o tutorial e deixa escolher a língua; no fim, lembra
# que o jogo inteiro se baixa na página, logo abaixo.
signal closed

const START := ["Só uma amostra", "No navegador dá para jogar só o tutorial.\nO jogo completo, com muito mais conteúdo,\njá está disponível para baixar logo abaixo desta janela.", "Começar"]
const END := ["Fim da amostra", "O jogo completo, com oito níveis, seis rivais\ne a história inteira, já está disponível\npara baixar logo abaixo desta janela.", "Jogar de novo"]
const WIDTH := 600.0

static var seen := false # o aviso do começo sai uma vez por visita à página

var _lines: Array
var _sheet: Rect2
var _ok: PaperButton
var _picks := {} # língua -> botão


# `lines`: START ou END. Com `languages`, uma fileira para escolher a língua antes de começar.
func _init(lines: Array, languages := false) -> void:
	_lines = lines
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var height := 300.0 + (58.0 if languages else 0.0)
	_sheet = Rect2((1280 - WIDTH) / 2, (720 - height) / 2, WIDTH, height)
	if languages:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.position = Vector2(_sheet.position.x + 30, _sheet.end.y - 134)
		row.size = Vector2(WIDTH - 60, 42)
		add_child(row)
		for entry: Array in Idioma.LIST:
			var pick := PaperButton.new(entry[1], UiStyle.PAPER, UiStyle.INK, 16)
			pick.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED # cada língua com o próprio nome
			pick.focus_mode = Control.FOCUS_ALL
			pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pick.pressed.connect(_speak.bind(entry[0]))
			row.add_child(pick)
			_picks[entry[0]] = pick
		_mark(Settings._values["idioma"] if Settings._values["idioma"] != "" else Idioma.system())
	_ok = PaperButton.new(lines[2], Color("c08a3c"))
	_ok.focus_mode = Control.FOCUS_ALL
	_ok.position = Vector2(_sheet.get_center().x - 112, _sheet.end.y - 76)
	_ok.size = Vector2(224, 52)
	_ok.pressed.connect(_close)
	add_child(_ok)


# Mostra o bilhete por cima de tudo, na tela (fora da mesa 3D), e espera fechar.
static func show_over(tree: SceneTree, lines: Array, languages := false) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 18 # abaixo da Pausa (20)
	tree.root.add_child(layer)
	var note := DemoNote.new(lines, languages)
	layer.add_child(note)
	await note.closed
	layer.queue_free()


func _ready() -> void:
	_ok.grab_focus()


func _speak(code: String) -> void:
	Settings._set_value("idioma", code) # guarda a escolha e troca a língua já
	_mark(code)
	queue_redraw()


# A língua em uso fica dourada, como a aba aberta nos Ajustes.
func _mark(code: String) -> void:
	for key: String in _picks:
		_picks[key].tone(Color("c08a3c") if key == code else UiStyle.PAPER)


func _close() -> void:
	seen = true
	closed.emit()
	queue_free()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.01, 0.0, 0.7))
	UiStyle.draw_paper(self, _sheet, UiStyle.PAPER, 61, Vector2(8, 11))
	var title := Idioma.t(_lines[0])
	var text := Idioma.t(_lines[1])
	draw_string(UiStyle.title_font(0.7), Vector2(_sheet.position.x, _sheet.position.y + 50), title, HORIZONTAL_ALIGNMENT_CENTER, WIDTH, Idioma.fit(UiStyle.title_font(0.7), title, WIDTH - 30, 30), UiStyle.INK)
	draw_multiline_string(UiStyle.text_font(), Vector2(_sheet.position.x + 30, _sheet.position.y + 96), text, HORIZONTAL_ALIGNMENT_CENTER, WIDTH - 60, Idioma.fit_lines(UiStyle.text_font(), text, WIDTH - 60, 21, 3), 3, UiStyle.INK)
