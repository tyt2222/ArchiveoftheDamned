class_name TableCorner
extends Control

# Cartas na mesa do menu para escolher com o mouse ou com as setas: as da loja (AshShop), num canto até onde a câmera
# desliza, e as dos níveis (LevelCards), que saem do baralho ali mesmo. Aqui fica o que as duas têm em comum.
# Tudo é montado aos poucos (`_steps`) enquanto o jogador ainda está no menu, para abrir na hora do clique.
const FACING := 0.45 # quanto uma carta se inclina para ficar de frente para a câmera
const SPEED := 9.0
const FADED := 0.35 # o que resta da sombra da peça erguida
const LIT_CARD := 2 # camada de luz: a lâmpada do canto só clareia as cartas, nunca a madeira
const ROW := -4.3
const STEP := 3.3
const ROOM := 8.0 # quantas cartas do tamanho normal cabem na fileira; com menos, elas crescem
const BIGGEST := 1.5
const CLOSE := Vector3(0.0, 5.2, 4.3) # onde a escolhida fica, perto da câmera
const GROWN := 1.62

var chosen := -1 # nada, até o jogador escolher
var _sfx: Sfx
var _table: MenuTable
var _way: int
var _root := Node3D.new()
var _things: Array = [] # {"node", "stain", "shade", "home": Transform3D, "goal": Transform3D}
var _hovered := -1
var _hud := Control.new() # os botões e as letras, por cima da mesa
var _there := false # já dá para escolher
var _leaving := false
var _main: PaperButton # o que se faz com a carta escolhida; pode não haver
var _lamp := OmniLight3D.new() # uma luz quente perto da câmera, para ler a carta erguida
var _touch := &"virar" # o som de escolher
var _back := PaperButton.new("Voltar")
var _steps: Array[Callable] = [] # o que falta montar, um por quadro


func _init(sfx: Sfx, table: MenuTable, way: int, main: PaperButton) -> void:
	_sfx = sfx
	_table = table
	_way = way
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_hud.size = size
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.modulate.a = 0.0
	add_child(_hud)
	_root.position.x = way * MenuTable.CORNER
	_root.visible = false
	visible = false
	_table.add_child(_root)
	_lamp.position = CLOSE + Vector3(-1.0, 4.5, 2.5)
	_lamp.light_color = Color(1.0, 0.86, 0.68)
	_lamp.light_energy = 3.0
	_lamp.omni_range = 8.0
	_lamp.light_cull_mask = LIT_CARD
	_root.add_child(_lamp)
	_main = main
	if _main != null:
		_add_button(_main, Rect2(418, 636, 214, 48))
	_add_button(_back, Rect2(648, 636, 214, 48))
	_back.pressed.connect(leave)


func open() -> void:
	while not _steps.is_empty(): # o jogador foi mais rápido que a montagem
		_steps.pop_front().call()
	chosen = -1
	_hovered = -1
	_leaving = false
	visible = true
	_root.visible = true
	_chose()
	_opening()
	_hud.queue_redraw()
	_sfx.play(&"pegar")
	await _travel(true)
	_there = true
	create_tween().tween_property(_hud, "modulate:a", 1.0, 0.25)


# De volta à folha do menu.
func leave() -> void:
	if _leaving or not _there:
		return
	_leaving = true
	_sfx.play(&"pegar")
	create_tween().tween_property(_hud, "modulate:a", 0.0, 0.15)
	await _travel(false)
	_there = false
	visible = false
	_root.visible = false
	_left()


func _exit_tree() -> void:
	if is_instance_valid(_root):
		_root.queue_free()


# ---- o que cada canto define ----


func _opening() -> void:
	pass


# A ida (ou a volta) até as cartas.
func _travel(there: bool) -> void:
	await _table.visit(_way if there else 0)


func _left() -> void:
	pass


func _chose() -> void:
	_main.visible = chosen >= 0
	_back.position.x = 648.0 if chosen >= 0 else 533.0 # sozinho, fica no meio
	if chosen >= 0:
		_main.grab_focus()


# Para onde a escolhida se ergue.
func _raised(_thing: Dictionary) -> Transform3D:
	return facing(CLOSE, GROWN)


# ---- as peças ----


# A carta de número `index` numa fileira de `count`, um pouco em leque.
func _put_in_row(face: CardFace, index: int, count: int) -> void:
	var grown := clampf(ROOM / count, 1.0, BIGGEST)
	var aside := index - (count - 1) / 2.0
	var turn := -aside * 0.035 + 0.03 * sin((index + 1) * 2.3)
	var home := lying(Vector3(aside * STEP * grown, 0.06, ROW - (grown - 1.0) * 1.6 + aside * aside * 0.07), turn, grown)
	_put(_card(face, 2.0), MenuTable.blot(home.origin, MenuTable.CARD * 1.3 * grown, turn), home)


# `stain`: a sombra embaixo dela, que some quando a peça se ergue; null = não há.
func _put(node: Node3D, stain: MeshInstance3D, home: Transform3D) -> void:
	_root.add_child(node)
	if stain != null:
		_root.add_child(stain)
	node.transform = home
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		mesh.layers |= LIT_CARD
	_things.append({"node": node, "stain": stain, "shade": (stain.material_override as StandardMaterial3D).albedo_color.a if stain != null else 0.0, "home": home, "goal": home})


