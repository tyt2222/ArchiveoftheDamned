class_name CardBook
extends Control

# O livro: sai da mesa do menu, abre e vira as folhas. É um modelo 3D feito no Blender (tools/livro/); o que está escrito
# nas páginas é do BookPages, desenhado por cima para o texto ficar nítido.
# Aberto e parado, nada em 3D é redesenhado: nem o livro, nem a mesa atrás dele.
signal closed

enum Leaf { DOWN, LIFTING, HELD, FALLING }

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
const SHIFT := 36.0 # o livro aberto fica um pouco à direita: à esquerda saem os marcadores
const LEAF_W := 5.26
const EDGE := 38.0 # a beirada da folha: com o mouse ali, a ponta se levanta
const PEEK := 0.07 # quanto ela se levanta
const PULL := 10.0 # quanto o mouse anda, segurando, para ser a folha e não um clique
const FLICK := 700.0 # solta nesta velocidade, a folha segue sozinha
const BOOKMARKS := [preload("res://art/livro/marcador_1.png"), preload("res://art/livro/marcador_2.png"), preload("res://art/livro/marcador_3.png"), preload("res://art/livro/marcador_4.png")]
const TABS := [["Cartas", BookPages.Tab.CARDS], ["Relíquias", BookPages.Tab.RELICS], ["Efeitos", BookPages.Tab.EFFECTS], ["Rivais", BookPages.Tab.RIVALS]]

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
var _leaf := Leaf.DOWN
var _way := 0 # para onde a folha de cima vai: 1 = para a frente, -1 = para trás
var _turn := 0.0 # onde ela está: 0 = deitada à direita, 1 = à esquerda
var _peeking := false # o mouse está na beirada
var _pressed := false
var _dragging := false
var _finish := false # a folha vai até o outro lado sozinha
var _press := Vector2.ZERO
var _mouse := Vector2.ZERO
var _came_from: Array = [] # a aba, a folha e o item de antes, se ela voltar
var _after := Callable() # o que foi pedido com a folha no ar
var _still: Array = [] # durante a virada, as fotos das páginas tomam o lugar do conteúdo vivo
var _mirrors: Array = [] # veem o que está escrito nas páginas, sem a tela mostrar: um guarda as de antes, o outro as de depois
var _busy := true
var _bookmarks: Array = []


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
	mesh.size = Vector2(LEAF_W, 6.26)
	mesh.subdivide_width = 48
	mesh.subdivide_depth = 12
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
	_turn_leaf.position.x = SHIFT / 100.0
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


# Leva o livro de um lugar a outro. Na ponta em que ele está na mesa (`table_end`: 0 = sai dela, 1 = volta para ela), a
# câmera tem a abertura da câmera da mesa, e o livro afasta na mesma medida: só a perspectiva muda, e a troca não se vê.
func _carry(from: Transform3D, to: Transform3D, table_end: float) -> Callable:
	var camera := _view.get_camera_3d()
	var narrow := tan(deg_to_rad(FOV / 2))
	var wide := tan(deg_to_rad(_table.camera.fov / 2))
	return func(t: float) -> void:
		var open := lerpf(narrow, wide, 1.0 - absf(t - table_end))
		var seen := camera.transform.affine_inverse() * from.interpolate_with(to, t)
		seen.origin.z *= narrow / open
		camera.fov = rad_to_deg(2.0 * atan(open))
		_model.transform = camera.transform * seen


static func _pose(turn: Vector3) -> Transform3D:
	return Transform3D(Basis.from_euler(turn).scaled(Vector3.ONE * FAR), _centered(turn) * FAR)


# Sai da mesa, se mostra de lado, endireita e abre.
func _open() -> void:
	var start := _on_table()
	_carry(start, start, 0.0).call(0.0)
	_light_up(0.0)
	_dark.albedo_color.a = 0.0
	_shadow.scale.x = 0.75
	await RenderingServer.frame_post_draw # este já está desenhado quando o da mesa some
	_table.book.visible = false
	var enter := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	enter.tween_property(_shade, "color:a", 0.74, 0.5)
	enter.tween_method(_carry(start, _pose(POSE), 0.0), 0.0, 1.0, 0.6)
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
	swing.tween_property(_model, "position", Vector3(SHIFT / 100.0, 0, 0), 0.6)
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
	_pages.mark_read()
	for i in 2: # o último desenho já sem as folhas soltas
		await RenderingServer.frame_post_draw
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED # daqui em diante o livro é uma imagem parada
	_busy = false


func _turner(leaf: MeshInstance3D) -> Callable:
	return func(value: float) -> void: _set_turn(leaf, value)


