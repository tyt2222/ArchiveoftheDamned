extends Control

# Tela de título: continuar a run salva, começar outra, rever o tutorial ou ler os créditos.
const TABLE := preload("res://art/fundo/mesa.png")
const LOGO := preload("res://icon.svg")
const TITLE := "Archive of the Damned"
const MAP_SCENE := "res://scenes/map/map.tscn"
const TUTORIAL_SCENE := "res://scenes/tutorial/tutorial.tscn"
const CREDITS_SHEET := Rect2(250, 50, 780, 620)
# [título, linhas]
const CREDITS := [
	["Sons e música (CC0)", [
		"Kenney: Casino Audio, RPG Audio",
		"rubberduck: 100 CC0 metal and wood SFX",
		"Luckius: Various Paper Sound Effects",
		"AntumDeluge: Fire Crackling",
		"qubodup: Punch, Impact",
		"Swishes Sound Pack",
		"cynicmusic: Victory Fanfare Short",
		"CleytonKauffman: Ambient Horror Track 01",
		"TinyWorlds: Horror Loop",
	]],
	["Fontes", [
		"IM Fell, de Igino Marini (SIL Open Font License 1.1)",
		"Fonte de máquina de escrever (Apache License 2.0)",
	]],
	["Motor", [
		"Godot Engine (licença MIT)",
	]],
]

var _sfx := Sfx.new()
var _light := TableLight.new(0.3)
var _buttons := VBoxContainer.new()
var _credits: Control


func _ready() -> void:
	theme = UiStyle.theme()
	add_child(_sfx)
	var table := TextureRect.new()
	table.texture = TABLE
	table.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	table.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	table.size = Vector2(1280, 720)
	add_child(table)
	add_child(_light)

	var logo := TextureRect.new()
	logo.texture = LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.position = Vector2(545, 40)
	logo.size = Vector2(190, 190)
	add_child(logo)

	var title := Label.new()
	title.text = TITLE
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(0, 240)
	title.size.x = 1280
	title.add_theme_font_override("font", UiStyle.title_font(0.7))
	title.add_theme_font_size_override("font_size", 66)
	title.add_theme_constant_override("outline_size", 12)
	add_child(title)

	_buttons.position = Vector2(490, 358)
	_buttons.custom_minimum_size.x = 300
	_buttons.add_theme_constant_override("separation", 12)
	add_child(_buttons)
	_build_buttons()


func _process(_delta: float) -> void:
	var flicker := sin(Time.get_ticks_msec() * 0.006) * 0.02
	_light.set_lights([
		{"at": Vector2(640, 150), "radius": 520.0, "strength": 0.75 + flicker},
		{"at": Vector2(640, 500), "radius": 460.0, "strength": 0.45},
	])


func _build_buttons() -> void:
	if RunState.has_run():
		_add_button("Continuar", Color("c08a3c"), _continue)
		_add_button("Nova run", UiStyle.PAPER, func() -> void:
			_confirm_loss("Começar outra run apaga o caminho que está salvo.", _new_run))
		_add_button("Tutorial", UiStyle.PAPER, func() -> void:
			_confirm_loss("Terminar o tutorial começa outra run e apaga a atual.", _tutorial))
	elif RunState.has_save():
		_add_button("Nova run", Color("c08a3c"), _new_run)
		_add_button("Tutorial", UiStyle.PAPER, _tutorial)
	else:
		_add_button("Começar", Color("c08a3c"), _tutorial)
	_add_button("Créditos", UiStyle.PAPER, _open_credits)
	_add_button("Sair", Color("b4705a"), func() -> void: get_tree().quit())


func _add_button(text: String, tone: Color, action: Callable) -> void:
	var button := PaperButton.new(text, tone)
	button.custom_minimum_size.y = 48
	button.pressed.connect(func() -> void:
		_sfx.play(&"carimbo")
		action.call())
	_buttons.add_child(button)


func _continue() -> void:
	RunState.load_run()
	Transition.to(MAP_SCENE)


func _new_run() -> void:
	RunState.start_run()
	Transition.to(MAP_SCENE)


func _tutorial() -> void:
	Transition.to(TUTORIAL_SCENE)


func _confirm_loss(text: String, action: Callable) -> void:
	var ask := ConfirmNote.new("Há uma run salva", text, "Continuar assim")
	add_child(ask)
	var yes: bool = await ask.answered
	ask.queue_free()
	if yes:
		action.call()


func _open_credits() -> void:
	_credits = Control.new()
	_credits.size = Vector2(1280, 720)
	_credits.mouse_filter = Control.MOUSE_FILTER_STOP
	_credits.draw.connect(_draw_credits)
	add_child(_credits)
	var close := PaperButton.new("Voltar", Color("c08a3c"))
	close.position = Vector2(540, 600)
	close.size = Vector2(200, 46)
	close.pressed.connect(func() -> void:
		_sfx.play(&"carimbo")
		_credits.queue_free())
	_credits.add_child(close)


func _draw_credits() -> void:
	_credits.draw_rect(Rect2(Vector2.ZERO, _credits.size), Color(0.02, 0.01, 0.0, 0.82))
	UiStyle.draw_paper(_credits, CREDITS_SHEET, UiStyle.PAPER, 61, Vector2(10, 14))
	var x := CREDITS_SHEET.position.x
	var width := CREDITS_SHEET.size.x
	_credits.draw_string(UiStyle.title_font(0.7), Vector2(x, 108), "Créditos", HORIZONTAL_ALIGNMENT_CENTER, width, 40, UiStyle.INK)
	var y := 150.0
	for block in CREDITS:
		_credits.draw_string(UiStyle.title_font(0.7), Vector2(x, y), block[0], HORIZONTAL_ALIGNMENT_CENTER, width, 24, UiStyle.WAX)
		y += 28.0
		for line: String in block[1]:
			_credits.draw_string(UiStyle.text_font(), Vector2(x, y), line, HORIZONTAL_ALIGNMENT_CENTER, width, 19, UiStyle.INK)
			y += 23.0
		y += 18.0
