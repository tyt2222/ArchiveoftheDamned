extends CanvasLayer

# Autoload "Settings": a pausa e os ajustes, disponíveis em qualquer cena. Abre pelo lacre no canto ou com Esc. F11 alterna a tela cheia.
# Durante o jogo abre na Pausa; no menu principal, direto nos ajustes, que são divididos em abas.
const SHEET := Vector2(640, 640)
const MARGIN := 58.0 # do papel ao conteúdo
const SEAL_AREA := Rect2(1201, 22, 62, 62)
const MENU_SCENE := "res://scenes/menu/menu.tscn"

var shake := true # tremor da mesa nos impactos
var text_scale := 1.0 # tamanho do texto; ver TEXT_SIZES e Idioma.fit
var game_speed := 1.0 # o ritmo do duelo; ver SPEEDS
var brightness := 1.0 # claridade da tela (FinalLook)
var color_vision := 0 # daltonismo: posição em VISIONS (FinalLook corrige as cores)
var color_fix := 1.0 # quanto da correção se aplica
var color_signs := false # o que só a cor dizia ganha também uma marca
var high_contrast := false # acabamento com mais contraste e sombras mais claras (FinalLook)

const TEXT_SIZES := [["Normal", 1.0], ["Grande", 1.15], ["Maior", 1.3]]
# Teclas que o jogador pode trocar: [nome, ação]. Só o teclado muda; o controle tem os botões fixos (ver GamepadCursor).
const KEY_ACTIONS := [["Confirmar", "ui_accept"], ["Voltar", "ui_cancel"], ["Esquerda", "ui_left"], ["Direita", "ui_right"],
		["Cima", "ui_up"], ["Baixo", "ui_down"], ["Pausa", "ajustes"], ["Tela cheia", "tela_cheia"]]
const EXTRA_KEYS := {"ajustes": KEY_ESCAPE, "tela_cheia": KEY_F11}

const TABS := [["Som", "som"], ["Vídeo", "video"], ["Jogo", "jogo"], ["Acessibilidade", "acesso"], ["Teclas", "teclas"]]
const WINDOW_MODES := ["Janela", "Tela cheia", "Tela cheia exclusiva"]
const WINDOW_SIZES := ["1280x720", "1366x768", "1600x900", "1920x1080", "2560x1440", "3840x2160"]
const FRAME_LIMITS := [0, 30, 60, 75, 120, 144, 240]
const BRIGHTNESS := [0.8, 0.9, 1.0, 1.1, 1.2, 1.3]
const SPEEDS := [["Normal", 1.0], ["Rápida", 1.5], ["Muito rápida", 2.0]]
const VISIONS := ["Desligado", "Protanopia (vermelho)", "Deuteranopia (verde)", "Tritanopia (azul)"]
const FIXES := [["Suave", 0.5], ["Média", 0.75], ["Forte", 1.0]]
# O que cada ajuste vale de fábrica. A ordem é a de aplicar: primeiro o monitor, depois a janela.
const DEFAULTS := {"geral": 5, "sons": 5, "voz": 5, "musica": 3, "mudo": false, "monitor": -1, "modo": 0, "tamanho": "", "vsync": true, "limite": 0, "brilho": 2, "fps": false,
		"tremor": true, "idioma": "", "velocidade": 0, "pausar": false, "texto": 0, "contraste": false, "daltonismo": 0, "correcao": 2, "sinais": false, "qualidade": 0, "nivel": -1}
const WINDOW_KEYS := ["monitor", "modo", "tamanho"] # só mexem na janela se o jogador já tiver escolhido algo diferente
const TAB_KEYS := {"som": ["geral", "musica", "sons", "voz", "mudo"], "video": ["monitor", "modo", "tamanho", "vsync", "limite", "qualidade", "nivel", "brilho", "fps"],
		"jogo": ["velocidade", "pausar"], "acesso": ["texto", "contraste", "daltonismo", "correcao", "sinais", "tremor"]}

