extends Control

# Tela de título: o nome e as opções escritos numa folha sobre a mesa 3D. A tinta é do MenuSheet, a mesa é do MenuTable;
# aqui ficam as escolhas. Cada opção é um botão invisível por cima das palavras escritas na folha.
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
		"CleytonKauffman: Ambient Horror Track 01",
		"TinyWorlds: Horror Loop",
		"Trilhas dos rivais: feitas para o jogo",
	]],
	["Fontes", [
		"IM Fell, de Igino Marini (SIL Open Font License 1.1)",
		"Fonte de máquina de escrever (Apache License 2.0)",
		"Reenie Beanie, Bad Script, Old Standard TT, Noto Serif SC (SIL Open Font License 1.1)",
	]],
	["Motor", [
		"Godot Engine (licença MIT)",
	]],
]

var _sfx := Sfx.new()
var _art := Control.new()
var _sheet: MenuSheet
var _table: MenuTable
var _window: TableWindow
var _cards: Array = [] # um botão por opção
var _entries_shown: Array = []
var _dealt := false
var _credits: Control
var _credits_card: Control
var _book: CardBook
var _book_button: Button # o livro que está na mesa
var _panel: TableCorner # a loja ou a escolha de nível, quando aberta
var _shop: AshShop
var _levels: LevelCards


func _ready() -> void:
	theme = UiStyle.theme()
	if Achievements.has("nobre"): # quem já venceu uma run antes de haver níveis
		AshBank.open_level(2)
	add_child(_sfx)
	var entries := _entries()
	_entries_shown = entries
	_sheet = MenuSheet.new(entries)
	add_child(_sheet)
	_table = MenuTable.new(_sheet)
	_window = TableWindow.new(_table)
	add_child(_window)
	_add_dust()
	_art.size = Vector2(1280, 720)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.draw.connect(_draw_art)
	add_child(_art)
	_build_cards(entries)
	var owns_book := RunState.has_save() and not OS.has_feature("web") # o Quill o entrega no tutorial
	_table.show_book(owns_book and RivalLore.met_book())
	if owns_book:
		_build_book_button()
		_table.mark_book(RivalLore.anything_new())
		if not RivalLore.met_book():
			_book_arrives()
	if not OS.has_feature("web"): # lá não há livro, loja nem partida
		Collection.warm()
		_shop = AshShop.new(_sfx, _table)
		_levels = LevelCards.new(_sfx, _table, "Começar outra run apaga o caminho que está salvo." if RunState.has_run() else "")
		add_child(_shop)
		add_child(_levels)
	Settings.show_seal(false) # aqui os ajustes já estão na folha
	_sfx.play(&"pegar")
	await get_tree().create_timer(0.5).timeout
	_dealt = true
	if _credits == null and _book == null and _panel == null and not Settings.is_open() and get_viewport().gui_get_focus_owner() == null:
		_cards[0].grab_focus()


func _exit_tree() -> void:
	Settings.show_seal(true)


func _input(event: InputEvent) -> void:
	# Sem nada marcado (o mouse saiu), a primeira seta ou Enter marca a primeira opção.
	if _dealt and _credits == null and _book == null and _panel == null and get_viewport().gui_get_focus_owner() == null and not _cards.is_empty():
		for action in ["ui_up", "ui_down", "ui_left", "ui_right", "ui_accept"]:
			if event.is_action_pressed(action):
				_cards[0].grab_focus()
				get_viewport().set_input_as_handled()
				return
	if _credits != null and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_credits()


# ---- opções ----


