extends CanvasLayer

# Autoload "Settings": ficha de ajustes disponível em qualquer cena.
# Abre pelo lacre no canto ou com Esc. F11 alterna a tela cheia.
const FILE := "user://ajustes.cfg"
const SHEET := Vector2(640, 640)
const SEAL_AREA := Rect2(1201, 22, 62, 62)
const MENU_SCENE := "res://scenes/menu/menu.tscn"

var shake := true # tremor da mesa nos impactos
var text_scale := 1.0 # tamanho do texto; ver TEXT_SIZES e Idioma.fit
var high_contrast := false # acabamento com mais contraste e sombras mais claras (FinalLook)

const TEXT_SIZES := [["Normal", 1.0], ["Grande", 1.15], ["Maior", 1.3]]
# Teclas que o jogador pode trocar: [nome, ação]. Só o teclado muda; o controle tem os botões fixos (ver GamepadCursor).
const KEY_ACTIONS := [["Confirmar", "ui_accept"], ["Voltar", "ui_cancel"], ["Esquerda", "ui_left"], ["Direita", "ui_right"],
		["Cima", "ui_up"], ["Baixo", "ui_down"], ["Ajustes", "ajustes"], ["Tela cheia", "tela_cheia"]]
const EXTRA_KEYS := {"ajustes": KEY_ESCAPE, "tela_cheia": KEY_F11}

var _values := {"sons": 5, "voz": 5, "musica": 3, "cheia": false, "vsync": true, "tremor": true, "idioma": "", "texto": 0, "contraste": false, "qualidade": 0, "nivel": -1}
var _keys := {} # ação -> tecla escolhida pelo jogador (só as que diferem do padrão)
var _default_keys := {} # ação -> tecla de origem
var _key_buttons := {} # ação -> botão que mostra a tecla
var _listening := "" # ação que está esperando uma tecla nova
var _main_column: VBoxContainer
var _pages := {} # nome -> coluna da página
var _title := "Ficha de Ajustes"
var _direct_page := false
var _root := Control.new()
var _sheet := Control.new()
var _seal := Control.new()
var _full_toggle: SealToggle
var _resume: PaperButton
var _abandon: PaperButton
var _pair: HBoxContainer # "Menu principal", "Abandonar run" e "Sair do jogo"
var _to_menu: PaperButton
var _language_row: Control
var _language_changed := false
var _return_focus: Control # o que estava marcado antes de a ficha abrir
var _sfx: Sfx
var _quality := Quality.new()
var _tween: Tween


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["Efeitos", "Voz", "Musica"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	add_child(_quality)
	_load()
	_quality.lowered.connect(func(level: int) -> void: _set_value("nivel", level)) # na próxima vez já começa daí
	_sfx = Sfx.new()
	add_child(_sfx)
	add_child(Ambience.new())
	add_child(GamepadCursor.new())
	_register_keys()
	_build_seal()
	_build_menu()


func is_open() -> bool:
	return _root.visible


# Para quem intercepta cliques saber que este é do lacre.
func over_seal(at: Vector2) -> bool:
	return SEAL_AREA.has_point(at)


func open() -> void:
	if is_open():
		return
	get_tree().paused = true
	_root.visible = true
	_seal.visible = false
	_listening = ""
	_direct_page = false
	_main_column.visible = true
	for page in _pages.values():
		page.visible = false
	_title = "Ficha de Ajustes"
	_sheet.queue_redraw()
	_return_focus = get_viewport().gui_get_focus_owner()
	# O idioma se troca no menu: no meio de um duelo os textos já desenhados ficariam no antigo.
	var in_menu := _in_menu()
	_abandon.visible = _can_abandon()
	_to_menu.visible = not in_menu
	_language_row.visible = in_menu
	_resume.grab_focus()
	_sfx.play(&"pegar")
	# A ficha cai sobre a mesa.
	_sheet.position = Vector2((1280 - SHEET.x) / 2, -SHEET.y)
	_sheet.rotation = 0.14
	_tween = create_tween().set_parallel()
	_tween.tween_property(_sheet, "position:y", (720 - SHEET.y) / 2, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_sheet, "rotation", -0.012, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# Abre a ficha já numa página (ex.: "conquistas").
func open_page(page: String) -> void:
	open()
	_show_page(page)
	_direct_page = true # aberta de fora: Voltar fecha a ficha em vez de ir para a principal


func close() -> void:
	if not is_open():
		return
	if _tween:
		_tween.kill()
	_root.visible = false
	_seal.visible = true
	get_tree().paused = false
	if is_instance_valid(_return_focus) and _return_focus.is_visible_in_tree():
		_return_focus.grab_focus()
	_return_focus = null
	_sfx.play(&"recolher")
	if _language_changed:
		_language_changed = false
		if _in_menu():
			Transition.reload() # o menu se redesenha no idioma novo


func _input(event: InputEvent) -> void:
	if _listening.is_empty():
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	get_viewport().set_input_as_handled()
	if key.keycode != KEY_ESCAPE:
		_rebind(_listening, key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode)
	_listening = ""
	_refresh_key_buttons()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.is_action_pressed(&"ajustes"):
		if is_open():
			close()
		else:
			open()
	elif key.is_action_pressed(&"tela_cheia") or (key.alt_pressed and key.keycode == KEY_ENTER):
		_set_value("cheia", DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN)
		_full_toggle.on = _values["cheia"]
	else:
		return
	get_viewport().set_input_as_handled()


# ---- valores ----


func _load() -> void:
	var file := ConfigFile.new()
	if file.load(FILE) == OK:
		for key in _values:
			_values[key] = file.get_value("ajustes", key, _values[key])
		if file.has_section("teclas"):
			for action in file.get_section_keys("teclas"):
				_keys[action] = int(file.get_value("teclas", action))
	for key in _values:
		# Só mexe na janela se o jogador já tiver escolhido algo diferente do padrão.
		if key != "cheia" or _values[key]:
			_apply(key)


func _set_value(key: String, value: Variant) -> void:
	_values[key] = value
	_apply(key)
	_save()


func _save() -> void:
	var file := ConfigFile.new()
	for name in _values:
		file.set_value("ajustes", name, _values[name])
	for action in _keys:
		file.set_value("teclas", action, _keys[action])
	file.save(FILE)


func _apply(key: String) -> void:
	var value: Variant = _values[key]
	match key:
		"sons", "voz", "musica":
			var bus := AudioServer.get_bus_index({"sons": "Efeitos", "voz": "Voz", "musica": "Musica"}[key])
			AudioServer.set_bus_mute(bus, value == 0)
			AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(float(value) / CandleRow.COUNT, 0.001)))
		"cheia":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if value else DisplayServer.WINDOW_MODE_WINDOWED)
		"vsync":
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if value else DisplayServer.VSYNC_DISABLED)
		"tremor":
			shake = value
		"texto":
			text_scale = TEXT_SIZES[clampi(int(value), 0, TEXT_SIZES.size() - 1)][1]
		"contraste":
			high_contrast = value
		"qualidade":
			_quality.choose(clampi(int(value), 0, Quality.NAMES.size() - 1), int(_values["nivel"]))
		"idioma":
			Idioma.use(value if value != "" else Idioma.system())