var save_file := "user://ajustes.cfg"
var _values := DEFAULTS.duplicate()
var _keys := {} # ação -> tecla escolhida pelo jogador (só as que diferem do padrão)
var _default_keys := {} # ação -> tecla de origem
var _key_buttons := {} # ação -> botão que mostra a tecla
var _listening := "" # ação que está esperando uma tecla nova
var _pages := {} # nome -> coluna da página
var _page := "" # a página à mostra
var _tab := "som" # a última aba usada
var _tabs := {} # aba -> botão
var _tab_row := HBoxContainer.new()
var _footer := HBoxContainer.new() # embaixo das abas: restaurar e voltar
var _fields := {} # ajuste -> [controle, função que mostra nele o valor guardado]
var _title := ""
var _direct_page := false # aberta já nesta página: voltar fecha a ficha
var _root := Control.new()
var _sheet := Control.new()
var _seal := Control.new()
var _seal_shown := true # o menu principal não mostra o lacre
var _resume: PaperButton
var _abandon: PaperButton
var _to_menu: PaperButton
var _language: PaperChoice
var _language_note: Label
var _fps := Label.new()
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
	_build_fps()
	_build_menu()


func is_open() -> bool:
	return _root.visible


func show_seal(on: bool) -> void:
	_seal_shown = on
	_seal.visible = on and not is_open()


# Para quem intercepta cliques saber que este é do lacre.
func over_seal(at: Vector2) -> bool:
	return _seal_shown and SEAL_AREA.has_point(at)


