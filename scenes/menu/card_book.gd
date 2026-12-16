class_name CardBook
extends Control

# O livro das cartas. O livro é um modelo 3D feito no Blender (tools/livro/); o que está
# escrito nas páginas é desenhado por cima, para o texto ficar nítido.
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
const LEFT_PAGE := Rect2(118, 58, 516, 604)
const RIGHT_PAGE := Rect2(646, 58, 516, 604)
const MIRROR_LAYER := 2
const LEAF_LEFT := Rect2(114, 47, 526, 626) # a área que a folha cobre, de cada lado
const LEAF_RIGHT := Rect2(640, 47, 526, 626)
const PER_PAGE := 6
const EFFECTS_PER_PAGE := 4
const CARD_SCALE := 0.5
const HOVER_SCALE := 1.16

var _sfx: Sfx
var _faces := CardFaces.new()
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
var _notes := Control.new() # o que é desenhado nas páginas: textos e encaixes
var _content := Control.new()
var _turning := false
var _frozen := false # durante a virada, as páginas são fotos para a folha levar
var _still: Array = [] # as fotos das páginas, no lugar do conteúdo vivo
var _mirror: SubViewport # vê o que está escrito nas páginas, sem a tela mostrar
var _effects_tab := false
var _page := 0
var _cards: Array = [] # todas as cartas do jogo
var _effects: Array = [] # {effect, known, names}
var _shown: Array = [] # {card, view, rect} das cartas na página
var _hovered := -1
var _busy := true
var _tabs: Array = []
var _arrows: Array = []


func _init(sfx: Sfx) -> void:
	_sfx = sfx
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
	_mirror = SubViewport.new()
	_mirror.size = Vector2i(1280, 720)
	_mirror.world_2d = get_viewport().world_2d # o mesmo mundo da tela
	_mirror.transparent_bg = true
	_mirror.disable_3d = true
	_mirror.gui_disable_input = true
	_mirror.canvas_cull_mask = MIRROR_LAYER
	_mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_mirror)
	add_child(_faces)
	_gather()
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


# Junta as cartas e, delas, as habilidades. Uma habilidade se revela com a primeira carta vista que a tem.
func _gather() -> void:
	# Quem já tem uma run salva não começa com o livro em branco.
	for card in RunState.deck:
		if RunState.has_run():
			Collection.see(card.id)
	_cards = Collection.all_cards()
	var found := {}
	for card: CardData in _cards:
		for effect: Effect in card.effects:
			var key: String = effect.get_script().resource_path
			if not found.has(key):
				found[key] = {"effect": effect, "known": false, "names": PackedStringArray()}
				_effects.append(found[key])
			if Collection.has(card.id):
				found[key]["known"] = true
				var title := Idioma.t(card.title)
				if not found[key]["names"].has(title):
					found[key]["names"].append(title)


# ---- o modelo 3D ----


# Uma vista 3D transparente sobre a tela, com a câmera de cima e a luz da mesa.
func _stage() -> Array:
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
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
	sun.light_energy = 0.6
	sun.light_color = Color(1.0, 0.91, 0.78)
	sun.shadow_enabled = Quality.level != Quality.LOW
	view.add_child(sun)
	var world := WorldEnvironment.new()
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color(0.32, 0.24, 0.16) # é o que o latão reflete
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color(0.9, 0.82, 0.72)
	air.ambient_light_energy = 0.4
	air.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	world.environment = air
	view.add_child(world)
	return [view, picture]


func _build_model() -> void:
	var view: SubViewport = _stage()[0]
	view.add_child(_model)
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
	var dark := StandardMaterial3D.new()
	dark.albedo_texture = blot
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(COVER_W * 1.5, 9.4)
	_shadow.mesh = floor_mesh
	_shadow.material_override = dark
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


