extends Control

# A sala do tesouro: um baú pequeno sobre a mesa. Ao abrir, ele guarda fragmentos de
# memória, uma pedra, uma relíquia ou uma lembrança; as duas últimas o jogador pode levar ou deixar.
const MAP_SCENE := "res://scenes/map/map.tscn"
const BACKGROUND := preload("res://art/fundo/mesa.png")
const SHARDS := preload("res://art/loja/fragmentos.png")
const CARD_SHADER := preload("res://scenes/treasure/card_3d.gdshader")
const FOV := 30.0
const CHEST_AT := Vector2(640, 430) # onde o baú aparece na tela
const YAW := -0.42 # o baú de três quartos, como na foto de referência
const LID_OPEN := -1.9 # radianos
const CARD_SIZE := Vector2(1.1, 1.54)

var _sfx := Sfx.new()
var _faces := CardFaces.new()
var _light := TableLight.new(0.4)
var _view: SubViewport
var _shown: Array = [] # o que o _hud mostrou da última vez
var _chest := Node3D.new()
var _ground := Control.new() # a sombra no chão, desenhada atrás do baú
var _lid: Node3D
var _glow_light := OmniLight3D.new()
var _camera := Camera3D.new()
var _hud := Control.new()
var _stage := Control.new() # o que sai do baú
var _buttons := Control.new()
var _state := &"opening" # opening (o baú chegando), shown, leaving
var _time := 0.0
var _reward: Dictionary
var _card_look: ShaderMaterial
var _card: MeshInstance3D
var _relic: Node3D
var _peeking := false # o mouse está em cima da carta
var _burning := false
var _flying := false
var _held := false # a carta está erguida por causa do mouse ou do fogo
var _hint := ""
var _cover: ColorRect


func _ready() -> void:
	theme = UiStyle.theme()
	add_child(_sfx)
	add_child(_faces)
	add_child(Mood.backdrop(BACKGROUND, &"loja"))
	add_child(_light)
	Mood.light(_light, &"loja")
	_reward = RunState.treasure_reward()
	_build_chest()
	_fill()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.size = Vector2(1280, 720)
	add_child(_stage)
	_hud.size = Vector2(1280, 720)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.draw.connect(_draw_hud)
	add_child(_hud)
	_buttons.size = Vector2(1280, 720)
	_buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_buttons)
	_cover = ColorRect.new()
	_cover.color = Color.BLACK
	_cover.size = Vector2(1280, 720)
	_cover.z_index = 20
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cover)
	create_tween().tween_property(_cover, "color:a", 0.0, 0.7)
	# Já aberto numa visita anterior: a mesma recompensa espera a decisão.
	_ground.queue_redraw()
	_drop_in()


func _process(delta: float) -> void:
	_time += delta
	_peek(delta)
	var flicker := sin(_time * 7.0) * 0.04 + sin(_time * 13.0) * 0.02
	var power := 1.05
	_light.set_lights([
		{"at": CHEST_AT + Vector2(0, -40), "radius": 560.0, "strength": power + flicker * 0.5},
		{"at": Vector2(640, 660), "radius": 300.0, "strength": 0.35},
	])
	var now := [_hint, Settings.text_scale]
	if now != _shown: # os papéis só são refeitos quando o texto muda
		_shown = now
		_hud.queue_redraw()


# ---- o baú ----