# Sem página: a Pausa durante o jogo, ou os ajustes no menu principal.
func open(page := "") -> void:
	if is_open():
		return
	get_tree().paused = true
	_root.visible = true
	_seal.visible = false
	_return_focus = get_viewport().gui_get_focus_owner()
	var in_menu := _in_menu()
	_abandon.visible = _can_abandon()
	_to_menu.visible = not in_menu and not OS.has_feature("web") # no navegador só há o tutorial
	_center_pause()
	# O idioma se troca no menu: no meio de um duelo os textos já desenhados ficariam no antigo.
	_language.enabled = in_menu
	_language_note.visible = not in_menu
	_direct_page = in_menu or page != ""
	_show_page(page if page != "" else (_tab if in_menu else "pausa"))
	_sfx.play(&"pegar")
	# A ficha cai sobre a mesa.
	_sheet.position = Vector2((1280 - SHEET.x) / 2, -SHEET.y)
	_sheet.rotation = 0.14
	_tween = create_tween().set_parallel().set_speed_scale(1.0 / Engine.time_scale)
	_tween.tween_property(_sheet, "position:y", (720 - SHEET.y) / 2, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_sheet, "rotation", -0.012, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# Abre a ficha já numa página (ex.: "conquistas").
func open_page(page: String) -> void:
	open(page)


func close() -> void:
	if not is_open():
		return
	if _tween:
		_tween.kill()
	_root.visible = false
	_seal.visible = _seal_shown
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
			_back_from_page()
		else:
			open()
	elif key.is_action_pressed(&"tela_cheia") or (key.alt_pressed and key.keycode == KEY_ENTER):
		_set_value("modo", 0 if int(_values["modo"]) > 0 else 1)
		_show_values()
	else:
		return
	get_viewport().set_input_as_handled()


# Trocar de janela: silencia e pausa, se o jogador quiser.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_apply("geral")
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if _values["mudo"]:
			AudioServer.set_bus_mute(0, true)
		if _values["pausar"] and is_node_ready() and not is_open() and not _in_menu():
			open()


func _process(_delta: float) -> void:
	if _fps.visible:
		_fps.text = "%d FPS" % Engine.get_frames_per_second()


# ---- valores ----


func _load() -> void:
	var file := ConfigFile.new()
	if file.load(save_file) == OK:
		if file.get_value("ajustes", "cheia", false): # como a tela cheia era guardada antes de ter modos
			_values["modo"] = 1
		for key in _values:
			_values[key] = file.get_value("ajustes", key, _values[key])
		if file.has_section("teclas"):
			for action in file.get_section_keys("teclas"):
				_keys[action] = int(file.get_value("teclas", action))
	for key in _values:
		if not WINDOW_KEYS.has(key) or _values[key] != DEFAULTS[key]:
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
	file.save(save_file)


func _apply(key: String) -> void:
	var value: Variant = _values[key]
	match key:
		"geral", "sons", "voz", "musica":
			var bus := AudioServer.get_bus_index({"geral": "Master", "sons": "Efeitos", "voz": "Voz", "musica": "Musica"}[key])
			AudioServer.set_bus_mute(bus, value == 0)
			AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(float(value) / CandleRow.COUNT, 0.001)))
		"monitor":
			if int(value) >= 0 and int(value) < DisplayServer.get_screen_count() and DisplayServer.window_get_current_screen() != int(value):
				DisplayServer.window_set_current_screen(int(value))
		"modo":
			DisplayServer.window_set_mode([DisplayServer.WINDOW_MODE_WINDOWED, DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN][clampi(int(value), 0, 2)])
			if int(value) == 0:
				_apply("tamanho")
		"tamanho":
			if int(_values["modo"]) == 0 and String(value).contains("x"):
				var parts := String(value).split("x")
				var area := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
				var wanted := Vector2i(int(parts[0]), int(parts[1])).min(area.size)
				DisplayServer.window_set_size(wanted)
				DisplayServer.window_set_position(area.position + (area.size - wanted) / 2)
		"limite":
			_quality.limit(int(value))
		"brilho":
			brightness = BRIGHTNESS[clampi(int(value), 0, BRIGHTNESS.size() - 1)]
		"fps":
			_fps.visible = value
		"velocidade":
			game_speed = SPEEDS[clampi(int(value), 0, SPEEDS.size() - 1)][1]
			if _in_duel(): # no meio de um duelo vale na hora
				Engine.time_scale = game_speed
		"vsync":
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if value else DisplayServer.VSYNC_DISABLED)
		"tremor":
			shake = value
		"texto":
			text_scale = TEXT_SIZES[clampi(int(value), 0, TEXT_SIZES.size() - 1)][1]
		"contraste":
			high_contrast = value
		"daltonismo":
			color_vision = clampi(int(value), 0, VISIONS.size() - 1)
		"correcao":
			color_fix = FIXES[clampi(int(value), 0, FIXES.size() - 1)][1]
		"sinais":
			color_signs = value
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
	_seal.tooltip_text = "Pausa (Esc)"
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


func _build_fps() -> void:
	_fps.position = Vector2(12, 8)
	_fps.visible = _values["fps"]
	_fps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fps.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	UiStyle.ink_label(_fps, UiStyle.typed_font(), 15, UiStyle.CHALK)
	_fps.add_theme_color_override("font_outline_color", Color.BLACK)
	_fps.add_theme_constant_override("outline_size", 5)
	add_child(_fps)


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
	_build_pause()
	_build_frame()
	_build_sound()
	_build_video()
	_build_game()
	_build_access()
	_build_keys()
	_build_achievements()
	_show_values()


# ---- pausa ----


# Três grupos: voltar ao jogo, grande; ajustes e conquistas lado a lado; e, depois de um traço, as saídas.
const PAUSE_WIDTH := 430.0
const PAUSE_AREA := Vector2(150, 590) # faixa da ficha, abaixo do título, onde a Pausa se centraliza