# ---- desenho ----


# Lacre com fechadura no canto da tela.
func _build_seal() -> void:
	_seal.position = SEAL_AREA.position
	_seal.size = SEAL_AREA.size
	_seal.pivot_offset = SEAL_AREA.size / 2
	_seal.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_seal.tooltip_text = "Ajustes (Esc)"
	_seal.draw.connect(func() -> void:
		var center := _seal.size / 2
		var wax := PackedVector2Array()
		for i in 20:
			wax.append(center + Vector2.from_angle(i * TAU / 20) * (27 if i % 2 == 0 else 23))
		_seal.draw_set_transform(Vector2(3, 5))
		_seal.draw_colored_polygon(wax, Color(0, 0, 0, 0.45))
		_seal.draw_set_transform(Vector2.ZERO)
		_seal.draw_colored_polygon(wax, UiStyle.WAX)
		_seal.draw_arc(center, 18, 0.0, TAU, 28, Color("c0654c"), 2.0, true)
		_seal.draw_circle(center + Vector2(0, -5), 6.0, UiStyle.CHALK)
		_seal.draw_colored_polygon(PackedVector2Array([center + Vector2(-3, -3), center + Vector2(3, -3), center + Vector2(6, 11), center + Vector2(-6, 11)]), UiStyle.CHALK))
	_seal.mouse_entered.connect(func() -> void: create_tween().tween_property(_seal, "rotation", 0.5, 0.15))
	_seal.mouse_exited.connect(func() -> void: create_tween().tween_property(_seal, "rotation", 0.0, 0.15))
	_seal.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_seal.accept_event()
			open())
	add_child(_seal)