func _close() -> void:
	if _busy or _wait_leaf(_close):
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
	leave.tween_method(_carry(_model.transform, home, 1.0), 0.0, 1.0, 0.55)
	leave.tween_method(_light_up, 1.0, 0.0, 0.55)
	leave.tween_property(_dark, "albedo_color:a", 0.0, 0.2)
	leave.tween_property(_shade, "color:a", 0.0, 0.55)
	await leave.finished
	_sfx.play(&"livro_pousa", 0.05)
	_table.mark_book(RivalLore.anything_new())
	_table.book.visible = true
	await RenderingServer.frame_post_draw
	closed.emit()


# ---- as páginas ----


func _build_spread() -> void:
	_spread.size = size
	_spread.position.x = SHIFT
	_spread.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spread.modulate.a = 0.0
	_spread.visible = false
	_spread.visibility_layer = MIRROR_LAYER | 1 # o espelho só alcança o que está dentro dela
	add_child(_spread)
	_pages = BookPages.new(_sfx)
	_spread.add_child(_pages)
	# Os marcadores saem de trás da folha da esquerda: daqui para a direita, ela os cobre.
	var behind := Control.new()
	behind.position.x = -SHIFT
	behind.size = Vector2(SHIFT + LEAF_LEFT.position.x + 1.0, size.y)
	behind.clip_contents = true
	behind.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spread.add_child(behind)
	for i in TABS.size():
		var mark := Bookmark.new(TABS[i][0], BOOKMARKS[i])
		mark.position.y = 84.0 + i * 68.0
		mark.pressed.connect(func() -> void: _switch(i))
		mark.mouse_entered.connect(func() -> void: _peeking = false)
		behind.add_child(mark)
		_bookmarks.append(mark)
	var hint := Label.new()
	hint.text = "Segure a folha e puxe para virar · Clique fora do livro para fechar"
	hint.position = Vector2(LEAF_LEFT.position.x, 690)
	hint.size = Vector2(LEAF_LEFT.size.x * 2.0, 24)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_override("font", UiStyle.text_font())
	hint.add_theme_font_size_override("font_size", 17)
	hint.add_theme_color_override("font_color", Color(0.85, 0.76, 0.6, 0.75))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spread.add_child(hint)
	# Na primeira vez ele abre na folha que o explica; depois, se há algo novo na página de um rival, é nela.
	var news := RivalLore.news()
	if not RivalLore.met_book():
		_pages.turn_to(BookPages.Tab.INTRO, 0)
	elif news != "":
		_pages.turn_to(BookPages.Tab.RIVALS, 0, RivalLore.ORDER.find(news))
	else:
		_pages.turn_to(TABS[0][1], 0)
	_pages.apply_layers(MIRROR_LAYER | 1)
	_sync_marks(_tab_index())


func _switch(index: int) -> void:
	if _busy or _wait_leaf(_switch.bind(index)):
		return
	var now := _tab_index()
	if index == now:
		return
	_sync_marks(index)
	_start_turn(1 if index > now else -1, TABS[index][1], 0, 0)


# O marcador da parte aberta. A folha que explica o livro vem antes de todos (-1).
func _tab_index() -> int:
	for i in TABS.size():
		if TABS[i][1] == _pages.tab:
			return i
	return -1


# A folha vizinha, [aba, folha]. O livro é um só: depois da última folha de uma parte vem a primeira da seguinte.
func _next_to(way: int) -> Array:
	if _pages.page + way >= 0 and _pages.page + way < _pages.pages():
		return [_pages.tab, _pages.page + way]
	var index := _tab_index() + way
	if index < -1 or index >= TABS.size():
		return []
	var tab: int = TABS[index][1] if index >= 0 else BookPages.Tab.INTRO
	return [tab, 0 if way > 0 else _pages.pages(tab) - 1]


# `at`: o item que já vem escolhido na folha nova (-1 = o último).
func _flip(way: int, at := 0) -> void:
	if _busy:
		return
	if _leaf == Leaf.HELD and _peeking and not _pressed and way == _way: # a ponta já está levantada
		_finish = true
		return
	if _wait_leaf(Callable()):
		return
	var goal := _next_to(way)
	if not goal.is_empty():
		_start_turn(way, goal[0], goal[1], at)


# Com a folha no ar, ela se deita antes; o que foi pedido vem em seguida. Devolve se é preciso esperar.
func _wait_leaf(then: Callable) -> bool:
	if _leaf == Leaf.DOWN:
		return false
	if not _pressed:
		_peeking = false
		if then.is_valid():
			_after = then
	return true


func _start_turn(way: int, tab: int, page: int, at: int) -> void:
	_finish = true
	_lean(way, 0.75)
	_lift_leaf(way, tab, page, at)


# A folha é puxada por cima ou por baixo (0 a 1): esse lado vai na frente.
func _lean(way: int, where: float) -> void:
	(_turn_leaf.material_override as ShaderMaterial).set_shader_parameter("skew", _skew(way, where))