func _build_pause() -> void:
	var page := _new_page("pausa", "Pausa")
	page.position = Vector2((SHEET.x - PAUSE_WIDTH) / 2, PAUSE_AREA.x)
	page.size.x = PAUSE_WIDTH
	page.add_theme_constant_override("separation", 14)
	_resume = _add_button(page, "Voltar ao jogo", Color("c08a3c"), close)
	_resume.custom_minimum_size.y = 64
	_resume.add_theme_font_size_override("font_size", 26)
	var options := _pause_row(page)
	var buttons := [_add_button(options, "Ajustes", UiStyle.PAPER, func() -> void: _show_page(_tab)),
			_add_button(options, "Conquistas", UiStyle.PAPER, _show_page.bind("conquistas"))]
	page.add_child(_pause_divider("Sair"))
	_abandon = _add_button(page, "Abandonar run", UiStyle.PAPER, _confirm_abandon, UiStyle.WAX)
	var exits := _pause_row(page)
	_to_menu = _add_button(exits, "Menu principal", UiStyle.PAPER, func() -> void:
		if await _accepts_leaving(_to_menu, "Ir para o menu?", "Ir para o menu"):
			close()
			Transition.to(MENU_SCENE))
	buttons.append_array([_abandon, _to_menu])
	if not OS.has_feature("web"):
		var leave: PaperButton = _add_button(exits, "Sair do jogo", Color("b4705a"), Callable())
		leave.pressed.connect(func() -> void:
			if await _accepts_leaving(leave, "Sair do jogo?", "Sair do jogo"):
				get_tree().quit())
		buttons.append(leave)
	for button: PaperButton in buttons:
		button.custom_minimum_size.y = 52
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 21)


func _pause_row(page: VBoxContainer) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	page.add_child(row)
	return row


# Um traço fino com a palavra no meio, separando as saídas do resto.
func _pause_divider(text: String) -> Control:
	var line := Control.new()
	line.custom_minimum_size.y = 34
	line.draw.connect(func() -> void:
		var font := UiStyle.title_font(0.5)
		var word := Idioma.t(text)
		var width := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 24
		var y := line.size.y / 2 + 2
		var ink := Color(UiStyle.INK, 0.35)
		line.draw_line(Vector2(0, y), Vector2((line.size.x - width) / 2, y), ink, 1.5)
		line.draw_line(Vector2((line.size.x + width) / 2, y), Vector2(line.size.x, y), ink, 1.5)
		line.draw_string(font, Vector2(0, y + 6), word, HORIZONTAL_ALIGNMENT_CENTER, line.size.x, 17, Color(UiStyle.INK, 0.6)))
	return line


# A Pausa muda de altura (sem run não há o que abandonar): fica sempre no meio da folha.
func _center_pause() -> void:
	var page: Control = _pages["pausa"]
	var height := page.get_combined_minimum_size().y
	page.size.y = height
	page.position.y = PAUSE_AREA.x + maxf((PAUSE_AREA.y - PAUSE_AREA.x - height) / 2, 0.0)


# No meio de um duelo, sair perde o que aconteceu nele: pergunta antes.
func _accepts_leaving(button: Control, title: String, yes: String) -> bool:
	if not _in_duel() or not RunState.has_run():
		return true
	var ask := ConfirmNote.new(title, "A run está salva, mas este duelo recomeça do mapa.", yes)
	_root.add_child(ask)
	var leaves: bool = await ask.answered
	ask.queue_free()
	if not leaves:
		button.grab_focus()
	return leaves


# ---- as abas dos ajustes ----


# As abas no alto e os botões de baixo são os mesmos em todas as páginas de ajustes.
func _build_frame() -> void:
	_tab_row.position = Vector2(MARGIN, 108)
	_tab_row.size = Vector2(SHEET.x - MARGIN * 2, 38)
	_tab_row.add_theme_constant_override("separation", 6)
	_sheet.add_child(_tab_row)
	for tab: Array in TABS:
		var button := _add_button(_tab_row, tab[0], UiStyle.PAPER, _show_page.bind(tab[1]))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 18)
		_tabs[tab[1]] = button
	_footer.position = Vector2(MARGIN, 552)
	_footer.size = Vector2(SHEET.x - MARGIN * 2, 46)
	_footer.add_theme_constant_override("separation", 12)
	_sheet.add_child(_footer)
	for entry: Array in [["Restaurar padrão", UiStyle.PAPER, _reset_tab], ["Voltar", Color("c08a3c"), _back_from_page]]:
		_add_button(_footer, entry[0], entry[1], entry[2]).size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _build_sound() -> void:
	var page := _new_page("som", "Ajustes")
	for row in [["geral", "Volume geral"], ["musica", "Música"], ["sons", "Sons"], ["voz", "Voz"]]:
		var candles := CandleRow.new()
		candles.changed.connect(func(level: int) -> void:
			_set_value(row[0], level)
			_sfx.play(&"baixar"))
		_fields[row[0]] = [candles, func() -> void: candles.level = int(_values[row[0]])]
		_add_row(page, row[1], candles, 62)
	_add_toggle(page, "Silenciar em segundo plano", "mudo")