# O último passo: desenha o canto uma vez numa imagem mínima, para as texturas e os shaders já estarem na placa de vídeo.
func _rehearse() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(64, 36)
	view.world_3d = _table.get_world_3d()
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var eye := Camera3D.new()
	eye.fov = _table.camera.fov + 10.0
	eye.environment = _table.camera.environment
	eye.transform = _table.camera.global_transform.translated(Vector3(_way * MenuTable.CORNER, 0, 0))
	view.add_child(eye)
	add_child(view)
	_root.visible = true
	_table.light_corner(_way, true)
	await RenderingServer.frame_post_draw
	view.queue_free()
	if not visible: # o jogador pode ter clicado neste meio-tempo
		_root.visible = false
		_table.light_corner(_way, false)


static func lying(spot: Vector3, turn := 0.0, grown := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * grown), spot)


static func facing(spot: Vector3, grown := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, FACING).scaled(Vector3.ONE * grown), spot)


# Uma carta de verdade, com frente e verso.
func _card(face: CardFace, sharp: float) -> Node3D:
	var card := Node3D.new()
	for side in 2:
		var plane := PlaneMesh.new()
		plane.size = MenuTable.CARD
		var look := StandardMaterial3D.new()
		look.albedo_texture = _picture(face if side == 0 else CardFace.new(), CardFace.SIZE, sharp)
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		look.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		look.roughness = 0.95
		look.metallic_specular = 0.15
		var mesh := MeshInstance3D.new()
		mesh.mesh = plane
		mesh.material_override = look
		mesh.position.y = 0.01 if side == 0 else -0.01
		mesh.rotation.z = PI * side
		card.add_child(mesh)
	return card


# Um desenho numa imagem. Quando ele muda, refresh() o refaz.
func _picture(drawing: Control, area: Vector2, sharp: float) -> Texture2D:
	var view := SubViewport.new()
	view.size = Vector2i(area * sharp)
	view.size_2d_override = Vector2i(area)
	view.size_2d_override_stretch = true
	view.transparent_bg = true
	view.disable_3d = true
	view.gui_disable_input = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	view.add_child(drawing)
	add_child(view)
	return view.get_texture()


static func refresh(drawing: Control) -> void:
	drawing.queue_redraw()
	(drawing.get_parent() as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE


func _process(delta: float) -> void:
	if not visible:
		if not _steps.is_empty():
			_steps.pop_front().call()
		return
	var near := 1.0 - exp(-delta * SPEED)
	for i in _things.size():
		var thing: Dictionary = _things[i]
		var goal: Transform3D = thing["goal"]
		var shade: float = thing["shade"]
		if i == chosen and _there:
			goal = _raised(thing)
			shade *= FADED
		elif i == _hovered:
			goal = goal.translated(Vector3(0, 0.5, 0))
		thing["node"].transform = (thing["node"].transform as Transform3D).interpolate_with(goal, near)
		if thing["stain"] == null:
			continue
		var look := (thing["stain"] as MeshInstance3D).material_override as StandardMaterial3D
		look.albedo_color.a = lerpf(look.albedo_color.a, shade, near)


# Onde uma peça pousada aparece na tela.
func _area(thing: Dictionary) -> Rect2:
	return _table.screen_box(_root.transform * (thing["home"] as Transform3D), MenuTable.CARD / 2)


func _thing_at(at: Vector2) -> int:
	for i in _things.size():
		if _area(_things[i]).has_point(at):
			return i
	return -1


func _gui_input(event: InputEvent) -> void:
	if not _there or _leaving or not event is InputEventMouse:
		return
	var over := _thing_at(event.position)
	if over != _hovered:
		_hovered = over
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if over >= 0 else CURSOR_ARROW
		if over >= 0:
			_sfx.play(&"passar", 0.15)
		_hud.queue_redraw()
	if over >= 0 and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		choose(over)


func choose(index: int) -> void:
	if index == chosen:
		return
	chosen = index
	if index >= 0:
		_sfx.play(_touch, 0.1)
	_chose()
	_hud.queue_redraw()


# As setas andam para a peça mais perto naquela direção; Esc volta.
func _input(event: InputEvent) -> void:
	if not visible or _leaving:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		leave()
		return
	for way: Array in [["ui_left", Vector2.LEFT], ["ui_right", Vector2.RIGHT], ["ui_up", Vector2.UP], ["ui_down", Vector2.DOWN]]:
		if event.is_action_pressed(way[0]):
			get_viewport().set_input_as_handled()
			if _there:
				_step(way[1])
			return


func _step(way: Vector2) -> void:
	if chosen < 0: # a primeira seta pega a primeira peça
		choose(0)
		return
	var from := _area(_things[chosen]).get_center()
	var best := -1
	var least := INF
	for i in _things.size():
		var to := _area(_things[i]).get_center() - from
		var ahead := to.dot(way)
		if i == chosen or ahead < 8.0:
			continue
		var cost := ahead + absf(to.dot(way.orthogonal())) * 2.5
		if cost < least:
			least = cost
			best = i
	if best >= 0:
		choose(best)


# ---- por cima da mesa ----


func _add_button(button: PaperButton, area: Rect2) -> void:
	button.focus_mode = Control.FOCUS_ALL
	button.position = area.position
	button.size = area.size
	_hud.add_child(button)


# Letras a giz, legíveis direto sobre a madeira.
func _chalk(text: String, y: float, font_size: int, tone := UiStyle.CHALK) -> void:
	var font := UiStyle.title_font(0.7)
	var shown := Idioma.t(text)
	var fitted := Idioma.fit(font, shown, 1100, font_size)
	_hud.draw_string_outline(font, Vector2(90, y), shown, HORIZONTAL_ALIGNMENT_CENTER, 1100, fitted, 6, Color("140c07"))
	_hud.draw_string(font, Vector2(90, y), shown, HORIZONTAL_ALIGNMENT_CENTER, 1100, fitted, tone)
