class_name CardBook
extends Control

# O livro: sai da mesa do menu, abre e vira as folhas. É um modelo 3D feito no Blender (tools/livro/); o que está escrito
# nas páginas é do BookPages, desenhado por cima para o texto ficar nítido.
# Aberto e parado, nada em 3D é redesenhado: nem o livro, nem a mesa atrás dele.
signal closed

const MODEL := preload("res://art/livro/livro.glb")
const LEAF_SHADER := preload("res://scenes/menu/book_leaf.gdshader")
# 100 pixels da tela = 1 unidade do modelo, na altura das páginas.
const FOV := 20.4
const PAGE_HEIGHT := 0.6
const COVER_W := 5.5
const HINGE_Y := 0.74 # a dobradiça, com o livro fechado
const SPINE_FLAT := 0.17 # a lombada achata quando o livro abre
const POSE := Vector3(-0.62, 0.42, 0.05) # como o livro se mostra antes de abrir
const FAR := 0.8 # menor, de longe, até endireitar
const MIRROR_LAYER := 2
const LEAF_LEFT := Rect2(114, 47, 526, 626) # a área que a folha cobre, de cada lado
const LEAF_RIGHT := Rect2(640, 47, 526, 626)
const SUN := 0.6 # a luz sobre o livro aberto
const AIR := 0.4
const DIM := 0.35 # quanto dela há na mesa, de onde ele sai
const TABS := [["Cartas", BookPages.Tab.CARDS], ["Relíquias", BookPages.Tab.RELICS], ["Efeitos", BookPages.Tab.EFFECTS]]

var _sfx: Sfx
var _table: MenuTable # a mesa onde o livro estava
var _window: TableWindow
var _view: SubViewport
var _sun: DirectionalLight3D
var _air: Environment
var _dark: StandardMaterial3D # a sombra do livro
var _shade := ColorRect.new()
var _model := Node3D.new()
var _cover: Node3D
var _spine: Node3D
var _left_pages: Node3D
var _shadow := MeshInstance3D.new()
var _leaves: Array = [] # folhas soltas que viram quando o livro abre
var _turn_view: SubViewport # a folha que vira por cima do que está escrito
var _turn_picture: TextureRect
var _turn_leaf: MeshInstance3D
var _spread := Control.new()
var _pages: BookPages
var _turning := false
var _frozen := false # durante a virada, as páginas são fotos para a folha levar
var _still: Array = [] # as fotos das páginas, no lugar do conteúdo vivo
var _mirrors: Array = [] # veem o que está escrito nas páginas, sem a tela mostrar: um guarda as de antes, o outro as de depois
var _busy := true
var _tabs: Array = []
var _arrows: Array = []


func _init(sfx: Sfx, table: MenuTable, window: TableWindow) -> void:
	_sfx = sfx
	_table = table
	_window = window
	size = Vector2(1280, 720)
	z_index = 8
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	# O que está escrito fica em duas camadas: a da tela e a do espelho. Na virada sai da
	# tela e só o espelho o vê, para a página nova ser fotografada sem aparecer.
	var parent: Node = self
	while parent is CanvasItem:
		(parent as CanvasItem).visibility_layer |= MIRROR_LAYER
		parent = parent.get_parent()
	get_viewport().canvas_cull_mask = 0xFFFFFFFF & ~MIRROR_LAYER
	tree_exiting.connect(func() -> void: get_viewport().canvas_cull_mask = 0xFFFFFFFF)
	for i in 2:
		var mirror := SubViewport.new()
		mirror.size = _sharp_size()
		mirror.size_2d_override = Vector2i(1280, 720)
		mirror.size_2d_override_stretch = true
		mirror.world_2d = get_viewport().world_2d # o mesmo mundo da tela
		mirror.transparent_bg = true
		mirror.disable_3d = true
		mirror.gui_disable_input = true
		mirror.canvas_cull_mask = MIRROR_LAYER
		mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(mirror)
		_mirrors.append(mirror)
	_shade.size = size
	_shade.color = Color(0.02, 0.01, 0.0, 0.0)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	_build_model()
	_build_spread()
	_build_turning_leaf()
	for i in 2:
		var photo := TextureRect.new()
		photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		photo.visible = false
		var blend := CanvasItemMaterial.new()
		blend.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
		photo.material = blend
		_spread.add_child(photo)
		_still.append(photo)
	_open()