func _build_menu() -> void:
	_root.size = Vector2(1280, 720)
	_root.theme = UiStyle.theme()
	_root.visible = false
	add_child(_root)

	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.01, 0.0, 0.76)
	shade.size = _root.size
	_root.add_child(shade)

	_sheet.size = SHEET
	_sheet.pivot_offset = Vector2(SHEET.x / 2, 0)
	_sheet.draw.connect(_draw_sheet)
	_root.add_child(_sheet)

	var column := VBoxContainer.new()
	column.position = Vector2(64, 106)
	column.size.x = SHEET.x - 128
	column.add_theme_constant_override("separation", 8)
	_sheet.add_child(column)
	_main_column = column

	for row in [["sons", "Sons"], ["voz", "Voz"], ["musica", "Música"]]:
		var candles := CandleRow.new()
		candles.level = _values[row[0]]
		candles.changed.connect(func(level: int) -> void:
			_set_value(row[0], level)
			_sfx.play(&"baixar" if row[0] == "sons" else &"passar"))
		_add_row(column, row[1], candles)

	# Os ajustes de ligar e desligar e o idioma ficam em duas colunas, para a ficha respirar.
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 44)
	grid.add_theme_constant_override("v_separation", 8)
	column.add_child(grid)
	for row in [["cheia", "Tela cheia"], ["vsync", "V-Sync"], ["tremor", "Tremor da mesa"]]:
		var toggle := SealToggle.new()
		toggle.on = _values[row[0]]
		toggle.changed.connect(func(on: bool) -> void:
			_set_value(row[0], on)
			_sfx.play(&"carimbo"))
		_add_row(grid, row[1], toggle)
		if row[0] == "cheia":
			_full_toggle = toggle

	_add_quality_row(grid)
	_language_row = _add_language_row(grid)

	var more := HBoxContainer.new()
	more.add_theme_constant_override("separation", 10)
	column.add_child(more)
	for page in [["Acessibilidade", "acesso"], ["Controles", "controles"], ["Conquistas", "conquistas"]]:
		var open_page := _add_button(more, page[0], UiStyle.PAPER, _show_page.bind(page[1]))
		open_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		open_page.add_theme_font_size_override("font_size", 16)
	var gap := Control.new()
	gap.custom_minimum_size.y = 2
	column.add_child(gap)
	_resume = _add_button(column, "Voltar ao jogo", Color("c08a3c"), close)
	_pair = HBoxContainer.new()
	_pair.add_theme_constant_override("separation", 10)
	column.add_child(_pair)
	_to_menu = _add_button(_pair, "Menu principal", UiStyle.PAPER, func() -> void:
		close()
		Transition.to(MENU_SCENE))
	_abandon = _add_button(_pair, "Abandonar run", UiStyle.PAPER, _confirm_abandon, UiStyle.WAX)
	var quit_button := _add_button(_pair, "Sair do jogo", Color("b4705a"), func() -> void: get_tree().quit())
	for button in [_to_menu, _abandon, quit_button]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 17)
	_build_pages()


# Voltar ao automático mede de novo, a partir do tipo da placa.
func _add_quality_row(column: Container) -> void:
	var button := PaperButton.new("", UiStyle.PAPER, UiStyle.INK, 19)
	button.focus_mode = Control.FOCUS_ALL
	button.custom_minimum_size.x = 124
	button.text = Quality.NAMES[int(_values["qualidade"])]
	button.pressed.connect(func() -> void:
		_values["nivel"] = -1
		_set_value("qualidade", (int(_values["qualidade"]) + 1) % Quality.NAMES.size())
		button.text = Quality.NAMES[int(_values["qualidade"])]
		_sfx.play(&"carimbo"))
	_add_row(column, "Qualidade", button)


# Um botão que passa por todos os idiomas, cada um com o próprio nome.
func _add_language_row(column: Container) -> Control:
	var button := PaperButton.new("", UiStyle.PAPER, UiStyle.INK, 19)
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.focus_mode = Control.FOCUS_ALL
	button.custom_minimum_size.x = 140
	var current := func() -> String: return _values["idioma"] if _values["idioma"] != "" else Idioma.system()
	button.text = Idioma.title(current.call())
	button.pressed.connect(func() -> void:
		var codes: Array = Idioma.LIST.map(func(entry: Array) -> String: return entry[0])
		_set_value("idioma", codes[(codes.find(current.call()) + 1) % codes.size()])
		button.text = Idioma.title(current.call())
		_language_changed = true
		_sheet.queue_redraw()
		_sfx.play(&"carimbo"))
	_add_row(column, "Idioma", button)
	return button.get_parent()


# ---- páginas: acessibilidade e controles ----