func _build_video() -> void:
	var page := _new_page("video", "Ajustes")
	var web := OS.has_feature("web") # no navegador, a janela é da página
	_add_choice(page, "Modo de tela", "modo", WINDOW_MODES.slice(0, 2) if web else WINDOW_MODES, range(WINDOW_MODES.size()))
	if not web:
		var room := DisplayServer.screen_get_size()
		var sizes: Array = WINDOW_SIZES.filter(func(text: String) -> bool: return int(text.get_slice("x", 0)) <= room.x and int(text.get_slice("x", 1)) <= room.y)
		_add_choice(page, "Tamanho da janela", "tamanho", sizes.map(func(text: String) -> String: return text.replace("x", " × ")), sizes)
		if DisplayServer.get_screen_count() > 1:
			var screens := range(DisplayServer.get_screen_count())
			_add_choice(page, "Monitor", "monitor", screens.map(func(i: int) -> String: return str(i + 1)), screens)
	_add_choice(page, "Qualidade", "qualidade", Quality.NAMES, range(Quality.NAMES.size()))
	_add_choice(page, "Limite de quadros", "limite", FRAME_LIMITS.map(func(fps: int) -> String: return "Sem limite" if fps == 0 else "%d FPS" % fps), FRAME_LIMITS)
	_add_choice(page, "Brilho", "brilho", BRIGHTNESS.map(func(value: float) -> String: return "%d%%" % roundi(value * 100)), range(BRIGHTNESS.size()))
	_add_toggle(page, "V-Sync", "vsync")
	_add_toggle(page, "Mostrar FPS", "fps")


func _build_game() -> void:
	var page := _new_page("jogo", "Ajustes")
	var codes: Array = Idioma.LIST.map(func(entry: Array) -> String: return entry[0])
	_language = PaperChoice.new(Idioma.LIST.map(func(entry: Array) -> String: return entry[1]))
	_language.translated = false
	_language.changed.connect(func(index: int) -> void:
		_set_value("idioma", codes[index])
		_language_changed = true
		_redraw_texts()
		_sfx.play(&"carimbo"))
	_fields["idioma"] = [_language, func() -> void: _language.index = maxi(codes.find(_values["idioma"] if _values["idioma"] != "" else Idioma.system()), 0)]
	_add_row(page, "Idioma", _language)
	_add_choice(page, "Velocidade do duelo", "velocidade", SPEEDS.map(func(entry: Array) -> String: return entry[0]), range(SPEEDS.size()))
	_add_toggle(page, "Pausar ao trocar de janela", "pausar")
	var hints := PaperButton.new("Rever dicas", UiStyle.PAPER, UiStyle.INK, 19)
	hints.focus_mode = Control.FOCUS_ALL
	hints.custom_minimum_size = Vector2(216, 36)
	hints.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hints.pressed.connect(func() -> void:
		FirstTime.forget()
		_sfx.play(&"carimbo")
		hints.disabled = true # apaga um instante, para mostrar que valeu
		await get_tree().create_timer(1.5).timeout
		hints.disabled = false)
	_add_row(page, "Dicas da primeira vez", hints)
	_language_note = _add_note(page, "O idioma se troca pelo menu principal.", 30)


