extends CanvasLayer

# Autoload "Settings": ficha de ajustes disponível em qualquer cena.
# Abre pelo lacre no canto ou com Esc. F11 alterna a tela cheia.
const FILE := "user://ajustes.cfg"
const SHEET := Vector2(520, 668)
const SEAL_AREA := Rect2(1201, 22, 62, 62)
const MENU_SCENE := "res://scenes/menu/menu.tscn"

var shake := true # tremor da mesa nos impactos

var _values := {"sons": 5, "voz": 5, "musica": 3, "cheia": false, "vsync": true, "tremor": true, "idioma": ""}
var _root := Control.new()
var _sheet := Control.new()
var _seal := Control.new()
var _full_toggle: SealToggle
var _resume: PaperButton
var _abandon: PaperButton
var _pair: HBoxContainer # "Menu principal" e "Abandonar run"
var _language_row: Control
var _language_changed := false
var _return_focus: Control # o que estava marcado antes de a ficha abrir
var _sfx: Sfx
var _tween: Tween


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["Efeitos", "Voz", "Musica"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	_load()
	_sfx = Sfx.new()
	add_child(_sfx)
	add_child(Ambience.new())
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
	_return_focus = get_viewport().gui_get_focus_owner()
	_abandon.visible = _can_abandon()
	# O idioma se troca no menu: no meio de um duelo os textos já desenhados ficariam no antigo.
	var in_menu := _in_menu()
	_language_row.visible = in_menu
	_pair.visible = not in_menu
	_resume.grab_focus()
	_sfx.play(&"pegar")
	# A ficha cai sobre a mesa.
	_sheet.position = Vector2((1280 - SHEET.x) / 2, -SHEET.y)
	_sheet.rotation = 0.14
	_tween = create_tween().set_parallel()
	_tween.tween_property(_sheet, "position:y", (720 - SHEET.y) / 2, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_sheet, "rotation", -0.012, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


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
	_sfx.play(&"carimbo")
	if _language_changed:
		_language_changed = false
		if _in_menu():
			Transition.reload() # o menu se redesenha no idioma novo


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_ESCAPE:
		if is_open():
			close()
		else:
			open()
	elif key.keycode == KEY_F11 or (key.alt_pressed and key.keycode == KEY_ENTER):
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
	for key in _values:
		# Só mexe na janela se o jogador já tiver escolhido algo diferente do padrão.
		if key != "cheia" or _values[key]:
			_apply(key)


func _set_value(key: String, value: Variant) -> void:
	_values[key] = value
	_apply(key)
	var file := ConfigFile.new()
	for name in _values:
		file.set_value("ajustes", name, _values[name])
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
	column.add_theme_constant_override("separation", 7)
	_sheet.add_child(column)

	for row in [["sons", "Sons"], ["voz", "Voz"], ["musica", "Música"]]:
		var candles := CandleRow.new()
		candles.level = _values[row[0]]
		candles.changed.connect(func(level: int) -> void:
			_set_value(row[0], level)
			_sfx.play(&"baixar" if row[0] == "sons" else &"passar"))
		_add_row(column, row[1], candles)

	for row in [["cheia", "Tela cheia"], ["vsync", "V-Sync"], ["tremor", "Tremor da mesa"]]:
		var toggle := SealToggle.new()
		toggle.on = _values[row[0]]
		toggle.changed.connect(func(on: bool) -> void:
			_set_value(row[0], on)
			_sfx.play(&"carimbo"))
		_add_row(column, row[1], toggle)
		if row[0] == "cheia":
			_full_toggle = toggle

	_language_row = _add_language_row(column)

	var gap := Control.new()
	gap.custom_minimum_size.y = 6
	column.add_child(gap)
	_resume = _add_button(column, "Voltar ao jogo", Color("c08a3c"), close)
	_pair = HBoxContainer.new()
	_pair.add_theme_constant_override("separation", 10)
	column.add_child(_pair)
	_add_button(_pair, "Menu principal", UiStyle.PAPER, func() -> void:
		close()
		Transition.to(MENU_SCENE)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_abandon = _add_button(_pair, "Abandonar run", UiStyle.PAPER, _confirm_abandon, UiStyle.WAX)
	_abandon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_add_button(column, "Sair do jogo", Color("b4705a"), func() -> void: get_tree().quit())


# Um botão que passa por todos os idiomas, cada um com o próprio nome.
func _add_language_row(column: VBoxContainer) -> Control:
	var button := PaperButton.new("", UiStyle.PAPER, UiStyle.INK, 19)
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.focus_mode = Control.FOCUS_ALL
	button.custom_minimum_size.x = 170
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


func _add_row(column: VBoxContainer, text: String, control: Control) -> void:
	var row := HBoxContainer.new()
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
	_sheet.draw_string(UiStyle.title_font(0.7), Vector2(0, 76), Idioma.t("Ficha de Ajustes"), HORIZONTAL_ALIGNMENT_CENTER, SHEET.x, 36, UiStyle.INK)
	_sheet.draw_line(Vector2(64, 94), Vector2(SHEET.x - 64, 94), UiStyle.INK, 2.5)
	# Clipe de metal no alto.
	var clip := PackedVector2Array([Vector2(430, 48), Vector2(430, 2), Vector2(458, 2), Vector2(458, 66), Vector2(438, 66), Vector2(438, 14), Vector2(450, 14), Vector2(450, 50)])
	_sheet.draw_polyline(clip, Color("4a4540"), 6.0, true)
	_sheet.draw_polyline(clip, Color("b8b2a6"), 2.5, true)