# As imagens têm os pontos da janela, até 1080 linhas: o livro fica nítido sem pesar em telas maiores.
func _sharp_size() -> Vector2i:
	var tall := clampi(get_window().size.y, 720, 1080) if Quality.level == Quality.HIGH else 720
	return Vector2i(tall * 16 / 9, tall)


# ---- o modelo 3D ----


# Uma vista 3D transparente sobre a tela, com a câmera de cima e a luz da mesa.
func _stage() -> Array:
	var view := SubViewport.new()
	view.size = _sharp_size()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Quality.msaa(Viewport.MSAA_4X)
	add_child(view)
	var picture := TextureRect.new()
	picture.texture = view.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.size = size
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)

	var camera := Camera3D.new()
	camera.fov = FOV
	camera.position = Vector3(0, PAGE_HEIGHT + 3.6 / tan(deg_to_rad(FOV / 2)), 0)
	camera.rotation_degrees = Vector3(-90, 0, 0)
	view.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-56, -34, 0)
	sun.light_energy = SUN
	sun.light_color = Color(1.0, 0.91, 0.78)
	sun.shadow_enabled = Quality.level != Quality.LOW
	view.add_child(sun)
	var world := WorldEnvironment.new()
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color(0.32, 0.24, 0.16) # é o que o latão reflete
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color(0.9, 0.82, 0.72)
	air.ambient_light_energy = AIR
	air.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	world.environment = air
	view.add_child(world)
	return [view, picture, sun, air]


func _build_model() -> void:
	var stage := _stage()
	_view = stage[0]
	_sun = stage[2]
	_air = stage[3]
	_view.add_child(_model)
	var book: Node3D = MODEL.instantiate()
	_model.add_child(book)
	_cover = book.find_child("Capa", true, false)
	_spine = book.find_child("Lombada", true, false)
	_left_pages = book.find_child("PaginasEsq", true, false)
	_left_pages.visible = false

	# A sombra do livro sobre a mesa.
	var fade := Gradient.new()
	fade.set_color(0, Color(0, 0, 0, 0.75))
	fade.set_color(1, Color(0, 0, 0, 0.0))
	fade.add_point(0.62, Color(0, 0, 0, 0.55))
	var blot := GradientTexture2D.new()
	blot.gradient = fade
	blot.fill = GradientTexture2D.FILL_RADIAL
	blot.fill_from = Vector2(0.5, 0.5)
	blot.fill_to = Vector2(1.0, 0.5)
	_dark = StandardMaterial3D.new()
	_dark.albedo_texture = blot
	_dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(COVER_W * 1.5, 9.4)
	_shadow.mesh = floor_mesh
	_shadow.material_override = _dark
	_shadow.position = Vector3(COVER_W / 2 + 0.2, -0.08, 0.25)
	_model.add_child(_shadow)

	for i in 3:
		var leaf := _new_leaf(i * 0.006)
		leaf.visible = false
		_model.add_child(leaf)
		_leaves.append(leaf)


func _new_leaf(raise: float) -> MeshInstance3D:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(5.26, 6.26)
	mesh.subdivide_width = 48
	var look := ShaderMaterial.new()
	look.shader = LEAF_SHADER
	look.set_shader_parameter("paper", _paper_of_model())
	look.set_shader_parameter("lift", raise)
	var leaf := MeshInstance3D.new()
	leaf.mesh = mesh
	leaf.material_override = look
	leaf.extra_cull_margin = 8.0 # o shader leva a folha para fora da caixa original
	return leaf