func _build_access() -> void:
	var page := _new_page("acesso", "Ajustes")
	_add_choice(page, "Tamanho do texto", "texto", TEXT_SIZES.map(func(entry: Array) -> String: return entry[0]), range(TEXT_SIZES.size()))
	_add_toggle(page, "Alto contraste", "contraste")
	_add_choice(page, "Daltonismo", "daltonismo", VISIONS, range(VISIONS.size()))
	_add_choice(page, "Força da correção", "correcao", FIXES.map(func(entry: Array) -> String: return entry[0]), range(FIXES.size()))
	_add_row(page, "Amostra das cores", _color_sample())
	_add_toggle(page, "Sinais além da cor", "sinais")
	_add_toggle(page, "Tremor da mesa", "tremor")
	_add_note(page, "O texto maior vale para as cartas e os avisos.", 30)


# As cores das pedras, para comparar enquanto se escolhe a correção.
func _color_sample() -> Control:
	var sample := Control.new()
	sample.custom_minimum_size = Vector2(216, 36)
	sample.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sample.draw.connect(func() -> void:
		var tones: Array = Gem.KINDS.values().map(func(kind: Array) -> Color: return kind[1])
		var step := sample.size.x / tones.size()
		for i in tones.size():
			var patch := Rect2(i * step + 3, 5, step - 6, 26)
			sample.draw_rect(patch, tones[i])
			sample.draw_rect(patch, UiStyle.INK, false, 2.0))
	return sample


func _build_keys() -> void:
	var page := _new_page("teclas", "Ajustes")
	# As teclas em duas colunas, para a página caber na ficha.
	var keys := GridContainer.new()
	keys.columns = 2
	keys.add_theme_constant_override("h_separation", 36)
	keys.add_theme_constant_override("v_separation", 6)
	page.add_child(keys)
	for entry in KEY_ACTIONS:
		var button := PaperButton.new("", UiStyle.PAPER, UiStyle.INK, 18)
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.focus_mode = Control.FOCUS_ALL
		button.custom_minimum_size = Vector2(104, 36)
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.pressed.connect(_listen.bind(entry[1]))
		_key_buttons[entry[1]] = button
		_add_row(keys, entry[0], button, 46)
	_add_note(page, "Controle: analógico move o cursor, A clica, X clica com o direito, B volta, Start abre os ajustes e o direcional anda pelos menus.", 84)
	_refresh_key_buttons()


func _build_achievements() -> void:
	var page := _new_page("conquistas", "Conquistas")
	page.position.y = 106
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


# ---- páginas ----


func _new_page(name: String, title: String) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.position = Vector2(MARGIN, 160)
	page.size.x = SHEET.x - MARGIN * 2
	page.add_theme_constant_override("separation", 2)
	page.visible = false
	page.set_meta("title", title)
	_sheet.add_child(page)
	_pages[name] = page
	return page


func _is_tab(page: String) -> bool:
	return _tabs.has(page)


# Um passo para trás: dos ajustes ou das conquistas para a Pausa; da Pausa, ou de uma página aberta de fora, para o jogo.
func _back_from_page() -> void:
	if _direct_page or _page == "pausa":
		close()
	else:
		_show_page("pausa")


func _show_page(name: String) -> void:
	if name == "conquistas":
		_rebuild_achievements()
	_listening = ""
	_refresh_key_buttons()
	var from_tab := _is_tab(_page) and _is_tab(name)
	_page = name
	for key in _pages:
		_pages[key].visible = key == name
	_tab_row.visible = _is_tab(name)
	_footer.visible = _is_tab(name)
	if _is_tab(name):
		_tab = name
		for key in _tabs:
			_tabs[key].tone(Color("c08a3c") if key == name else UiStyle.PAPER)
		_show_values()
	_title = _pages[name].get_meta("title")
	_sheet.queue_redraw()
	_sfx.play(&"passar")
	var target: Control = _tabs[name] if from_tab else _first_button(_pages[name])
	if target != null:
		target.grab_focus()