func _build_pages() -> void:
	var access := _new_page("acesso", "Acessibilidade")
	var sizes := PaperButton.new("", UiStyle.PAPER, UiStyle.INK, 19)
	sizes.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	sizes.focus_mode = Control.FOCUS_ALL
	sizes.custom_minimum_size.x = 150
	var show_size := func() -> void: sizes.text = Idioma.t(TEXT_SIZES[int(_values["texto"])][0])
	show_size.call()
	sizes.pressed.connect(func() -> void:
		_set_value("texto", (int(_values["texto"]) + 1) % TEXT_SIZES.size())
		show_size.call()
		_sfx.play(&"carimbo"))
	_add_row(access, "Tamanho do texto", sizes)
	var contrast := SealToggle.new()
	contrast.on = _values["contraste"]
	contrast.changed.connect(func(on: bool) -> void:
		_set_value("contraste", on)
		_sfx.play(&"carimbo"))
	_add_row(access, "Alto contraste", contrast)
	_add_note(access, "O texto maior vale para as cartas e os avisos.")
	var hints := _add_button(access, "Rever dicas", UiStyle.PAPER, FirstTime.forget)
	hints.pressed.connect(func() -> void:
		hints.disabled = true # apaga um instante, para mostrar que valeu
		await get_tree().create_timer(1.5).timeout
		hints.disabled = false)
	_add_button(access, "Voltar", Color("c08a3c"), _back_from_page)

	var controls := _new_page("controles", "Controles")
	# As teclas em duas colunas, para a página caber na ficha.
	var keys := GridContainer.new()
	keys.columns = 2
	keys.add_theme_constant_override("h_separation", 36)
	keys.add_theme_constant_override("v_separation", 8)
	controls.add_child(keys)
	for entry in KEY_ACTIONS:
		var button := PaperButton.new("", UiStyle.PAPER, UiStyle.INK, 18)
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.focus_mode = Control.FOCUS_ALL
		button.custom_minimum_size = Vector2(104, 0)
		button.pressed.connect(_listen.bind(entry[1]))
		_key_buttons[entry[1]] = button
		_add_row(keys, entry[0], button)
	_add_note(controls, "Controle: analógico move o cursor, A clica, X clica com o direito, B volta, Start abre os ajustes e o direcional anda pelos menus.", 84)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 10)
	controls.add_child(bottom)
	var reset := _add_button(bottom, "Restaurar teclas", UiStyle.PAPER, _reset_keys)
	var back := _add_button(bottom, "Voltar", Color("c08a3c"), _back_from_page)
	reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_refresh_key_buttons()
	_build_achievements()


func _build_achievements() -> void:
	var page := _new_page("conquistas", "Conquistas")
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 4)
	page.add_child(grid)
	for item in Achievements.LIST:
		var stamp := AchievementStamp.new(item[0], Achievements.has(item[0]))
		stamp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(stamp)
	_add_button(page, "Voltar", Color("c08a3c"), _back_from_page)


# A lista se refaz ao abrir, para mostrar o que se abriu depois da última vez.
func _rebuild_achievements() -> void:
	_pages["conquistas"].queue_free()
	_pages.erase("conquistas")
	_build_achievements()


func _new_page(name: String, title: String) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.position = Vector2(64, 106)
	page.size.x = SHEET.x - 128
	page.add_theme_constant_override("separation", 7)
	page.visible = false
	page.set_meta("title", title)
	_sheet.add_child(page)
	_pages[name] = page
	return page


func _add_note(column: VBoxContainer, text: String, height := 74) -> void:
	var note := Label.new()
	note.text = text
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.y = height
	UiStyle.ink_label(note, UiStyle.text_font(), 17)
	column.add_child(note)


# O Voltar das páginas: se a página foi aberta direto (pelo menu principal), fecha a ficha; senão, volta à principal.
func _back_from_page() -> void:
	if _direct_page:
		close()
	else:
		_show_page("")


# "" volta à ficha principal.
func _show_page(name: String) -> void:
	if name == "conquistas":
		_rebuild_achievements()
	_listening = ""
	_main_column.visible = name.is_empty()
	for key in _pages:
		_pages[key].visible = key == name
	_title = "Ficha de Ajustes" if name.is_empty() else _pages[name].get_meta("title")
	_sheet.queue_redraw()
	_sfx.play(&"passar")
	var target: Control = _resume if name.is_empty() else _first_button(_pages[name])
	if target != null:
		target.grab_focus()


func _first_button(page: Control) -> Control:
	for child in page.find_children("*", "Control", true, false):
		if child.focus_mode == Control.FOCUS_ALL:
			return child
	return null


# ---- teclas ----


