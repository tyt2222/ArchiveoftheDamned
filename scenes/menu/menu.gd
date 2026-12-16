extends Control

# Tela de título: o nome e as opções como fichas de arquivo sobre a mesa.
const TABLE := preload("res://art/fundo/mesa.png")
const MAP_SCENE := "res://scenes/map/map.tscn"
const TUTORIAL_SCENE := "res://scenes/tutorial/tutorial.tscn"
const LEFT := 350.0 # centro da coluna do nome
const COLUMN_X := 780.0 # esquerda da coluna das fichas
const SHEET_WIDTH := 420.0
const CARD_GAP := 14.0
const TILTS := [-0.018, 0.012, -0.008, 0.016, -0.012, 0.01]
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
		"CleytonKauffman: Ambient Horror Track 01",
		"TinyWorlds: Horror Loop",
		"Trilhas dos rivais: feitas para o jogo",
	]],
	["Fontes", [
		"IM Fell, de Igino Marini (SIL Open Font License 1.1)",
		"Fonte de máquina de escrever (Apache License 2.0)",
		"Old Standard TT, Noto Serif SC (SIL Open Font License 1.1)",
	]],
	["Motor", [
		"Godot Engine (licença MIT)",
	]],
]

var _sfx := Sfx.new()
var _light := TableLight.new(0.2)
var _art := Control.new()
var _cards: Array = []
var _grid: Array = [] # as fichas por linha
var _candles: FocusCandles
var _dealt := false
var _credits: Control
var _credits_card: Control
var _book: CardBook
var _time := 0.0
var _wait := 0.0


func _ready() -> void:
	theme = UiStyle.theme()
	add_child(_sfx)
	var table := TextureRect.new()
	table.texture = TABLE
	table.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	table.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	table.size = Vector2(1280, 720)
	table.material = Mood.grade(&"menu")
	add_child(table)
	add_child(_light)
	Mood.light(_light, &"menu")
	_add_dust()
	_art.size = Vector2(1280, 720)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.draw.connect(_draw_art)
	add_child(_art)
	_build_cards()
	_deal()


func _process(delta: float) -> void:
	_time += delta
	var flicker := sin(_time * 7.0) * 0.04 + sin(_time * 13.0) * 0.02
	_light.set_lights([
		{"at": Vector2(LEFT, 330), "radius": 520.0, "strength": 0.9 + flicker * 0.5},
		{"at": Vector2(110, 560), "radius": 340.0, "strength": 0.65 + flicker},
		{"at": Vector2(COLUMN_X + 190, 360), "radius": 480.0, "strength": 0.5 + flicker * 0.5},
	])
	_wait -= delta
	if _wait <= 0.0: # o título só respira: não precisa ser refeito a cada quadro
		_wait = 1.0 / 30.0
		_art.queue_redraw()