# As opções, na ordem em que aparecem na folha. A principal é escrita maior, com a nota embaixo.
func _entries() -> Array:
	var entries: Array = [] # [título, nota, ação, principal]
	if RunState.has_run():
		entries.append(["Continuar", _run_note(), _continue, true])
		entries.append(["Nova run", "", _new_run, false])
		if OS.is_debug_build(): # no jogo final ele só vem no começo, sozinho
			entries.append(["Tutorial", "", _tutorial, false])
	elif RunState.has_save():
		entries.append(["Nova run", "Um mapa novo, do começo.", _new_run, true])
		if OS.is_debug_build():
			entries.append(["Tutorial", "", _tutorial, false])
	else:
		entries.append(["Começar", "O jogo começa pelo tutorial.", _tutorial, true])
	entries.append(["Loja", Idioma.t("%d cinzas") % AshBank.held(), _open_shop, false])
	entries.append(["Conquistas", Idioma.t("%d de %d abertas") % [Achievements.count(), Achievements.LIST.size()], func() -> void: Settings.open_page("conquistas"), false])
	entries.append(["Ajustes", "", func() -> void: Settings.open(), false])
	entries.append(["Sair", "", func() -> void: get_tree().quit(), false])
	if OS.has_feature("web"): # na página do jogo, só o tutorial é jogável
		entries = [["Começar", "Uma amostra do jogo.", _tutorial, true], entries[-2]]

	entries.insert(entries.size() - (0 if OS.has_feature("web") else 1), ["Créditos", "", _open_credits, false])
	return entries.map(func(entry: Array) -> Dictionary:
		return {"title": entry[0], "note": entry[1], "action": entry[2], "main": entry[3], "small": entry[0] == "Créditos"})


func _invisible_button() -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.tooltip_text = ""
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.mouse_entered.connect(func() -> void:
		if not button.has_focus():
			button.grab_focus())
	return button


# O livro se abre clicando nele. Pelas setas, ele fica à direita das opções.
func _build_book_button() -> void:
	_book_button = _invisible_button()
	_book_button.pressed.connect(_open_book)
	_book_button.focus_entered.connect(func() -> void:
		_table.lift_book(true)
		_art.queue_redraw()
		if _dealt:
			_sfx.play(&"passar", 0.15))
	_book_button.focus_exited.connect(func() -> void:
		_table.lift_book(false)
		_art.queue_redraw())
	add_child(_book_button)
	for button: Button in _cards:
		button.focus_neighbor_right = button.get_path_to(_book_button)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		_book_button.set_focus_neighbor(side, _book_button.get_path_to(_cards[0]))


func _build_cards(entries: Array) -> void:
	for i in entries.size():
		var button := _invisible_button()
		var action: Callable = entries[i]["action"]
		button.pressed.connect(func() -> void:
			_sfx.play(&"carimbo")
			action.call())
		button.focus_entered.connect(func() -> void:
			_sheet.marked = i
			if _dealt:
				_sfx.play(&"passar", 0.15))
		button.focus_exited.connect(func() -> void:
			if _sheet.marked == i:
				_sheet.marked = -1)
		add_child(button)
		_cards.append(button)
		if entries[i]["title"] == "Créditos":
			_credits_card = button
	for i in _cards.size(): # as setas andam pela lista e dão a volta
		var button: Button = _cards[i]
		var above := button.get_path_to(_cards[i - 1])
		var below := button.get_path_to(_cards[(i + 1) % _cards.size()])
		button.focus_neighbor_top = above
		button.focus_neighbor_left = above
		button.focus_previous = above
		button.focus_neighbor_bottom = below
		button.focus_neighbor_right = below
		button.focus_next = below
	_place_cards.call_deferred()


# Cada botão cobre o lugar da tela onde a câmera mostra as palavras dele.
func _place_cards() -> void:
	for i in _cards.size():
		var area := _sheet.area(i)
		var box := Rect2(_table.to_screen(area.position), Vector2.ZERO)
		for corner in [Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)]:
			box = box.expand(_table.to_screen(corner))
		_cards[i].position = box.position
		_cards[i].size = box.size
	if _book_button != null:
		var box := _table.book_box()
		_book_button.position = box.position
		_book_button.size = box.size
		_art.queue_redraw()