static func _skew(way: int, where: float) -> float:
	return (where - 0.5) * 0.4 * way


# A folha atravessa o livro levando uma página em cada face: o que estava escrito de um lado
# e o que vai estar do outro. As páginas são fotografadas pelo espelho, e a nova nunca
# aparece na tela antes de a folha cobrir.
func _lift_leaf(way: int, tab: int, page: int, at: int) -> void:
	_leaf = Leaf.LIFTING
	_way = way
	_came_from = [_pages.tab, _pages.page, _pages.selected_here()]
	if not _peeking or _pressed:
		_sfx.play(&"comprar", 0.12)
	var before := await _photograph(0)
	_freeze(before[0], before[1])
	_pages.turn_to(tab, page, at)
	var after := await _photograph(1)
	# Virando para a frente, a folha sai da direita e pousa na esquerda; para trás, o inverso.
	var forward := way > 0
	var look := _turn_leaf.material_override as ShaderMaterial
	_print_on(look, "front", before[1] if forward else after[1])
	_print_on(look, "back", after[0] if forward else before[0])
	look.set_shader_parameter("captured", true)
	_turn = 0.0 if forward else 1.0
	_set_turn(_turn_leaf, _turn)
	_turn_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await RenderingServer.frame_post_draw
	# A folha cobre uma das páginas; é nela que a nova entra no lugar.
	_turn_picture.visible = true
	var uncovered: TextureRect = _still[1] if forward else _still[0]
	uncovered.texture = after[1] if forward else after[0]
	_leaf = Leaf.HELD


# Com a folha na mão, ela segue o mouse; na beirada, só levanta a ponta.
func _process(delta: float) -> void:
	if _leaf != Leaf.HELD:
		return
	if _finish:
		_drop_leaf(true)
	elif _dragging or _pressed or _peeking:
		var rest := 0.0 if _way > 0 else 1.0
		var goal := _reach() if _dragging else rest + PEEK * _way
		_turn = lerpf(_turn, goal, 1.0 - exp(-(20.0 if _dragging else 10.0) * delta))
		_set_turn(_turn_leaf, _turn)
	else:
		_drop_leaf(false)


# Termina de virar, ou volta para onde estava.
func _drop_leaf(through: bool) -> void:
	_leaf = Leaf.FALLING
	_finish = false
	_peeking = false
	if not through:
		_pages.turn_to(_came_from[0], _came_from[1], _came_from[2])
	var goal := 1.0 if (_way > 0) == through else 0.0
	var far := absf(goal - _turn)
	var fall := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT if far > 0.9 else Tween.EASE_OUT)
	fall.tween_method(_turner(_turn_leaf), _turn, goal, maxf(0.6 * far, 0.16))
	await fall.finished
	_thaw()
	_turn_picture.visible = false
	_turn_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	(_turn_leaf.material_override as ShaderMaterial).set_shader_parameter("captured", false)
	_leaf = Leaf.DOWN
	_pages.mark_read()
	if _after.is_valid():
		var then := _after
		_after = Callable()
		then.call()


# Onde a folha precisa estar para o ponto que a mão segura ficar debaixo do mouse.
func _reach() -> float:
	var u := _grip()
	var held := LEAF_RIGHT.position.x + LEAF_RIGHT.size.x * u * _way
	var target := _mouse.x + held - _press.x
	var low := 0.0
	var high := 1.0
	for i in 16:
		var middle := (low + high) / 2.0
		if _seen_at(middle, u) > target:
			low = middle
		else:
			high = middle
	return low


# A que distância da lombada a mão segura (0 a 1). Perto demais dela a folha não teria como acompanhar.
func _grip() -> float:
	return clampf(absf(_press.x - LEAF_RIGHT.position.x) / LEAF_RIGHT.size.x, 0.55, 1.0)


func _height() -> float:
	return clampf((_press.y - LEAF_LEFT.position.y) / LEAF_LEFT.size.y, 0.0, 1.0)


# Onde um ponto da folha aparece na tela: a mesma curva do book_leaf.gdshader, vista pela câmera.
func _seen_at(turn: float, u: float) -> float:
	var v := _height()
	var here := clampf(turn + _skew(_way, v) * (v - 0.5) * sin(turn * PI), 0.0, 1.0)
	var swing := sin(here * PI)
	var start := here * PI + swing * 0.75
	var bend := -swing * 1.5
	var at := Vector2.from_angle(start) * u * LEAF_W
	if absf(bend) > 0.001:
		var angle := start + bend * u
		at = Vector2(sin(angle) - sin(start), cos(start) - cos(angle)) * LEAF_W / bend
	var eye := 3.6 / tan(deg_to_rad(FOV / 2))
	return LEAF_RIGHT.position.x + at.x * 100.0 * eye / (eye - at.y)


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
		photo.region = Rect2((page.position + _spread.position) * dots, page.size * dots)
		pages.append(photo)
	return pages