# Entra por baixo, se mostra de lado, endireita e abre.
func _open() -> void:
	var start := Vector3(-0.9, 1.1, 0.35)
	_model.scale = Vector3.ONE * FAR
	_model.position = _centered(start) * FAR + Vector3(-1.5, 0, 9.0)
	_model.rotation = start
	_shadow.scale.x = 0.75
	var enter := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	enter.tween_property(_shade, "color:a", 0.74, 0.3)
	enter.tween_property(_model, "position", _centered(POSE) * FAR, 0.5)
	enter.tween_property(_model, "rotation", POSE, 0.5)
	_sfx.play(&"passar", 0.0)
	await enter.finished
	_sfx.play(&"tapa", 0.0)
	await get_tree().create_timer(0.2).timeout
	var level := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	level.tween_property(_model, "position", _centered(Vector3.ZERO), 0.3)
	level.tween_property(_model, "scale", Vector3.ONE, 0.3)
	level.tween_property(_model, "rotation", Vector3.ZERO, 0.3)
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
	_sfx.play(&"comprar", 0.0)
	get_tree().create_timer(0.3).timeout.connect(_sfx.play.bind(&"comprar", 0.15))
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
	_busy = false


func _turner(leaf: MeshInstance3D) -> Callable:
	return func(value: float) -> void: _set_turn(leaf, value)


func _close() -> void:
	if _busy or _turning:
		return
	_busy = true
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
	_sfx.play(&"comprar", 0.0)
	await swing.finished
	_sfx.play(&"tapa", 0.1)
	var away := Vector3(-0.8, -0.7, -0.3)
	var leave := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	leave.tween_property(_model, "position", _centered(away) * FAR + Vector3(0, 0, 9.5), 0.5)
	leave.tween_property(_model, "scale", Vector3.ONE * FAR, 0.5)
	leave.tween_property(_model, "rotation", away, 0.5)
	leave.tween_property(_shade, "color:a", 0.0, 0.5)
	await leave.finished
	closed.emit()


# ---- as páginas ----


func _build_spread() -> void:
	_spread.size = size
	_spread.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spread.modulate.a = 0.0
	_spread.visible = false
	_spread.visibility_layer = MIRROR_LAYER | 1 # o espelho só alcança o que está dentro dela
	add_child(_spread)
	_notes.size = size
	_notes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notes.draw.connect(_draw_pages)
	_spread.add_child(_notes)
	_content.size = size
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spread.add_child(_content)
	for entry in [["Cartas", 150.0, false], ["Efeitos", 304.0, true]]:
		var tab := PaperButton.new(entry[0], UiStyle.PAPER, UiStyle.INK, 20)
		tab.position = Vector2(entry[1], 10)
		tab.size = Vector2(144, 40)
		var effects: bool = entry[2]
		tab.pressed.connect(func() -> void: _switch(effects))
		_spread.add_child(tab)
		_tabs.append(tab)
	var close := PaperButton.new("Fechar", Color("c08a3c"), UiStyle.INK, 20)
	close.position = Vector2(990, 10)
	close.size = Vector2(160, 40)
	close.pressed.connect(_close)
	_spread.add_child(close)
	for way in [-1, 1]:
		var arrow := PaperButton.new("<" if way < 0 else ">", UiStyle.PAPER, UiStyle.INK, 26)
		arrow.position = Vector2(132 if way < 0 else 1090, 604)
		arrow.size = Vector2(58, 44)
		var step: int = way
		arrow.pressed.connect(func() -> void: _flip(step))
		_spread.add_child(arrow)
		_arrows.append(arrow)
	_fill()


func _spreads() -> int:
	var count := _effects.size() if _effects_tab else _cards.size()
	var per := (EFFECTS_PER_PAGE if _effects_tab else PER_PAGE) * 2
	return maxi(ceili(count / float(per)), 1)


func _switch(effects: bool) -> void:
	if _busy or effects == _effects_tab or _turning:
		return
	_turn(1 if effects else -1, func() -> void:
		_effects_tab = effects
		_page = 0)


func _flip(way: int) -> void:
	if _busy or _turning or _page + way < 0 or _page + way >= _spreads():
		return
	_turn(way, func() -> void: _page += way)