func _open_book() -> void:
	if _book != null:
		return
	_book = CardBook.new(_sfx, _table, _window)
	add_child(_book)
	var opener := get_viewport().gui_get_focus_owner()
	if opener != null:
		opener.release_focus()
	_book.closed.connect(func() -> void:
		_book.queue_free()
		_book = null
		_art.queue_redraw()
		if opener != null and opener != _book_button: # marcado de novo, o livro se levantaria assim que pousasse
			opener.grab_focus())


func _run_note() -> String:
	var run := RunState.summary()
	return Idioma.t("Sala %d/%d · %d fragm. · %d lembr.") % [run["rooms"], run["total"], run["fragments"], run["memories"]]


func _continue() -> void:
	RunState.load_run()
	Transition.to(MAP_SCENE)


# Primeiro o nível; a mesa também avisa se há uma run salva que vai se perder.
func _new_run() -> void:
	_show_panel(_levels)
	var level: int = await _levels.answered
	if level > 0:
		RunState.start_run(level)
		Transition.to(MAP_SCENE)
	else:
		_close_panel()


func _open_shop() -> void:
	_show_panel(_shop)
	await _shop.closed
	_close_panel()


# Com a loja ou os níveis abertos, as opções da folha não respondem às setas.
func _show_panel(panel: TableCorner) -> void:
	_panel = panel
	_art.visible = false
	panel.set_meta("opener", get_viewport().gui_get_focus_owner())
	for button: Button in _buttons():
		button.focus_mode = Control.FOCUS_NONE
	panel.open()


func _close_panel() -> void:
	var opener: Control = _panel.get_meta("opener")
	_panel = null
	_art.visible = true
	for button: Button in _buttons():
		button.focus_mode = Control.FOCUS_ALL
	for i in _cards.size():
		if _entries_shown[i]["title"] == "Loja":
			_entries_shown[i]["note"] = Idioma.t("%d cinzas") % AshBank.held()
	_sheet.rewrite()
	if opener != null:
		opener.grab_focus()


func _tutorial() -> void:
	Transition.to(TUTORIAL_SCENE)


# ---- desenho ----


func _draw_art() -> void:
	if _book_button != null and _book_button.visible:
		_draw_book_name()
	_art.draw_string(UiStyle.text_font(), Vector2(956, 700), _hint(), HORIZONTAL_ALIGNMENT_RIGHT, 300, 16, Color(UiStyle.CHALK, 0.4))
	var version: String = ProjectSettings.get_setting("application/config/version", "")
	if not version.is_empty():
		_art.draw_string(UiStyle.text_font(), Vector2(24, 700), "v" + version, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(UiStyle.CHALK, 0.45))


# Na primeira vez que se volta do tutorial, o livro é posto na mesa.
func _book_arrives() -> void:
	_book_button.visible = false
	await get_tree().create_timer(1.1).timeout
	await _table.drop_book()
	_sfx.play(&"livro_pousa", 0.0)
	_book_button.visible = true
	_art.queue_redraw()


# As opções da folha e o livro, se ele já estiver na mesa.
func _buttons() -> Array:
	return _cards if _book_button == null else _cards + [_book_button]


# O nome do livro, a giz na madeira, logo abaixo dele.
func _draw_book_name() -> void:
	var box := _book_button.get_rect()
	var tone := Color(UiStyle.CHALK, 0.95 if _book_button.has_focus() else 0.5)
	_art.draw_string(UiStyle.title_font(0.7), Vector2(box.position.x, box.end.y + 22), Idioma.t("Livro"), HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 24, tone)
	if not RivalLore.anything_new():
		return
	# Há página nova: uma etiqueta amarela sobre a capa.
	var font := UiStyle.title_font(0.6)
	var text := Idioma.t("Página nova" if RivalLore.met_book() else "Para você")
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 30.0
	var tag := Rect2(box.get_center().x - wide / 2, box.position.y - 34, wide, 32)
	UiStyle.draw_paper(_art, tag, UiStyle.NEWS, 9, Vector2(3, 4))
	_art.draw_string(font, tag.position + Vector2(0, 23), text, HORIZONTAL_ALIGNMENT_CENTER, wide, 20, UiStyle.INK)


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