# O mesmo papel das páginas do modelo.
func _paper_of_model() -> Texture2D:
	var block: MeshInstance3D = _model.find_child("PaginasDir", true, false)
	return (block.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture


static func _set_turn(leaf: MeshInstance3D, value: float) -> void:
	(leaf.material_override as ShaderMaterial).set_shader_parameter("turn", value)


func _build_turning_leaf() -> void:
	var stage := _stage()
	_turn_view = stage[0]
	_turn_picture = stage[1]
	_turn_picture.z_index = 3
	_turn_picture.visible = false
	_turn_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_turn_leaf = _new_leaf(0.03)
	_turn_view.add_child(_turn_leaf)


# Onde o modelo precisa ficar para o livro fechado, girado, continuar no meio da tela.
static func _centered(turn: Vector3) -> Vector3:
	return -(Basis.from_euler(turn) * Vector3(COVER_W / 2, 0.4, 0)) + Vector3(0, 0.4, 0)


# Onde o livro está na mesa, visto por esta câmera. As duas câmeras têm aberturas diferentes: afastando na medida certa,
# ele aparece no mesmo lugar da tela e do mesmo tamanho.
func _on_table() -> Transform3D:
	var seen := _table.camera.global_transform.affine_inverse() * _table.book.global_transform
	seen.origin.z *= tan(deg_to_rad(_table.camera.fov / 2)) / tan(deg_to_rad(FOV / 2))
	return _view.get_camera_3d().transform * seen


func _light_up(amount: float) -> void:
	_sun.light_energy = SUN * lerpf(DIM, 1.0, amount)
	_air.ambient_light_energy = AIR * lerpf(DIM, 1.0, amount)


func _carry(from: Transform3D, to: Transform3D) -> Callable:
	return func(t: float) -> void: _model.transform = from.interpolate_with(to, t)


static func _pose(turn: Vector3) -> Transform3D:
	return Transform3D(Basis.from_euler(turn).scaled(Vector3.ONE * FAR), _centered(turn) * FAR)


# Sai da mesa, se mostra de lado, endireita e abre.
func _open() -> void:
	var start := _on_table()
	_model.transform = start
	_light_up(0.0)
	_dark.albedo_color.a = 0.0
	_shadow.scale.x = 0.75
	await RenderingServer.frame_post_draw # este já está desenhado quando o da mesa some
	_table.book.visible = false
	var enter := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	enter.tween_property(_shade, "color:a", 0.74, 0.5)
	enter.tween_method(_carry(start, _pose(POSE)), 0.0, 1.0, 0.6)
	enter.tween_method(_light_up, 0.0, 1.0, 0.6)
	_sfx.play(&"pegar", 0.0)
	await enter.finished
	_window.hold(true)
	await get_tree().create_timer(0.2).timeout
	_model.position = _centered(POSE) * FAR
	_model.rotation = POSE
	_model.scale = Vector3.ONE * FAR
	var level := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	level.tween_property(_model, "position", _centered(Vector3.ZERO), 0.3)
	level.tween_property(_model, "scale", Vector3.ONE, 0.3)
	level.tween_property(_model, "rotation", Vector3.ZERO, 0.3)
	level.tween_property(_dark, "albedo_color:a", 1.0, 0.3)
	await level.finished
	for leaf: MeshInstance3D in _leaves:
		leaf.visible = true
	var swing := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	swing.tween_property(_cover, "rotation:z", PI, 0.6)
	swing.tween_property(_cover, "position:y", 0.07, 0.6)
	swing.tween_property(_spine, "scale:y", SPINE_FLAT, 0.6)
	swing.tween_property(_model, "position", Vector3.ZERO, 0.6)
	swing.tween_property(_shadow, "position:x", 0.2, 0.6)
	swing.tween_property(_shadow, "scale:x", 1.55, 0.6)
	for i in _leaves.size():
		# A de cima sai primeiro.
		var delay := 0.15 + (_leaves.size() - 1 - i) * 0.1
		swing.tween_method(_turner(_leaves[i]), 0.0, 1.0, 0.45).set_delay(delay)
	_sfx.play(&"livro_abre", 0.03)
	get_tree().create_timer(0.15).timeout.connect(_sfx.play.bind(&"livro_folhas", 0.04))
	# As folhas que viraram formam o maço da esquerda.
	_left_pages.scale.y = 0.05
	swing.tween_callback(_left_pages.show).set_delay(0.55)
	swing.tween_property(_left_pages, "scale:y", 1.0, 0.3).set_delay(0.55)
	await swing.finished
	for leaf: MeshInstance3D in _leaves:
		leaf.visible = false
	var ink := create_tween()
	ink.tween_property(_spread, "modulate:a", 1.0, 0.2)
	_spread.visible = true
	for i in 2: # o último desenho já sem as folhas soltas
		await RenderingServer.frame_post_draw
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED # daqui em diante o livro é uma imagem parada
	_busy = false


func _turner(leaf: MeshInstance3D) -> Callable:
	return func(value: float) -> void: _set_turn(leaf, value)


func _close() -> void:
	if _busy or _turning:
		return
	_busy = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var fade := create_tween()
	fade.tween_property(_spread, "modulate:a", 0.0, 0.15)
	await fade.finished
	_spread.visible = false
	for leaf: MeshInstance3D in _leaves:
		leaf.visible = true
	var swing := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	swing.tween_property(_left_pages, "scale:y", 0.05, 0.2)
	swing.tween_callback(_left_pages.hide).set_delay(0.2)
	swing.tween_property(_cover, "rotation:z", 0.0, 0.6)
	swing.tween_property(_cover, "position:y", HINGE_Y, 0.6)
	swing.tween_property(_spine, "scale:y", 1.0, 0.6)
	swing.tween_property(_model, "position", _centered(Vector3.ZERO), 0.6)
	swing.tween_property(_shadow, "position:x", COVER_W / 2 + 0.2, 0.6)
	swing.tween_property(_shadow, "scale:x", 0.75, 0.6)
	for i in _leaves.size():
		swing.tween_method(_turner(_leaves[i]), 1.0, 0.0, 0.4).set_delay(i * 0.05)
	_sfx.play(&"livro_folhas", 0.04)
	await swing.finished
	_sfx.play(&"livro_fecha", 0.03)
	_window.hold(false)
	var home := _on_table()
	var leave := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	leave.tween_method(_carry(_model.transform, home), 0.0, 1.0, 0.55)
	leave.tween_method(_light_up, 1.0, 0.0, 0.55)
	leave.tween_property(_dark, "albedo_color:a", 0.0, 0.2)
	leave.tween_property(_shade, "color:a", 0.0, 0.55)
	await leave.finished
	_sfx.play(&"livro_pousa", 0.05)
	_table.book.visible = true
	await RenderingServer.frame_post_draw
	closed.emit()


# ---- as páginas ----


func _build_spread() -> void:
	_spread.size = size
	_spread.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spread.modulate.a = 0.0
	_spread.visible = false
	_spread.visibility_layer = MIRROR_LAYER | 1 # o espelho só alcança o que está dentro dela
	add_child(_spread)
	_pages = BookPages.new(_sfx)
	_spread.add_child(_pages)
	for i in TABS.size():
		var tab := PaperButton.new(TABS[i][0], UiStyle.PAPER, UiStyle.INK, 20)
		tab.position = Vector2(140 + i * 158, 10)
		tab.size = Vector2(150, 40)
		tab.pressed.connect(func() -> void: _switch(i))
		_spread.add_child(tab)
		_tabs.append(tab)
	var close := PaperButton.new("Fechar", Color("c08a3c"), UiStyle.INK, 20)
	close.position = Vector2(990, 10)
	close.size = Vector2(160, 40)
	close.pressed.connect(_close)
	_spread.add_child(close)
	for way in [-1, 1]:
		var arrow := PaperButton.new("<" if way < 0 else ">", UiStyle.PAPER, UiStyle.INK, 26)
		arrow.position = Vector2(250 if way < 0 else 452, 612)
		arrow.size = Vector2(58, 38)
		var step: int = way
		arrow.pressed.connect(func() -> void: _flip(step))
		_spread.add_child(arrow)
		_arrows.append(arrow)
	_pages.turn_to(TABS[0][1], 0)
	_pages.apply_layers(MIRROR_LAYER | 1)
	_sync_buttons()


func _switch(index: int) -> void:
	var now := _tab_index()
	if _busy or _turning or index == now:
		return
	_turn(1 if index > now else -1, func() -> void: _pages.turn_to(TABS[index][1], 0))


func _tab_index() -> int:
	for i in TABS.size():
		if TABS[i][1] == _pages.tab:
			return i
	return 0


# `at`: o item que já vem escolhido na folha nova (-1 = o último).
func _flip(way: int, at := 0) -> void:
	if _busy or _turning or _pages.page + way < 0 or _pages.page + way >= _pages.pages():
		return
	_turn(way, func() -> void: _pages.turn_to(_pages.tab, _pages.page + way, at))


# A folha atravessa o livro levando uma página em cada face: o que estava escrito de um lado
# e o que vai estar do outro. As páginas são fotografadas pelo espelho, e a nova nunca
# aparece na tela antes de a folha cobrir.
func _turn(way: int, change: Callable) -> void:
	_turning = true
	_sfx.play(&"comprar", 0.12)
	var before := await _photograph(0)
	_freeze(before[0], before[1])
	change.call()
	var after := await _photograph(1)
	# Virando para a frente, a folha sai da direita e pousa na esquerda; para trás, o inverso.
	var forward := way > 0
	var look := _turn_leaf.material_override as ShaderMaterial
	_print_on(look, "front", before[1] if forward else after[1])
	_print_on(look, "back", after[0] if forward else before[0])
	look.set_shader_parameter("captured", true)
	var from := 0.0 if forward else 1.0
	_set_turn(_turn_leaf, from)
	_turn_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await RenderingServer.frame_post_draw
	# A folha cobre uma das páginas; é nela que a nova entra no lugar.
	_turn_picture.visible = true
	var uncovered: TextureRect = _still[1] if forward else _still[0]
	uncovered.texture = after[1] if forward else after[0]
	var swing := create_tween()
	swing.tween_method(_turner(_turn_leaf), from, 1.0 - from, 0.6).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	await swing.finished
	_thaw()
	_turn_picture.visible = false
	_turn_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	look.set_shader_parameter("captured", false)
	_turning = false


# Um lado da folha que vira mostra uma parte da imagem do espelho.
func _print_on(look: ShaderMaterial, side: String, photo: AtlasTexture) -> void:
	var whole := photo.atlas.get_size()
	look.set_shader_parameter(side, photo.atlas)
	look.set_shader_parameter(side + "_area", Vector4(photo.region.position.x / whole.x, photo.region.position.y / whole.y, photo.region.size.x / whole.x, photo.region.size.y / whole.y))


# O que está escrito nas duas páginas agora, sem o papel: [esquerda, direita]. As imagens ficam na placa de vídeo, sem cópia.
func _photograph(which: int) -> Array:
	var mirror: SubViewport = _mirrors[which]
	mirror.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	# Dois quadros: as cartas novas precisam de um para ficar prontas.
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var dots := mirror.size.y / 720.0
	var pages: Array = []
	for page: Rect2 in [LEAF_LEFT, LEAF_RIGHT]:
		var photo := AtlasTexture.new()
		photo.atlas = mirror.get_texture()
		photo.region = Rect2(page.position * dots, page.size * dots)
		pages.append(photo)
	return pages


# As fotos tomam o lugar do conteúdo, que passa a existir só para o espelho.
func _freeze(left: Texture2D, right: Texture2D) -> void:
	_frozen = true
	_pages.apply_layers(MIRROR_LAYER)
	for i in 2:
		var photo: TextureRect = _still[i]
		photo.texture = left if i == 0 else right
		photo.position = (LEAF_LEFT if i == 0 else LEAF_RIGHT).position
		photo.size = LEAF_LEFT.size
		photo.visible = true
	_sync_buttons()


func _thaw() -> void:
	_frozen = false
	_pages.apply_layers(MIRROR_LAYER | 1)
	for photo: TextureRect in _still:
		photo.visible = false
	_sync_buttons()


func _sync_buttons() -> void:
	(_arrows[0] as PaperButton).visible = _pages.page > 0 and not _frozen
	(_arrows[1] as PaperButton).visible = _pages.page < _pages.pages() - 1 and not _frozen
	for i in _tabs.size():
		(_tabs[i] as PaperButton).tone(Color("c08a3c") if i == _tab_index() else UiStyle.PAPER)


# ---- mouse e teclado ----


func _gui_input(event: InputEvent) -> void:
	if _busy or _turning:
		return
	if event is InputEventMouseMotion:
		_pages.hover(event.position)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_pages.click(event.position)
			MOUSE_BUTTON_WHEEL_UP:
				_flip(-1)
			MOUSE_BUTTON_WHEEL_DOWN:
				_flip(1)


# As setas escolhem na página da esquerda e viram a folha nas beiradas; Tab troca de aba; Esc fecha.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()
		return
	for entry: Array in [["ui_left", Vector2i.LEFT], ["ui_right", Vector2i.RIGHT], ["ui_up", Vector2i.UP], ["ui_down", Vector2i.DOWN]]:
		if event.is_action_pressed(entry[0], true):
			get_viewport().set_input_as_handled()
			if _busy or _turning:
				return
			var way := _pages.step(entry[1])
			if way != 0:
				_flip(way, 0 if way > 0 else -1)
			return
	if event.is_action_pressed("ui_focus_next"):
		get_viewport().set_input_as_handled()
		_switch((_tab_index() + 1) % TABS.size())
