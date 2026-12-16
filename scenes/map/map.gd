extends Control

# Mapa de salas: uma folha comprida aberta na mesa, à luz de velas. O jogador começa embaixo e sobe até o último rival.
# A tinta é do MapSheet, a mesa e a câmera são do MapTable; aqui ficam as escolhas e o que fica por cima da tela.
const BATTLE := "res://scenes/battle/battle.tscn"
const SHOP := "res://scenes/shop/shop.tscn"
const TREASURE := "res://scenes/treasure/treasure.tscn"
const SHARDS := preload("res://art/loja/fragmentos.png")
const WHEEL_STEP := 2.2 # quanto a roda do mouse anda na folha
const KEY_SPEED := 12.0
const DRAG_STEP := 0.03
const TALL := [540, 800] # altura dessa imagem, por qualidade
const DRAG_START := 8.0 # um clique que anda mais que isto está arrastando a folha

var _faces := CardFaces.new()
var _sfx := Sfx.new()
var _sheet := MapSheet.new()
var _table: MapTable
var _frame: SubViewport # abaixo da qualidade alta, a mesa 3D é desenhada aqui, numa imagem menor que a tela
var _picture := TextureRect.new()
var _hovered := -1
var _moving := false
var _locked := false # uma escolha de lembrança aberta
var _pressed := false
var _dragged := 0.0
var _hud := Control.new() # o que fica na tela: rótulo, semente, fragmentos
var _shown: Array = [] # o que o _hud mostrou da última vez


func _ready() -> void:
	theme = UiStyle.theme()
	add_child(_faces)
	add_child(_sfx)
	add_child(_sheet)
	_table = MapTable.new(_sheet)
	add_child(_table)
	_picture.size = Vector2(1280, 720)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_picture)
	add_to_group(Quality.GROUP)
	get_window().size_changed.connect(fit_quality)
	fit_quality()
	add_child(_dim_edges())
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.size = Vector2(1280, 720)
	_hud.draw.connect(_draw_hud)
	add_child(_hud)
	var pack := DeckButton.new(_faces.texture(null))
	pack.position = Vector2(1190, 570)
	pack.pressed.connect(_open_deck)
	add_child(pack)
	# Na primeira vez a câmera desce do último rival até o começo; ao voltar, sobe da sala anterior até a vencida.
	var here := RunState.cleared
	if here == -1:
		_table.jump_to(MapSheet.BOSS)
		_table.show_spot(MapSheet.START, 1.6)
	else:
		_table.jump_to(_sheet.spot(RunState.trail[-2] if RunState.trail.size() > 1 else -1))
		_table.show_spot(_sheet.spot(here), 2.6)


func _exit_tree() -> void:
	get_window().size_changed.disconnect(fit_quality)


func fit_quality() -> void:
	var small := Quality.level != Quality.HIGH
	if small and _frame == null:
		_frame = SubViewport.new()
		_frame.own_world_3d = true
		_frame.gui_disable_input = true
		add_child(_frame)
		_picture.texture = _frame.get_texture()
	if small:
		var tall := mini(TALL[Quality.level], get_window().size.y)
		_frame.size = Vector2i(tall * 16 / 9, tall)
	_picture.visible = small
	var place: Node = _frame if small else self
	if _table.get_parent() != place:
		_table.reparent(place)
	_table.fit_quality()


# Os cantos da tela somem no escuro da sala.
func _dim_edges() -> TextureRect:
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.set_color(0, Color(0, 0, 0, 0))
	fade.gradient.set_color(1, Color(0, 0, 0, 0.8))
	fade.gradient.set_offset(0, 0.5)
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(0.5, 0.5)
	fade.fill_to = Vector2(1.08, 0.95)
	var rect := TextureRect.new()
	rect.texture = fade
	rect.size = Vector2(1280, 720)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _process(delta: float) -> void:
	if not _locked and not _moving:
		var push := Input.get_axis("ui_up", "ui_down")
		if push != 0.0:
			_table.scroll(push * KEY_SPEED * delta)
	# O que fica por cima só é refeito quando muda: o papel e a medida dos textos custam caro a cada quadro.
	var now := [_hovered, _moving, _locked, RunState.fragments, Settings.text_scale]
	if now != _shown:
		_shown = now
		_hud.queue_redraw()


func _room_at(at: Vector2) -> int:
	if _moving or _locked:
		return -1
	for id in RunState.available():
		var center := _table.to_screen(_sheet.spot(id))
		var side := _table.to_screen(_sheet.spot(id) + Vector2(_sheet.reach(id), 0))
		if at.distance_to(center) <= center.distance_to(side):
			return id
	return -1


func _hover(id: int) -> void:
	if id == _hovered:
		return
	_hovered = id
	_sheet.hover(id)
	mouse_default_cursor_shape = CURSOR_ARROW if id < 0 else CURSOR_POINTING_HAND
	if id >= 0:
		_sfx.play(&"passar", 0.15)