func _build_chest() -> void:
	_view = SubViewport.new()
	_view.size = Vector2i(1280, 720)
	_view.transparent_bg = true
	_view.own_world_3d = true
	_view.msaa_3d = Quality.msaa(Viewport.MSAA_4X)
	add_child(_view)
	_ground.size = Vector2(1280, 720)
	_ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ground.draw.connect(_draw_ground)
	add_child(_ground)
	var picture := TextureRect.new()
	picture.texture = _view.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.size = Vector2(1280, 720)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)

	_camera.fov = FOV
	_camera.position = Vector3(0, 7.0, 9.6)
	_view.add_child(_camera)
	_camera.look_at(Vector3(0, 1.05, 0.0))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -24, 0)
	sun.light_energy = 0.62
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.shadow_enabled = Quality.level != Quality.LOW
	_view.add_child(sun)
	var world := WorldEnvironment.new()
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color(0.3, 0.22, 0.14) # o latão reflete isto
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color(0.7, 0.68, 0.66)
	air.ambient_light_energy = 0.4
	air.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	world.environment = air
	_view.add_child(world)


	_view.add_child(_chest)
	_chest.rotation.y = YAW
	var model: Node3D = ChestModel.build()
	_chest.add_child(model)
	_lid = model.find_child("Tampa", true, false)
	_lid.rotation.x = LID_OPEN # a tampa do modelo não convence fechada: o baú já chega aberto
	_glow_light.position = Vector3(0, 1.4, 0)
	_glow_light.light_color = Color(1.0, 0.78, 0.35)
	_glow_light.light_energy = 0.45
	_glow_light.omni_range = 4.5
	_chest.add_child(_glow_light)


# A base do baú projetada na tela, em camadas escuras que esmaecem para fora: é o que faz ele
# parecer apoiado na mesa, e não solto diante dela.
func _draw_ground() -> void:
	var half := Vector2(1.53, 0.95) # metade da base do baú
	var corner := 0.25
	var spread := 0.65
	var layers := 16
	for i in range(layers - 1, -1, -1):
		var grow := spread * float(i) / (layers - 1)
		var radius := corner + grow
		var points := PackedVector2Array()
		for c in 4:
			var center := Vector2(half.x - corner if c == 0 or c == 3 else corner - half.x, half.y - corner if c < 2 else corner - half.y)
			for step in 6:
				var angle := (c - 1) * PI / 2.0 + step * PI / 10.0
				var flat := center + Vector2.from_angle(angle + PI / 2.0) * radius
				var world := Vector3(flat.x + 0.1, 0.0, flat.y + 0.05).rotated(Vector3.UP, YAW)
				points.append(_camera.unproject_position(world))
		var near := 1.0 - float(i) / (layers - 1) # 1 colado na base, 0 na borda de fora
		_ground.draw_colored_polygon(points, Color(0, 0, 0, 0.04 + 0.16 * near * near))


func _drop_in() -> void:
	_chest.position = Vector3(0, 6.0, 0)
	var fall := create_tween().set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	fall.tween_property(_chest, "position:y", 0.0, 0.7)
	get_tree().create_timer(0.38).timeout.connect(_sfx.play.bind(&"mesa", 0.1))
	await fall.finished
	_reveal()


# ---- abrir ----


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _state == &"shown" and is_instance_valid(_card):
		_peeking = _card_area().has_point(event.position)
		mouse_default_cursor_shape = Control.CURSOR_HELP if _peeking else Control.CURSOR_ARROW


# ---- olhar a carta ----


# Onde a carta está na tela agora, com folga; serve para saber se o mouse está sobre ela.
func _card_area() -> Rect2:
	var at := _camera.unproject_position(_card.global_position)
	var half := Vector2(70, 82) * (1.9 if _held else 1.0)
	return Rect2(at - half, half * 2.0)


# Com o mouse em cima, a carta sobe para fora do baú, de frente, para ser lida.
func _peek(delta: float) -> void:
	if not is_instance_valid(_card) or _state != &"shown" or _flying:
		return
	var up := _peeking or _burning
	_held = up
	var rest := Vector3(0.15, 0.6, -0.22)
	var raised := Vector3(1.0, 2.3, 2.2) # bem na frente do baú, para nenhum canto dele cobrir a carta
	var ease_to := 1.0 - exp(-delta * 11.0)
	_card.position = _card.position.lerp(raised if up else rest, ease_to)
	var turned := Vector3(deg_to_rad(-32), -YAW, 0.0) if up else Vector3(deg_to_rad(-50), deg_to_rad(9), deg_to_rad(-4))
	_card.rotation = _card.rotation.lerp(turned, ease_to)
	_card.scale = _card.scale.lerp(Vector3.ONE * (1.5 if up else 1.0), ease_to)


# ---- o que estava dentro ----
# Já está lá dentro desde o começo, escondido pela tampa: abrir só revela.