# A folha atravessa o livro levando uma página em cada face: o que estava escrito de um lado
# e o que vai estar do outro. As páginas são fotografadas pelo espelho, e a nova nunca
# aparece na tela antes de a folha cobrir.
func _turn(way: int, change: Callable) -> void:
	_turning = true
	_sfx.play(&"comprar", 0.12)
	var before := await _photograph()
	_freeze(before[0], before[1])
	change.call()
	_fill()
	var after := await _photograph()
	# Virando para a frente, a folha sai da direita e pousa na esquerda; para trás, o inverso.
	var forward := way > 0
	var look := _turn_leaf.material_override as ShaderMaterial
	look.set_shader_parameter("front", ImageTexture.create_from_image(before[1] if forward else after[1]))
	look.set_shader_parameter("back", ImageTexture.create_from_image(after[0] if forward else before[0]))
	look.set_shader_parameter("captured", true)
	var from := 0.0 if forward else 1.0
	_set_turn(_turn_leaf, from)
	_turn_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await RenderingServer.frame_post_draw
	# A folha cobre uma das páginas; é nela que a nova entra no lugar.
	_turn_picture.visible = true
	var uncovered: TextureRect = _still[1] if forward else _still[0]
	uncovered.texture = ImageTexture.create_from_image(after[1] if forward else after[0])
	var swing := create_tween()
	swing.tween_method(_turner(_turn_leaf), from, 1.0 - from, 0.6).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	await swing.finished
	_thaw()
	_turn_picture.visible = false
	_turn_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	look.set_shader_parameter("captured", false)
	_turning = false


# O que está escrito nas duas páginas agora, sem o papel: [esquerda, direita].
func _photograph() -> Array:
	_mirror.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	# Dois quadros: as cartas novas precisam de um para ficar prontas.
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var shot := _mirror.get_texture().get_image()
	_mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var pages: Array = []
	for page in [LEAF_LEFT, LEAF_RIGHT]:
		pages.append(shot.get_region(Rect2i(page.position, page.size)))
	return pages


# As fotos tomam o lugar do conteúdo, que passa a existir só para o espelho.
func _freeze(left: Image, right: Image) -> void:
	_frozen = true
	_apply_layers()
	for i in 2:
		var photo: TextureRect = _still[i]
		photo.texture = ImageTexture.create_from_image(left if i == 0 else right)
		photo.position = (LEAF_LEFT if i == 0 else LEAF_RIGHT).position
		photo.size = LEAF_LEFT.size
		photo.visible = true
	_sync_arrows()


func _thaw() -> void:
	_frozen = false
	_apply_layers()
	for photo: TextureRect in _still:
		photo.visible = false
	_sync_arrows()


func _sync_arrows() -> void:
	(_arrows[0] as PaperButton).visible = _page > 0 and not _frozen
	(_arrows[1] as PaperButton).visible = _page < _spreads() - 1 and not _frozen


# Põe nas páginas o que pertence à aba e à folha atual.
func _fill() -> void:
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_shown.clear()
	_hovered = -1
	if not _effects_tab:
		var first := _page * PER_PAGE * 2
		for i in mini(PER_PAGE * 2, _cards.size() - first):
			var card: CardData = _cards[first + i]
			var page := LEFT_PAGE if i < PER_PAGE else RIGHT_PAGE
			var slot := i % PER_PAGE
			var center := page.position + Vector2(92 + (slot % 3) * 166, 126 + (slot / 3) * 224)
			var known := Collection.has(card.id)
			var view := CardSprite.new(_faces.texture(card if known else null))
			view.scale = Vector2.ONE * CARD_SCALE
			view.position = center - CardFace.SIZE / 2
			if not known:
				view.modulate = Color(0.42, 0.36, 0.3)
			elif card.id == &"tesouro":
				view.set_gold(1.0)
			_content.add_child(view)
			_shown.append({"card": card, "view": view, "known": known, "rect": Rect2(center - CardFace.SIZE * CARD_SCALE / 2, CardFace.SIZE * CARD_SCALE)})
	for i in 2:
		(_tabs[i] as PaperButton).modulate = Color.WHITE if (i == 1) == _effects_tab else Color(0.7, 0.65, 0.58)
	_sync_arrows()
	_apply_layers()
	_notes.queue_redraw()