# As ações novas e as teclas de origem das que o jogador pode trocar; depois, as escolhas dele.
func _register_keys() -> void:
	for action in EXTRA_KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var event := InputEventKey.new()
			event.physical_keycode = EXTRA_KEYS[action]
			InputMap.action_add_event(action, event)
	for entry in KEY_ACTIONS:
		_default_keys[entry[1]] = _key_of(entry[1])
	for action in _keys:
		if InputMap.has_action(action):
			_apply_key(action, _keys[action])


func _key_of(action: String) -> int:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			return event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	return KEY_NONE


func _apply_key(action: String, code: int) -> void:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			InputMap.action_erase_event(action, event)
	var event := InputEventKey.new()
	event.physical_keycode = code as Key
	InputMap.action_add_event(action, event)


func _listen(action: String) -> void:
	_listening = action
	_key_buttons[action].text = "..."
	_sfx.play(&"pegar")


# Uma tecla só serve a uma ação: se já é de outra, a troca é recusada.
func _rebind(action: String, code: int) -> void:
	for entry in KEY_ACTIONS:
		if entry[1] != action and _key_of(entry[1]) == code:
			_sfx.play(&"negado")
			return
	_apply_key(action, code)
	if code == _default_keys.get(action, KEY_NONE):
		_keys.erase(action)
	else:
		_keys[action] = code
	_save()
	_sfx.play(&"carimbo")


func _reset_keys() -> void:
	for action in _keys.keys():
		_apply_key(action, _default_keys[action])
	_keys.clear()
	_save()
	_refresh_key_buttons()
	_sfx.play(&"carimbo")


func _refresh_key_buttons() -> void:
	for action in _key_buttons:
		var code := _key_of(action) as Key
		if DisplayServer.get_name() != "headless":
			code = DisplayServer.keyboard_get_keycode_from_physical(code)
		_key_buttons[action].text = OS.get_keycode_string(code)


func _in_menu() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.scene_file_path == MENU_SCENE


# Só durante uma run: no menu e no tutorial não há o que abandonar.
func _can_abandon() -> bool:
	var scene := get_tree().current_scene
	if scene == null or not RunState.has_run():
		return false
	return not (scene.scene_file_path.contains("menu") or scene.scene_file_path.contains("tutorial"))


func _confirm_abandon() -> void:
	var ask := ConfirmNote.new("Abandonar a run?", "O caminho salvo se perde e você volta ao menu.", "Abandonar")
	_root.add_child(ask)
	var yes: bool = await ask.answered
	ask.queue_free()
	if not yes:
		_abandon.grab_focus()
		return
	RunState.finish_run()
	close()
	Transition.to(MENU_SCENE)


func _add_row(column: Container, text: String, control: Control) -> void:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiStyle.ink_label(label, UiStyle.title_font(), 25)
	row.add_child(label)
	row.add_child(control)
	column.add_child(row)


func _add_button(column: BoxContainer, text: String, tone: Color, action: Callable, ink := UiStyle.INK) -> PaperButton:
	var button := PaperButton.new(text, tone, ink, 19)
	button.focus_mode = Control.FOCUS_ALL
	button.pressed.connect(action)
	column.add_child(button)
	return button


# Pasta de arquivo com a ficha presa por um clipe.
func _draw_sheet() -> void:
	_sheet.draw_set_transform(Vector2(-4, 8), -0.035)
	UiStyle.draw_paper(_sheet, Rect2(Vector2.ZERO, SHEET), Color("9a7440"), 21, Vector2(10, 14))
	UiStyle.draw_paper(_sheet, Rect2(30, -26, 170, 40), Color("9a7440"), 22, Vector2.ZERO)
	_sheet.draw_set_transform(Vector2.ZERO)
	UiStyle.draw_paper(_sheet, Rect2(18, 18, SHEET.x - 36, SHEET.y - 36), UiStyle.PAPER, 23)
	_sheet.draw_string(UiStyle.title_font(0.7), Vector2(0, 76), Idioma.t(_title), HORIZONTAL_ALIGNMENT_CENTER, SHEET.x, 36, UiStyle.INK)
	_sheet.draw_line(Vector2(64, 94), Vector2(SHEET.x - 64, 94), UiStyle.INK, 2.5)
	# Clipe de metal no alto.
	var clip := PackedVector2Array([Vector2(490, 48), Vector2(490, 2), Vector2(518, 2), Vector2(518, 66), Vector2(498, 66), Vector2(498, 14), Vector2(510, 14), Vector2(510, 50)])
	_sheet.draw_polyline(clip, Color("4a4540"), 6.0, true)
	_sheet.draw_polyline(clip, Color("b8b2a6"), 2.5, true)