func _fill() -> void:
	match _reward["kind"]:
		&"fragments":
			_fill_fragments()
		&"gem":
			_fill_gem()
		&"relic":
			_fill_relic()
		&"card":
			_fill_card()


func _reveal() -> void:
	_state = &"shown"
	var bonus := RunState.chest_bonus() # o que a Corrente com chave acha a mais
	match _reward["kind"]:
		&"relic":
			_sfx.play(&"nitida", 0.1)
			_ask_relic()
		&"fragments":
			RunState.take_treasure(_reward)
			_sfx.play(&"caco", 0.2)
			_hint = Idioma.t("+%d fragmentos") % (_reward["amount"] + bonus)
			bonus = 0
			_ask([["Continuar", Color("c08a3c"), _finish]])
		&"gem":
			RunState.take_treasure(_reward)
			_sfx.play(&"nitida", 0.1)
			_hint = Idioma.t(RunState.GEM_TEXTS[_reward["gem"]])
			_ask([["Continuar", Color("c08a3c"), _finish]])
		&"card":
			_sfx.play(&"comprar")
			_hint = Idioma.t("Uma lembrança no fundo do baú: levar ou deixar?")
			_ask([["Levar", Color("c08a3c"), _take_card], ["Passar", UiStyle.PAPER, _skip_card]])
	if bonus > 0:
		_hint += (" · " if _hint != "" else "") + Idioma.t("+%d fragmentos") % bonus


# Depois de um instante no fundo do baú, a peça sobe para ser vista, e a tira embaixo pergunta o que fazer com ela.
func _ask_relic() -> void:
	await get_tree().create_timer(0.8).timeout
	var rise := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	rise.tween_property(_relic, "position", Vector3(0.45, 2.1, 1.0), 0.7)
	rise.tween_property(_relic, "scale", Vector3.ONE * 1.7, 0.7)
	await rise.finished
	_hint = ""
	var choice := RelicChoice.new(_reward["relic"], RunState.relics, _sfx)
	add_child(choice)
	var answer: Array = await choice.decided
	if answer[0]:
		_reward["out"] = answer[1]
		RunState.take_treasure(_reward)
	else:
		RunState.skip_treasure()
	_finish()


# Um montinho de cacos no fundo.
func _fill_fragments() -> void:
	var cols := 4 if SHARDS.get_width() >= 1024 else 1
	var count := mini(int(_reward["amount"]), 9)
	for i in count:
		var cut := AtlasTexture.new()
		cut.atlas = SHARDS
		cut.region = Rect2(256 * (i % cols), 0, 256, 256)
		var shard := Sprite3D.new()
		shard.texture = cut
		shard.pixel_size = 0.0027
		shard.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		shard.modulate = Color(1.1, 1.05, 0.95)
		shard.position = Vector3(sin(i * 2.4) * 0.8, 0.66 + (i % 3) * 0.07, cos(i * 1.9) * 0.35 - 0.3)
		_chest.add_child(shard)


# A pedra deitada no fundo, com a mesa para cima, acendendo a madeira em volta.
func _fill_gem() -> void:
	var kind: StringName = _reward["gem"]
	var stone := MeshInstance3D.new()
	stone.mesh = GemMesh.build(kind)
	stone.material_override = GemMesh.look(kind)
	stone.scale = Vector3.ONE * 0.62
	stone.position = Vector3(0.1, 0.68, -0.3)
	stone.rotation = Vector3(-1.25, 0.0, 0.35)
	var spark := OmniLight3D.new()
	var tone: Color = Gem.KINDS[kind][1]
	spark.light_color = tone.lightened(0.45)
	spark.light_energy = 1.2
	spark.omni_range = 1.8
	spark.position = Vector3(0, 0.75, -0.2)
	_chest.add_child(spark)
	_chest.add_child(stone)


# A relíquia de pé no fundo, virada para quem olha.
func _fill_relic() -> void:
	var piece := RelicView.model(_reward["relic"])
	var bounds := RelicView.bounds_of(piece)
	var grow := 0.95 / bounds.size.length()
	piece.scale = Vector3.ONE * grow
	piece.rotation = Vector3(0.65, PI - YAW, 0.0)
	piece.position = -(piece.basis * bounds.get_center())
	_relic = Node3D.new()
	_relic.position = Vector3(0.1, 0.8, -0.15)
	_relic.add_child(piece)
	_chest.add_child(_relic)