# Na tela e no espelho; durante a virada, só no espelho.
func _apply_layers() -> void:
	var layers := MIRROR_LAYER if _frozen else MIRROR_LAYER | 1
	_notes.visibility_layer = layers
	_content.visibility_layer = layers
	for view in _content.get_children():
		view.visibility_layer = layers
		for part in view.get_children():
			if part is CanvasItem:
				part.visibility_layer = layers


func _draw_pages() -> void:
	_draw_pockets()
	if _effects_tab:
		_draw_effects()
	else:
		_draw_card_notes()
	var number := "%d / %d" % [_page + 1, _spreads()]
	_notes.draw_string(UiStyle.typed_font(), Vector2(RIGHT_PAGE.position.x, 646), number, HORIZONTAL_ALIGNMENT_CENTER, RIGHT_PAGE.size.x, 16, Color(UiStyle.INK, 0.6))


# Cada carta repousa num encaixe fundo no papel: sombra por dentro em cima e à esquerda,
# luz na beirada de baixo e da direita, como uma prensa em relevo.
func _draw_pockets() -> void:
	var holes: Array = []
	if _effects_tab:
		var first := _page * EFFECTS_PER_PAGE * 2
		for i in mini(EFFECTS_PER_PAGE * 2, _effects.size() - first):
			var page := LEFT_PAGE if i < EFFECTS_PER_PAGE else RIGHT_PAGE
			holes.append(Rect2(page.position + Vector2(16, 18 + (i % EFFECTS_PER_PAGE) * 130), Vector2(page.size.x - 32, 118)))
	for hole: Rect2 in holes:
		_notes.draw_rect(hole, Color(0.32, 0.18, 0.06, 0.16))
		for ring in 5:
			var fade := 1.0 - ring / 5.0
			var inset := hole.grow(-float(ring))
			_notes.draw_line(inset.position, Vector2(inset.end.x, inset.position.y), Color(0.12, 0.06, 0.02, 0.34 * fade), 1.5)
			_notes.draw_line(inset.position, Vector2(inset.position.x, inset.end.y), Color(0.12, 0.06, 0.02, 0.26 * fade), 1.5)
		_notes.draw_line(Vector2(hole.position.x, hole.end.y + 1.5), hole.end + Vector2(1.5, 1.5), Color(1.0, 0.95, 0.78, 0.55), 2.0)
		_notes.draw_line(Vector2(hole.end.x + 1.5, hole.position.y), hole.end + Vector2(1.5, 1.5), Color(1.0, 0.95, 0.78, 0.55), 2.0)
		_notes.draw_rect(hole, Color(0.2, 0.1, 0.03, 0.45), false, 1.0)


func _draw_card_notes() -> void:
	var title := UiStyle.title_font(0.7)
	var text := UiStyle.text_font()
	if _hovered < 0:
		var seen := _cards.filter(func(card: CardData) -> bool: return Collection.has(card.id)).size()
		var count := Idioma.t("%d de %d descobertas") % [seen, _cards.size()]
		_notes.draw_string(title, Vector2(LEFT_PAGE.position.x, 612), count, HORIZONTAL_ALIGNMENT_CENTER, LEFT_PAGE.size.x, 24, UiStyle.INK)
		return
	var entry: Dictionary = _shown[_hovered]
	var card: CardData = entry["card"]
	var name := Idioma.t(card.title) if entry["known"] else "???"
	_notes.draw_string(title, Vector2(200, 578), name, HORIZONTAL_ALIGNMENT_LEFT, 420, 24, UiStyle.INK)
	var about := Idioma.t("Ainda não descoberta.")
	if entry["known"]:
		about = Idioma.t("Sem habilidade: só força e vida.")
		if not card.effects.is_empty():
			var parts := PackedStringArray()
			for effect: Effect in card.effects:
				parts.append(effect.explain())
			about = " ".join(parts)
	var side := Vector2(200, 600) # entre a seta da esquerda e a da direita
	_notes.draw_multiline_string(text, side, about, HORIZONTAL_ALIGNMENT_LEFT, 420, Idioma.fit_lines(text, about, 420, 17, 3), 3, UiStyle.INK)
	if entry["known"] and not card.is_special():
		var stats := Idioma.t("Ataque %d · Vida %d · Velas %d") % [card.atk, card.hp, card.cost]
		_notes.draw_string(UiStyle.typed_font(), Vector2(670, 598), stats, HORIZONTAL_ALIGNMENT_LEFT, 400, 18, UiStyle.INK)