func _first_button(page: Control) -> Control:
	for child in page.find_children("*", "Control", true, false):
		if child.focus_mode == Control.FOCUS_ALL and child.is_visible_in_tree():
			return child
	return null


# Cada controle mostra o valor guardado.
func _show_values() -> void:
	for key in _fields:
		(_fields[key][1] as Callable).call()
	if _fields.has("tamanho"): # em tela cheia o tamanho é o do monitor
		(_fields["tamanho"][0] as PaperChoice).enabled = int(_values["modo"]) == 0
	(_fields["correcao"][0] as PaperChoice).enabled = int(_values["daltonismo"]) > 0


func _redraw_texts() -> void:
	_sheet.queue_redraw()
	for key in _fields:
		(_fields[key][0] as Control).queue_redraw()


# Volta ao padrão só o que está na aba à mostra.
func _reset_tab() -> void:
	if _page == "teclas":
		_reset_keys()
		return
	for key: String in TAB_KEYS[_page]:
		if _values[key] != DEFAULTS[key]:
			_values[key] = DEFAULTS[key]
			_apply(key)
	_save()
	_show_values()
	_redraw_texts()
	_sfx.play(&"carimbo")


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


func _in_duel() -> bool:
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("duel"):
		scene = scene.duel()
	return scene != null and scene.get("_table_cards") != null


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


# Todas as linhas têm a mesma altura e o controle encostado na direita, com um traço fino embaixo.
func _add_row(column: Container, text: String, control: Control, height := 43) -> void:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.custom_minimum_size.y = height
	row.draw.connect(func() -> void: row.draw_line(Vector2(0, row.size.y), row.size, Color(UiStyle.INK, 0.16), 1.0))
	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiStyle.ink_label(label, UiStyle.title_font(), 21)
	row.add_child(label)
	row.add_child(control)
	column.add_child(row)


func _add_toggle(column: Container, text: String, key: String) -> void:
	var toggle := SealToggle.new()
	toggle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	toggle.custom_minimum_size.y = 42
	toggle.changed.connect(func(on: bool) -> void:
		_set_value(key, on)
		_sfx.play(&"carimbo"))
	_fields[key] = [toggle, func() -> void: toggle.on = _values[key]]
	_add_row(column, text, toggle)


# `values[i]` é o que se guarda quando a opção `names[i]` está à mostra.
func _add_choice(column: Container, text: String, key: String, names: Array, values: Array) -> void:
	var choice := PaperChoice.new(names)
	choice.changed.connect(func(index: int) -> void:
		if key == "qualidade": # voltar ao automático mede de novo, a partir do tipo da placa
			_values["nivel"] = -1
		_set_value(key, values[index])
		_show_values()
		_sfx.play(&"carimbo"))
	_fields[key] = [choice, func() -> void: choice.index = maxi(values.find(_values[key]), 0)]
	_add_row(column, text, choice)


func _add_note(column: Container, text: String, height := 74) -> Label:
	var note := Label.new()
	note.text = text
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	note.custom_minimum_size.y = height
	UiStyle.ink_label(note, UiStyle.text_font(), 17, Color(UiStyle.INK, 0.8))
	column.add_child(note)
	return note


func _add_button(column: BoxContainer, text: String, tone: Color, action: Callable, ink := UiStyle.INK) -> PaperButton:
	var button := PaperButton.new(text, tone, ink, 19)
	button.focus_mode = Control.FOCUS_ALL
	if action.is_valid():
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
	_sheet.draw_line(Vector2(MARGIN, 94), Vector2(SHEET.x - MARGIN, 94), UiStyle.INK, 2.5)
	# Clipe de metal no alto.
	var clip := PackedVector2Array([Vector2(490, 48), Vector2(490, 2), Vector2(518, 2), Vector2(518, 66), Vector2(498, 66), Vector2(498, 14), Vector2(510, 14), Vector2(510, 50)])
	_sheet.draw_polyline(clip, Color("4a4540"), 6.0, true)
	_sheet.draw_polyline(clip, Color("b8b2a6"), 2.5, true)
