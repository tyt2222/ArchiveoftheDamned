extends Control

# Tela de título: o nome à luz de uma vela e as opções como fichas de arquivo sobre a mesa.
const TABLE := preload("res://art/fundo/mesa.png")
const LOGO := preload("res://art/logo/mao.png")
const MAP_SCENE := "res://scenes/map/map.tscn"
const TUTORIAL_SCENE := "res://scenes/tutorial/tutorial.tscn"
const LEFT := 350.0 # centro da coluna do nome
const CARD_X := 790.0
const CARD_GAP := 14.0
const TILTS := [-0.018, 0.012, -0.008, 0.016, -0.012, 0.01]
const CANDLE := Vector2(350, 620)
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
var _light := TableLight.new(0.2)
var _art := Control.new()
var _cards: Array = []
var _dealt := false
var _credits: Control
var _credits_card: MenuCard
var _time := 0.0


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
	_add_dust()
	_art.size = Vector2(1280, 720)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.draw.connect(_draw_art)
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS # a mão é grande; reduzida, sem mipmaps a hachura cintila
	add_child(_art)
	_build_cards()
	_deal()


func _process(delta: float) -> void:
	_time += delta
	var flicker := sin(_time * 7.0) * 0.04 + sin(_time * 13.0) * 0.02
	_light.set_lights([
		{"at": CANDLE + Vector2(0, -80), "radius": 540.0, "strength": 0.85 + flicker},
		{"at": Vector2(LEFT, 140), "radius": 380.0, "strength": 0.6},
		{"at": Vector2(CARD_X + 180, 360), "radius": 480.0, "strength": 0.5 + flicker * 0.5},
	])
	_art.queue_redraw()


func _input(event: InputEvent) -> void:
	if _credits != null and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_credits()


# ---- fichas ----


func _build_cards() -> void:
	var entries: Array = [] # [título, nota, ação, lacre]
	if RunState.has_run():
		entries.append(["Continuar", _run_note(), _continue, true])
		entries.append(["Nova run", "", func() -> void:
			_confirm_loss("Começar outra run apaga o caminho que está salvo.", _new_run), false])
		entries.append(["Tutorial", "", func() -> void:
			_confirm_loss("Terminar o tutorial começa outra run e apaga a atual.", _tutorial), false])
	elif RunState.has_save():
		entries.append(["Nova run", "Um mapa novo, do começo.", _new_run, true])
		entries.append(["Tutorial", "", _tutorial, false])
	else:
		entries.append(["Começar", "O jogo começa pelo tutorial.", _tutorial, true])
	entries.append(["Ajustes", "", func() -> void: Settings.open(), false])
	entries.append(["Créditos", "", _open_credits, false])
	entries.append(["Sair", "", func() -> void: get_tree().quit(), false])

	var total := CARD_GAP * (entries.size() - 1)
	var cards: Array = []
	for i in entries.size():
		var entry: Array = entries[i]
		var card := MenuCard.new(entry[0], entry[1], i + 1)
		card.sealed = entry[3]
		card.danger = entry[0] == "Sair"
		var action: Callable = entry[2]
		card.pressed.connect(func() -> void:
			_sfx.play(&"carimbo")
			action.call())
		card.focus_entered.connect(func() -> void:
			if _dealt:
				_sfx.play(&"passar", 0.15))
		total += card.size.y
		cards.append(card)
		if entry[0] == "Créditos":
			_credits_card = card
	var y := 360.0 - total / 2.0
	for i in cards.size():
		var card: MenuCard = cards[i]
		card.position = Vector2(CARD_X, y)
		card.rotation = TILTS[i % TILTS.size()]
		y += card.size.y + CARD_GAP
		add_child(card)
		_cards.append(card)
	# Setas para cima e para baixo dão a volta na pilha.
	for i in _cards.size():
		var card: MenuCard = _cards[i]
		card.focus_neighbor_top = card.get_path_to(_cards[(i - 1 + _cards.size()) % _cards.size()])
		card.focus_neighbor_bottom = card.get_path_to(_cards[(i + 1) % _cards.size()])
		card.focus_previous = card.focus_neighbor_top
		card.focus_next = card.focus_neighbor_bottom