func _draw_effects() -> void:
	var title := UiStyle.title_font(0.7)
	var text := UiStyle.text_font()
	var first := _page * EFFECTS_PER_PAGE * 2
	for i in mini(EFFECTS_PER_PAGE * 2, _effects.size() - first):
		var entry: Dictionary = _effects[first + i]
		var page := LEFT_PAGE if i < EFFECTS_PER_PAGE else RIGHT_PAGE
		var at := page.position + Vector2(30, 44 + (i % EFFECTS_PER_PAGE) * 130)
		var wide := page.size.x - 60
		var name := "???"
		var about := Idioma.t("Ainda não descoberta.")
		if entry["known"]:
			var parts: PackedStringArray = (entry["effect"] as Effect).explain().split(": ", true, 1)
			name = parts[0]
			about = parts[1] if parts.size() > 1 else ""
			if about.length() > 0:
				about = about[0].to_upper() + about.substr(1)
		_notes.draw_string(title, at, name, HORIZONTAL_ALIGNMENT_LEFT, wide, 25, UiStyle.INK if entry["known"] else Color(UiStyle.INK, 0.45))
		_notes.draw_multiline_string(text, at + Vector2(0, 24), about, HORIZONTAL_ALIGNMENT_LEFT, wide, Idioma.fit_lines(text, about, wide, 17, 3), 3, Color(UiStyle.INK, 1.0 if entry["known"] else 0.45))
		if entry["known"]:
			var names := ", ".join(entry["names"])
			_notes.draw_string(UiStyle.typed_font(), at + Vector2(0, 88), names, HORIZONTAL_ALIGNMENT_LEFT, wide, Idioma.fit(UiStyle.typed_font(), names, wide, 14), UiStyle.WAX)
		_notes.draw_line(at + Vector2(0, 100), at + Vector2(wide, 100), Color(UiStyle.INK, 0.2), 1.0)


# ---- mouse e teclado ----


func _gui_input(event: InputEvent) -> void:
	if _busy or _turning or not event is InputEventMouseMotion:
		return
	var over := -1
	for i in _shown.size():
		if (_shown[i]["rect"] as Rect2).has_point(event.position):
			over = i
	if over != _hovered:
		if _hovered >= 0 and _hovered < _shown.size():
			_rest(_shown[_hovered])
		_hovered = over
		if over >= 0:
			var view: CardSprite = _shown[over]["view"]
			view.create_tween().tween_property(view, "scale", Vector2.ONE * CARD_SCALE * HOVER_SCALE, 0.12)
			view.lift = 0.45
			view.z_index = 1
			_sfx.play(&"passar", 0.15)
		_notes.queue_redraw()
	if over >= 0:
		# A carta se inclina na direção do mouse.
		var rect: Rect2 = _shown[over]["rect"]
		var offset: Vector2 = (event.position - rect.get_center()) / rect.size
		(_shown[over]["view"] as CardSprite).look = Vector2(offset.y, -offset.x) * 0.7


func _rest(entry: Dictionary) -> void:
	var view: CardSprite = entry["view"]
	view.create_tween().tween_property(view, "scale", Vector2.ONE * CARD_SCALE, 0.12)
	view.lift = 0.0
	view.look = Vector2.ZERO
	view.z_index = 0


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()
	elif event.is_action_pressed("ui_left"):
		get_viewport().set_input_as_handled()
		_flip(-1)
	elif event.is_action_pressed("ui_right"):
		get_viewport().set_input_as_handled()
		_flip(1)