# As fotos tomam o lugar do conteúdo, que passa a existir só para o espelho.
func _freeze(left: Texture2D, right: Texture2D) -> void:
	_pages.apply_layers(MIRROR_LAYER)
	for i in 2:
		var photo: TextureRect = _still[i]
		photo.texture = left if i == 0 else right
		photo.position = (LEAF_LEFT if i == 0 else LEAF_RIGHT).position
		photo.size = LEAF_LEFT.size
		photo.visible = true


func _thaw() -> void:
	_pages.apply_layers(MIRROR_LAYER | 1)
	for photo: TextureRect in _still:
		photo.visible = false
	_sync_marks(_tab_index())


func _sync_marks(index: int) -> void:
	for i in _bookmarks.size():
		(_bookmarks[i] as Bookmark).chosen = i == index


# ---- mouse e teclado ----


func _gui_input(event: InputEvent) -> void:
	if _busy:
		return
	if event is InputEventMouseMotion:
		_mouse = event.position - _spread.position
		if _pressed:
			_pull()
		else:
			_look()
	elif event is InputEventMouseButton:
		_mouse = event.position - _spread.position
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if event.pressed:
					_take()
				elif _pressed:
					_let_go()
			MOUSE_BUTTON_WHEEL_UP:
				if event.pressed:
					_flip(-1)
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					_flip(1)


# De que lado o mouse está na beirada de uma folha: -1, 1 ou 0.
func _edge() -> int:
	if _mouse.y < LEAF_LEFT.position.y or _mouse.y > LEAF_LEFT.end.y:
		return 0
	if _mouse.x >= LEAF_LEFT.position.x and _mouse.x < LEAF_LEFT.position.x + EDGE:
		return -1
	return 1 if _mouse.x > LEAF_RIGHT.end.x - EDGE and _mouse.x <= LEAF_RIGHT.end.x else 0


func _look() -> void:
	var edge := _edge()
	if _leaf != Leaf.DOWN:
		_peeking = _peeking and edge == _way
		return
	_pages.hover(_mouse)
	if edge != 0:
		_peeking = true
		_press = _mouse
		_raise(edge)


# Tira do lugar a folha desse lado, se houver outra depois dela.
func _raise(way: int) -> void:
	var goal := _next_to(way)
	if goal.is_empty():
		_peeking = false
		return
	_lean(way, _height())
	_lift_leaf(way, goal[0], goal[1], 0)


func _take() -> void:
	if not LEAF_LEFT.merge(LEAF_RIGHT).grow(14).has_point(_mouse):
		_close()
		return
	if _leaf != Leaf.DOWN and not (_peeking and _edge() == _way):
		return
	_pressed = true
	_press = _mouse
	if _leaf != Leaf.DOWN:
		_lean(_way, _height())


func _pull() -> void:
	if _dragging or absf(_mouse.x - _press.x) < PULL:
		return
	if _leaf == Leaf.DOWN:
		_raise(1 if _press.x > LEAF_RIGHT.position.x else -1)
	elif _leaf != Leaf.FALLING:
		_sfx.play(&"comprar", 0.12)
	_dragging = _leaf != Leaf.DOWN


func _let_go() -> void:
	_pressed = false
	if _dragging:
		_dragging = false
		_peeking = false
		var speed := -Input.get_last_mouse_velocity().x * _way
		var gone := _reach() if _way > 0 else 1.0 - _reach()
		_finish = speed > FLICK or (gone > 0.5 and speed > -FLICK)
	elif _leaf != Leaf.DOWN: # um clique na ponta levantada
		_sfx.play(&"comprar", 0.12)
		_finish = true
	elif absf(_mouse.x - _press.x) < PULL:
		_pages.click(_mouse)


# As setas escolhem na página da esquerda e viram a folha nas beiradas; Tab vai ao próximo marcador; Esc fecha.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()
		return
	for entry: Array in [["ui_left", Vector2i.LEFT], ["ui_right", Vector2i.RIGHT], ["ui_up", Vector2i.UP], ["ui_down", Vector2i.DOWN]]:
		if event.is_action_pressed(entry[0], true):
			get_viewport().set_input_as_handled()
			if _busy or _leaf != Leaf.DOWN:
				return
			var way := _pages.step(entry[1])
			if way != 0:
				_flip(way, 0 if way > 0 else -1)
			return
	if event.is_action_pressed("ui_focus_next"):
		get_viewport().set_input_as_handled()
		_switch((_tab_index() + 1) % TABS.size())