# A carta deitada no fundo, encostada na parede de trás, como o envelope da foto.
func _fill_card() -> void:
	var card: CardData = _reward["card"]
	_card_look = ShaderMaterial.new()
	_card_look.shader = CARD_SHADER
	_card_look.set_shader_parameter("face", _faces.texture(card))
	var quad := QuadMesh.new()
	quad.size = CARD_SIZE
	var sheet := MeshInstance3D.new()
	sheet.mesh = quad
	sheet.material_override = _card_look
	sheet.rotation = Vector3(deg_to_rad(-50), deg_to_rad(9), deg_to_rad(-4))
	sheet.position = Vector3(0.15, 0.6, -0.22)
	_chest.add_child(sheet)
	_card = sheet


func _ask(options: Array) -> void:
	var width := 190.0
	var gap := 24.0
	var left := 640.0 - (options.size() * width + (options.size() - 1) * gap) / 2.0
	for i in options.size():
		var option: Array = options[i]
		var button := PaperButton.new(option[0], option[1], UiStyle.INK, 22)
		button.size = Vector2(width, 46)
		button.position = Vector2(left + i * (width + gap), 584)
		button.pressed.connect(option[2])
		button.modulate.a = 0.0
		_buttons.add_child(button)
		create_tween().tween_property(button, "modulate:a", 1.0, 0.25)


func _clear_buttons() -> void:
	for button in _buttons.get_children():
		button.queue_free()


func _take_card() -> void:
	_clear_buttons()
	_flying = true
	RunState.take_treasure(_reward)
	_sfx.play(&"baixar", 0.1)
	# A carta sai do baú e vai para o baralho, no canto.
	var goal := _camera.project_position(Vector2(1160, 570), 12.0)
	var fly := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	fly.tween_property(_card, "global_position", goal, 0.5)
	fly.tween_property(_card, "scale", Vector3.ONE * 0.25, 0.5)
	await fly.finished
	_finish()


func _skip_card() -> void:
	_clear_buttons()
	RunState.skip_treasure()
	_hint = ""
	_burning = true # a carta sobe para fora do baú, onde nada a esconde
	await get_tree().create_timer(0.6).timeout
	_sfx.play(&"queimar")
	var at := _camera.unproject_position(_card.global_position)
	Embers.burst(self, at, Vector2(240, 330), 0.0)
	_card_look.set_shader_parameter("burn_seed", randf() * 30.0)
	_card_look.set_shader_parameter("burn_origin", Vector2(randf_range(0.15, 0.85), 1.05))
	var fire := create_tween()
	fire.tween_method(func(value: float) -> void: _card_look.set_shader_parameter("burn", value), 0.0, 1.0, 1.1)
	await fire.finished
	await get_tree().create_timer(0.3).timeout
	_finish()


func _finish() -> void:
	if _state == &"leaving":
		return
	_state = &"leaving"
	_clear_buttons()
	Transition.to(MAP_SCENE)


# ---- por cima de tudo ----


func _draw_hud() -> void:
	var title := Idioma.t("Tesouro")
	var font := UiStyle.title_font(0.7)
	var strip := Rect2(430, 26, 420, 40)
	UiStyle.draw_paper(_hud, strip, Color("cdb184"), 5, Vector2(3, 4))
	_hud.draw_string(font, Vector2(strip.position.x, strip.end.y - 11), title, HORIZONTAL_ALIGNMENT_CENTER, strip.size.x, 24, UiStyle.INK)
	var text := _hint
	if text.is_empty():
		return
	var note := Rect2(310, 652, 660, 36)
	UiStyle.draw_paper(_hud, note, Color("cdb184"), 9, Vector2(3, 4))
	_hud.draw_string(font, Vector2(note.position.x, note.end.y - 10), text, HORIZONTAL_ALIGNMENT_CENTER, note.size.x, Idioma.fit(font, text, note.size.x - 24, 21), UiStyle.INK)