func _input(event: InputEvent) -> void:
	# Sem nada marcado (o mouse saiu), a primeira seta ou Enter marca a primeira opção.
	if _dealt and _credits == null and _book == null and get_viewport().gui_get_focus_owner() == null and not _cards.is_empty():
		for action in ["ui_up", "ui_down", "ui_left", "ui_right", "ui_accept"]:
			if event.is_action_pressed(action):
				_cards[0].grab_focus()
				get_viewport().set_input_as_handled()
				return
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
	entries.append(["Livro", Idioma.t("Suas cartas"), _open_book, false])
	entries.append(["Conquistas", Idioma.t("%d de %d abertas") % [Achievements.count(), Achievements.LIST.size()], func() -> void: Settings.open_page("conquistas"), false])
	entries.append(["Ajustes", "", func() -> void: Settings.open(), false])
	entries.append(["Sair", "", func() -> void: get_tree().quit(), false])

	# Uma folha só, rasgada em pedaços: o primeiro (a opção principal) é largo, os outros vêm de dois em dois.
	var counts: Array = [1]
	for i in range(1, entries.size(), 2):
		counts.append(mini(2, entries.size() - i))
	var heights: Array = []
	var at := 0
	for count: int in counts:
		var tall := false
		for k in count:
			tall = tall or not String(entries[at + k][1]).is_empty()
		heights.append(120.0 if at == 0 else (106.0 if tall else 82.0))
		at += count
	var needs: Array = [] # largura que o texto de cada pedaço pede, com as margens e o rasgo
	for entry: Array in entries:
		var wide := UiStyle.title_font(0.5).get_string_size(Idioma.t(entry[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x
		if not String(entry[1]).is_empty():
			wide = maxf(wide, UiStyle.typed_font().get_string_size(Idioma.t(entry[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x)
		needs.append(wide + 78.0)
	var shapes := TornPage.layout(counts, SHEET_WIDTH, heights, 11, needs)
	var sheet_height := 0.0
	for height: float in heights:
		sheet_height += height
	var origin := Vector2(COLUMN_X, 360.0 - sheet_height / 2.0)
	var grid: Array = [] # linhas de MenuCard, para a navegação
	at = 0
	for count: int in counts:
		var line: Array = []
		for k in count:
			var entry: Array = entries[at]
			var card := MenuCard.new(entry[0], entry[1], at + 1, shapes[at], origin)
			card.sealed = entry[3]
			card.danger = entry[0] == "Sair"
			var action: Callable = entry[2]
			card.pressed.connect(func() -> void:
				_sfx.play(&"carimbo")
				action.call())
			card.focus_entered.connect(func() -> void:
				if _dealt:
					_sfx.play(&"passar", 0.15))
			# Um pouco de bagunça: cada pedaço fica levemente torto e fora do lugar, sempre igual para o mesmo pedaço.
			var mess := RandomNumberGenerator.new()
			mess.seed = 4242 + at * 31
			card.rotation = mess.randf_range(-0.02, 0.02)
			card.position += Vector2(mess.randf_range(-3.5, 3.5), mess.randf_range(-2.5, 2.5))
			# Ao marcar, o pedaço sai para o lado livre: o de cima sobe, os da última linha descem, os outros vão para a borda.
			if at == 0:
				card.slide = Vector2(0, -14)
			else:
				var side := -1.0 if (count == 2 and k == 0) else 1.0
				card.slide = Vector2(side * 14.0, 8.0 if count == counts[counts.size() - 1] and at >= entries.size() - 2 else 0.0)
			add_child(card)
			_cards.append(card)
			line.append(card)
			at += 1
		grid.append(line)
	# Setas: esquerda e direita dentro da linha, cima e baixo pulam de linha na mesma coluna (e dão a volta).
	for r in grid.size():
		var line: Array = grid[r]
		for c in line.size():
			var card: MenuCard = line[c]
			var above: Array = grid[(r - 1 + grid.size()) % grid.size()]
			var below: Array = grid[(r + 1) % grid.size()]
			card.focus_neighbor_top = card.get_path_to(above[mini(c, above.size() - 1)])
			card.focus_neighbor_bottom = card.get_path_to(below[mini(c, below.size() - 1)])
			card.focus_neighbor_left = card.get_path_to(line[(c - 1 + line.size()) % line.size()])
			card.focus_neighbor_right = card.get_path_to(line[(c + 1) % line.size()])
			card.focus_previous = card.focus_neighbor_top
			card.focus_next = card.focus_neighbor_bottom
	_grid = grid
	_build_credits_link()
	_build_table_props()


# Objetos largados na mesa: duas velas acesas e algumas cartas viradas, para a mesa não ficar nua.
func _build_table_props() -> void:
	var back := Still.new(CardFace.new(), Rect2(Vector2.ZERO, CardFace.SIZE), 0.38) # um desenho só para as cinco
	back.visible = false
	add_child(back)
	for spec in [[Vector2(330, 622), -0.22, 0.38], [Vector2(412, 640), 0.14, 0.38], [Vector2(372, 616), 0.5, 0.38], [Vector2(560, 90), 0.3, 0.34], [Vector2(590, 112), -0.12, 0.34]]:
		var face := TextureRect.new()
		face.texture = back.texture
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.size = CardFace.SIZE
		face.scale = Vector2.ONE * spec[2]
		face.pivot_offset = CardFace.SIZE / 2
		face.position = spec[0] - CardFace.SIZE / 2
		face.rotation = spec[1]
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.modulate = Color(0.82, 0.78, 0.72)
		add_child(face)
		move_child(face, _art.get_index())
	_candles = FocusCandles.new()
	_candles.position = Vector2(34, 438)
	_candles.set_focus(2)
	_candles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_candles)
	move_child(_candles, _art.get_index())


# Créditos saem da pilha e viram um link discreto no canto, ao lado da versão.
func _build_credits_link() -> void:
	var link := PaperButton.new("Créditos", UiStyle.PAPER, UiStyle.INK, 16)
	link.focus_mode = Control.FOCUS_ALL
	link.position = Vector2(1280 - 164, 720 - 52)
	link.size = Vector2(140, 36)
	link.modulate.a = 0.85
	link.pressed.connect(func() -> void:
		_sfx.play(&"carimbo")
		_open_credits())
	add_child(link)
	_credits_card = link
	# A última linha desce para os créditos, e do alto da pilha a seta para cima chega neles.
	var last: Array = _grid[_grid.size() - 1]
	for card: MenuCard in last:
		card.focus_neighbor_bottom = card.get_path_to(link)
		card.focus_next = card.focus_neighbor_bottom
	link.focus_neighbor_top = link.get_path_to(last[0])
	link.focus_neighbor_bottom = link.get_path_to(_grid[0][0])
	link.focus_neighbor_left = link.get_path_to(last[0])
	link.focus_neighbor_right = link.get_path_to(_grid[0][0])
	var first: MenuCard = _grid[0][0]
	first.focus_neighbor_top = first.get_path_to(link)
	first.focus_previous = first.focus_neighbor_top


func _open_book() -> void:
	if _book != null:
		return
	_book = CardBook.new(_sfx)
	add_child(_book)
	var opener := get_viewport().gui_get_focus_owner()
	if opener != null:
		opener.release_focus()
	_book.closed.connect(func() -> void:
		_book.queue_free()
		_book = null
		if opener != null:
			opener.grab_focus())


func _run_note() -> String:
	var run := RunState.summary()
	return Idioma.t("Sala %d/%d · %d fragm. · %d lembr.") % [run["rooms"], run["total"], run["fragments"], run["memories"]]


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
	var font := UiStyle.title_font(0.7)
	# O título respira com a luz da vela: o brilho quente atrás das letras sobe e desce.
	var glow := 0.5 + sin(_time * 1.7) * 0.12 + sin(_time * 5.3) * 0.04
	for ring in 6:
		_art.draw_circle(Vector2(LEFT, 330), 250.0 - ring * 32.0, Color(1.0, 0.7, 0.3, 0.012 * glow))
	for line in [["Archive", 348.0, 92], ["of the Damned", 402.0, 44]]:
		_art.draw_string_outline(font, Vector2(0, line[1]), line[0], HORIZONTAL_ALIGNMENT_CENTER, LEFT * 2, line[2], 12, Color("140c07"))
		_art.draw_string(font, Vector2(0, line[1]), line[0], HORIZONTAL_ALIGNMENT_CENTER, LEFT * 2, line[2], UiStyle.CHALK.lerp(Color("ffe3a8"), glow * 0.35))
	# Filete de tinta com um losango no meio e o subtítulo do jogo.
	_art.draw_line(Vector2(LEFT - 190, 438), Vector2(LEFT - 14, 438), Color(UiStyle.CHALK, 0.5), 2.0, true)
	_art.draw_line(Vector2(LEFT + 14, 438), Vector2(LEFT + 190, 438), Color(UiStyle.CHALK, 0.5), 2.0, true)
	_art.draw_colored_polygon(PackedVector2Array([Vector2(LEFT, 430), Vector2(LEFT + 8, 438), Vector2(LEFT, 446), Vector2(LEFT - 8, 438)]), UiStyle.WAX.lightened(0.15))
	var tagline := Idioma.t("O Arquivo dos Esquecidos")
	_art.draw_string(UiStyle.text_font(), Vector2(0, 476), tagline, HORIZONTAL_ALIGNMENT_CENTER, LEFT * 2, 24, Color(UiStyle.CHALK, 0.8))
	_art.draw_string(UiStyle.text_font(), Vector2(0, 700), _hint(), HORIZONTAL_ALIGNMENT_CENTER, 1280, 16, Color(UiStyle.CHALK, 0.4))
	var version: String = ProjectSettings.get_setting("application/config/version", "")
	if not version.is_empty():
		_art.draw_string(UiStyle.text_font(), Vector2(24, 700), "v" + version, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(UiStyle.CHALK, 0.45))


# Dica de teclas no rodapé; com controle ligado, mostra os botões dele.
func _hint() -> String:
	if Input.get_connected_joypads().is_empty():
		return Idioma.t("↑ ↓ escolher · Enter confirmar · Esc ajustes")
	return Idioma.t("Direcional escolher · A confirmar · Start ajustes")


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
	sheet.draw_string(UiStyle.title_font(0.7), Vector2(0, 62), Idioma.t("Créditos"), HORIZONTAL_ALIGNMENT_CENTER, width, 40, UiStyle.INK)
	sheet.draw_line(Vector2(120, 80), Vector2(width - 120, 80), UiStyle.INK, 2.5)
	y = 122.0
	for block in CREDITS:
		sheet.draw_string(UiStyle.title_font(0.7), Vector2(0, y), Idioma.t(block[0]), HORIZONTAL_ALIGNMENT_CENTER, width, 23, UiStyle.WAX)
		y += 25.0
		for entry: String in block[1]:
			var line := Idioma.t(entry)
			sheet.draw_string(UiStyle.typed_font(), Vector2(0, y), line, HORIZONTAL_ALIGNMENT_CENTER, width, Idioma.fit(UiStyle.typed_font(), line, width - 60, 16), UiStyle.INK)
			y += 23.0
		y += 14.0