func _run_note() -> String:
	var run := RunState.summary()
	return "Sala %d/%d · %d fragm. · %d lembr." % [run["rooms"], run["total"], run["fragments"], run["memories"]]


# As fichas caem uma a uma sobre a mesa.
func _deal() -> void:
	var deal := create_tween().set_parallel()
	for i in _cards.size():
		var card: MenuCard = _cards[i]
		var home := card.position
		var turn := card.rotation
		card.position.y -= 480.0 + i * 30.0
		card.rotation += 0.25 * (1 if i % 2 == 0 else -1)
		card.modulate.a = 0.0
		var delay := 0.25 + i * 0.08
		deal.tween_property(card, "position", home, 0.5).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		deal.tween_property(card, "rotation", turn, 0.5).set_delay(delay)
		deal.tween_property(card, "modulate:a", 1.0, 0.2).set_delay(delay)
		deal.tween_callback(_sfx.play.bind(&"baixar", 0.12)).set_delay(delay + 0.3)
	await deal.finished
	_dealt = true
	if get_viewport().gui_get_focus_owner() == null:
		_cards[0].grab_focus()


func _continue() -> void:
	RunState.load_run()
	Transition.to(MAP_SCENE)


func _new_run() -> void:
	RunState.start_run()
	Transition.to(MAP_SCENE)


func _tutorial() -> void:
	Transition.to(TUTORIAL_SCENE)


func _confirm_loss(text: String, action: Callable) -> void:
	var back := get_viewport().gui_get_focus_owner()
	var ask := ConfirmNote.new("Há uma run salva", text, "Continuar assim")
	add_child(ask)
	var yes: bool = await ask.answered
	ask.queue_free()
	if yes:
		action.call()
	elif back != null:
		back.grab_focus()


# ---- desenho ----


func _draw_art() -> void:
	_art.draw_texture_rect(LOGO, Rect2(LEFT - 75, 24, 150, 204), false)
	var font := UiStyle.title_font(0.7)
	for line in [["Archive", 318.0, 92], ["of the Damned", 372.0, 44]]:
		_art.draw_string_outline(font, Vector2(0, line[1]), line[0], HORIZONTAL_ALIGNMENT_CENTER, LEFT * 2, line[2], 12, Color("140c07"))
		_art.draw_string(font, Vector2(0, line[1]), line[0], HORIZONTAL_ALIGNMENT_CENTER, LEFT * 2, line[2], UiStyle.CHALK)
	# Filete com um losango de cera no meio.
	var rule_y := 400.0
	_art.draw_line(Vector2(LEFT - 150, rule_y), Vector2(LEFT - 14, rule_y), Color(UiStyle.CHALK, 0.55), 2.0)
	_art.draw_line(Vector2(LEFT + 14, rule_y), Vector2(LEFT + 150, rule_y), Color(UiStyle.CHALK, 0.55), 2.0)
	var mid := Vector2(LEFT, rule_y)
	_art.draw_colored_polygon(PackedVector2Array([mid + Vector2(0, -7), mid + Vector2(7, 0), mid + Vector2(0, 7), mid + Vector2(-7, 0)]), UiStyle.WAX)
	# A vela num pires de latão.
	_art.draw_set_transform(CANDLE + Vector2(0, 4), 0.0, Vector2(1.0, 0.32))
	_art.draw_circle(Vector2(6, 14), 40, Color(0, 0, 0, 0.45))
	_art.draw_circle(Vector2.ZERO, 38, Color("5a4630"))
	_art.draw_arc(Vector2.ZERO, 38, 0.0, TAU, 40, Color("a88a5c"), 4.0, true)
	_art.draw_circle(Vector2.ZERO, 26, Color("3e2f20"))
	_art.draw_set_transform(Vector2.ZERO)
	UiStyle.draw_candle(_art, CANDLE, 66.0, true, _time, 0)
	var version: String = ProjectSettings.get_setting("application/config/version", "")
	if not version.is_empty():
		_art.draw_string(UiStyle.text_font(), Vector2(24, 700), "v" + version, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(UiStyle.CHALK, 0.45))