func _gui_input(event: InputEvent) -> void:
	if _moving or _locked:
		return
	if event is InputEventMouseMotion:
		if _pressed:
			_dragged += event.relative.length()
			if _dragged > DRAG_START:
				_table.scroll(-event.relative.y * DRAG_STEP)
		_hover(-1 if _pressed and _dragged > DRAG_START else _room_at(event.position))
	elif event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if event.pressed:
					_table.scroll(-WHEEL_STEP)
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					_table.scroll(WHEEL_STEP)
			MOUSE_BUTTON_LEFT:
				if event.pressed:
					_pressed = true
					_dragged = 0.0
				elif _pressed:
					_pressed = false
					var chosen := _room_at(event.position)
					if chosen >= 0 and _dragged <= DRAG_START:
						_enter(chosen)


func _enter(id: int) -> void:
	_moving = true
	_hover(-1)
	_sfx.play(&"comprar")
	RunState.enter(id)
	# O fio anda até a sala antes de a porta se abrir.
	await _sheet.advance(RunState.cleared, id, _sfx)
	await get_tree().create_timer(0.25).timeout
	var kind: int = RunState.room()["kind"]
	if kind == MapGen.Kind.MEMORY:
		_moving = false
		_open_memory()
	elif kind == MapGen.Kind.SHOP:
		Transition.to(SHOP)
	elif kind == MapGen.Kind.TREASURE:
		Transition.to(TREASURE)
	else:
		Transition.to(BATTLE)


func _open_deck() -> void:
	if _locked or _moving:
		return
	_locked = true
	_hover(-1)
	_sfx.play(&"comprar")
	var view := DeckView.new(_faces, _sfx)
	add_child(view)
	view.closed.connect(func() -> void:
		view.queue_free()
		_locked = false)


func _open_memory() -> void:
	_locked = true
	var screen := ResultScreen.new(_sfx)
	add_child(screen)
	screen.show_reward("Uma lembrança", "Escolha uma para recuperar. Ela toma o lugar de um Husk.", "", RunState.reward_choices(), _faces, "Continuar")
	screen.next_fight.connect(func(reward: CardData) -> void:
		RunState.take_reward(reward)
		screen.queue_free()
		_sheet.refresh()
		_table.show_spot(_sheet.spot(RunState.cleared), 2.6)
		_locked = false)


# Por cima da mesa: legível mesmo no escuro.
func _draw_hud() -> void:
	var seed_text := Idioma.t("Semente %d") % RunState.map_seed
	if RunState.loop > 0:
		seed_text = Idioma.t("Modo infinito · volta %d") % RunState.loop
	_hud.draw_string_outline(UiStyle.title_font(0.7), Vector2(24, 700), seed_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 5, Color("140c07"))
	_hud.draw_string(UiStyle.title_font(0.7), Vector2(24, 700), seed_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UiStyle.CHALK)
	_draw_label()
	_draw_fragments()


func _draw_label() -> void:
	var text := ""
	var rule := ""
	if _hovered >= 0:
		var room: Dictionary = RunState.map[_hovered]
		text = Idioma.t(MapGen.KIND_NAMES[room["kind"]])
		if room["kind"] == MapGen.Kind.FIGHT or room["kind"] == MapGen.Kind.HARD or room["kind"] == MapGen.Kind.BOSS:
			var rival := _sheet.rival_of(room)
			text += ": " + (Idioma.t(rival.title) if RunState.knows(rival) else "???")
			rule = Idioma.t(rival.rule_text) if RunState.knows(rival) else ""
	elif not _moving and not _locked:
		text = Idioma.t("Escolha o caminho")
	if text.is_empty():
		return
	if not rule.is_empty():
		var note := Rect2(390, 692, 500, 22)
		UiStyle.draw_paper(_hud, note, Color("cdb184"), 7, Vector2(2, 3))
		_hud.draw_string(UiStyle.text_font(), Vector2(note.position.x, note.end.y - 5), rule, HORIZONTAL_ALIGNMENT_CENTER, note.size.x, Idioma.fit(UiStyle.text_font(), rule, note.size.x - 14, 17), UiStyle.INK)
	var strip := Rect2(430, 652, 420, 34)
	UiStyle.draw_paper(_hud, strip, Color("cdb184"), 5, Vector2(3, 4))
	_hud.draw_string(UiStyle.title_font(0.7), Vector2(strip.position.x, strip.end.y - 9), text, HORIZONTAL_ALIGNMENT_CENTER, strip.size.x, Idioma.fit(UiStyle.title_font(0.7), text, strip.size.x - 18, 21), UiStyle.INK)


# Quantos fragmentos o jogador tem, no canto de baixo à direita.
func _draw_fragments() -> void:
	var text := "× %d" % RunState.fragments
	var font := UiStyle.title_font(0.7)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var at := Vector2(1256 - width, 700)
	_hud.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 6, Color("140c07"))
	_hud.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UiStyle.CHALK)
	_hud.draw_texture_rect_region(SHARDS, Rect2(at + Vector2(-40, -30), Vector2(38, 38)), Rect2(0, 0, 256, 256))