# Poeira girando devagar na luz.
func _add_dust() -> void:
	var dust := CPUParticles2D.new()
	dust.position = Vector2(640, 380)
	dust.amount = 70
	dust.lifetime = 9.0
	dust.preprocess = 9.0
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(660, 380)
	dust.direction = Vector2(0.3, -1.0)
	dust.spread = 40.0
	dust.gravity = Vector2(0, -4)
	dust.initial_velocity_min = 3.0
	dust.initial_velocity_max = 10.0
	dust.scale_amount_min = 1.0
	dust.scale_amount_max = 2.6
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	fade.colors = PackedColorArray([Color(1, 0.86, 0.6, 0.0), Color(1, 0.86, 0.6, 0.35), Color(1, 0.86, 0.6, 0.35), Color(1, 0.86, 0.6, 0.0)])
	dust.color_ramp = fade
	add_child(dust)


# ---- créditos ----


func _open_credits() -> void:
	_credits = Control.new()
	_credits.size = Vector2(1280, 720)
	_credits.mouse_filter = Control.MOUSE_FILTER_STOP
	_credits.draw.connect(func() -> void: _credits.draw_rect(Rect2(Vector2.ZERO, _credits.size), Color(0.02, 0.01, 0.0, 0.72)))
	add_child(_credits)
	var sheet := Control.new()
	sheet.size = CREDITS_SHEET.size
	sheet.position = Vector2(CREDITS_SHEET.position.x, 720)
	sheet.draw.connect(_draw_credits.bind(sheet))
	_credits.add_child(sheet)
	var close := PaperButton.new("Voltar", Color("c08a3c"))
	close.focus_mode = Control.FOCUS_ALL
	close.position = Vector2(sheet.size.x / 2 - 100, sheet.size.y - 76)
	close.size = Vector2(200, 46)
	close.pressed.connect(_close_credits)
	sheet.add_child(close)
	close.grab_focus()
	_sfx.play(&"pegar")
	create_tween().tween_property(sheet, "position:y", CREDITS_SHEET.position.y, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _close_credits() -> void:
	_sfx.play(&"carimbo")
	_credits.queue_free()
	_credits = null
	_credits_card.grab_focus()


func _draw_credits(sheet: Control) -> void:
	var width := sheet.size.x
	UiStyle.draw_paper(sheet, Rect2(Vector2.ZERO, sheet.size), UiStyle.PAPER, 61, Vector2(10, 14))
	# Pauta de livro de registro.
	var y := 108.0
	while y < sheet.size.y - 90.0:
		sheet.draw_line(Vector2(40, y + 6), Vector2(width - 40, y + 6), Color(0.44, 0.53, 0.64, 0.22), 1.0)
		y += 23.0
	sheet.draw_string(UiStyle.title_font(0.7), Vector2(0, 62), "Créditos", HORIZONTAL_ALIGNMENT_CENTER, width, 40, UiStyle.INK)
	sheet.draw_line(Vector2(120, 80), Vector2(width - 120, 80), UiStyle.INK, 2.5)
	y = 122.0
	for block in CREDITS:
		sheet.draw_string(UiStyle.title_font(0.7), Vector2(0, y), block[0], HORIZONTAL_ALIGNMENT_CENTER, width, 23, UiStyle.WAX)
		y += 25.0
		for line: String in block[1]:
			sheet.draw_string(UiStyle.typed_font(), Vector2(0, y), line, HORIZONTAL_ALIGNMENT_CENTER, width, 16, UiStyle.INK)
			y += 23.0
		y += 14.0
