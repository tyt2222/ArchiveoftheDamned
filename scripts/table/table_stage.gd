class_name TableStage
extends Node3D

# Cena raiz do duelo: a mesa é um plano 3D visto por uma câmera ortográfica, e o jogo de sempre (cartas, gavetas,
# mãos, interface) roda dentro de um SubViewport que serve de textura desse plano. Com a câmera de cima e no
# tamanho certo, a imagem é a mesma de antes. O ângulo da câmera, o que fica deitado na mesa e o que fica de pé
# passam a ser decisões de uma cena 3D.
const BASE := Vector2(1280.0, 720.0)
# A câmera é a de uma pessoa sentada à mesa: os olhos ficam acima da borda de perto (a mesa vai de -640 a 640 em x
# e de -360 a 360 em z, com o jogador do lado de z positivo) e olham para um ponto do tampo. SEATED := false volta
# à vista de cima, sem perspectiva.
const SEATED := false
const EYE := Vector3(0.0, 700.0, 560.0)
const LOOK_AT := Vector3(0.0, 0.0, -116.0)
const FOV := 55.0
const ROUTES := {
	"res://scenes/battle/battle.tscn": "res://scenes/battle/table_stage.tscn",
	"res://scenes/tutorial/tutorial.tscn": "res://scenes/tutorial/table_stage.tscn",
}
const ENABLED := true

@export var inner: PackedScene

var game := SubViewport.new()
var camera := Camera3D.new()
var duel_node: Node
var _floor: ShaderMaterial
var _wood := SubViewport.new() # a madeira que continua além da área de jogo
var _wood_picture := TextureRect.new()
var screen_ui := Control.new() # a interface que fica na tela, por cima da mesa 3D


# Quem não é da mesa (botões, nomes, falas) vira filho daqui e fica sempre de frente, sem perspectiva.
func _build_screen_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	screen_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(screen_ui)


func to_screen(node: Node) -> void:
	if node != null and is_instance_valid(node):
		node.reparent(screen_ui, false)


# A sala em volta da mesa: duas luzes suaves e um fundo preto atrás da borda de longe, de onde os braços dos rivais saem.
func _build_room() -> void:
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-55.0, -20.0, 0.0)
	key.light_energy = 0.7
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20.0, 160.0, 0.0)
	fill.light_energy = 0.35
	add_child(fill)
	var wall := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(8000.0, 2400.0)
	wall.mesh = quad
	wall.position = Vector3(0.0, 1000.0, -BASE.y * 0.5 - 20.0)
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color.BLACK
	black.cull_mode = BaseMaterial3D.CULL_DISABLED
	wall.material_override = black
	add_child(wall)


# O caminho da cena que deve ser aberta no lugar de "path" (o duelo passa pela mesa 3D).
static func route(path: String) -> String:
	if ENABLED and ROUTES.has(path) and DisplayServer.get_name() != "headless":
		return ROUTES[path]
	return path


func duel() -> Node:
	return duel_node


func _ready() -> void:
	game.disable_3d = true
	game.size_2d_override = Vector2i(BASE)
	game.size_2d_override_stretch = true
	game.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(game)
	duel_node = inner.instantiate()
	game.add_child(duel_node)
	var table := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = BASE
	table.mesh = quad
	table.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	var material := ShaderMaterial.new()
	material.shader = load("res://scripts/table/table_stage.gdshader")
	material.set_shader_parameter("tex", game.get_texture())
	table.material_override = material
	if not SEATED:
		material.set_shader_parameter("fade", 0.0001) # de cima a imagem do jogo vai até a borda, sem esmaecer
	add_child(table)
	_build_floor()
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE if SEATED else Camera3D.PROJECTION_ORTHOGONAL
	camera.fov = FOV
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.near = 1.0
	camera.far = 4000.0
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color.BLACK
	if SEATED: # a luz de ambiente e o reflexo dos metais que a mão tinha na imagem própria
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		environment.ambient_light_color = Color(0.5, 0.46, 0.42)
		environment.ambient_light_energy = 0.7
	camera.environment = environment
	add_child(camera)
	camera.make_current()
	if SEATED:
		_build_screen_ui()
		_build_room()
	get_window().size_changed.connect(_fit)
	add_to_group(Quality.GROUP)
	_fit()


func _exit_tree() -> void:
	if get_window().size_changed.is_connected(_fit):
		get_window().size_changed.disconnect(_fit)


func fit_quality() -> void:
	_fit()


# Um pixel da textura cai num pixel da tela: a imagem fica nítida como se o jogo fosse desenhado direto.
func _fit() -> void:
	var window := Vector2(get_window().size)
	var pixels := minf(window.x / BASE.x, window.y / BASE.y) # pixels da tela por unidade da mesa
	var drawn := minf(pixels, 1.0) if Quality.level == Quality.LOW else pixels # no nível baixo, nunca mais que 1280x720
	game.size = Vector2i(roundi(BASE.x * drawn), roundi(BASE.y * drawn))
	# A madeira de fora só aparece quando a janela não tem a proporção da mesa.
	var spare := (window - BASE * pixels).abs()
	_wood.render_target_update_mode = SubViewport.UPDATE_ALWAYS if SEATED or maxf(spare.x, spare.y) > 1.0 else SubViewport.UPDATE_DISABLED
	if SEATED:
		game.size = Vector2i(BASE * maxf(pixels, 1.5)) # a imagem é reprojetada: um pouco mais de pixels deixa o texto limpo
		camera.position = EYE
		camera.look_at(LOOK_AT)
		return
	camera.size = window.y / pixels
	camera.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	camera.position = Vector3(0.0, 1500.0, 0.0)


# A mesa continua além da área de jogo, até sumir no escuro da sala. A madeira (e a cor dela) é a do duelo.
func _build_floor() -> void:
	_wood.size = Vector2i(1280, 720)
	_wood.disable_3d = true
	_wood.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_wood_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_wood_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_wood_picture.size = Vector2(1280.0, 720.0)
	_wood.add_child(_wood_picture)
	add_child(_wood)
	var plane := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(3600.0, 2200.0)
	plane.mesh = quad
	plane.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_floor = ShaderMaterial.new()
	_floor.shader = load("res://scripts/table/table_floor.gdshader")
	_floor.set_shader_parameter("wood", _wood.get_texture())
	plane.material_override = _floor
	plane.position.y = -0.5
	add_child(plane)


# Acompanha a madeira e a cor da mesa do duelo, que mudam por inimigo e por terreno.
func _follow_wood() -> void:
	var picture = duel_node.get("_table")
	if picture == null:
		return
	_wood_picture.texture = picture.texture
	_wood_picture.material = picture.material


# O menu de ajustes é um autoload; é buscado pelo nome porque esta classe já existe quando ele é criado.
func _settings_open() -> bool:
	var menu := get_node_or_null("/root/Settings")
	return menu != null and menu.is_open()


func _input(event: InputEvent) -> void:
	if _settings_open():
		return
	if event is InputEventMouse:
		if get_viewport().gui_get_hovered_control() != null:
			return # o selo, o véu da transição: o que está por cima da mesa fica com o mouse
		var copy: InputEventMouse = event.duplicate()
		var at := to_table(event.position)
		copy.position = at
		copy.global_position = at
		game.push_input(copy, true)
	else:
		game.push_input(event, false)
	if game.is_input_handled():
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	_follow_wood()
	# O cursor muda conforme o que está sob ele, como na tela de sempre (a mesa está em outro viewport).
	if _settings_open() or get_viewport().gui_get_hovered_control() != null:
		return
	var under := game.gui_get_hovered_control()
	if under != null:
		Input.set_default_cursor_shape(int(under.get_cursor_shape(under.get_local_mouse_position())) as Input.CursorShape)
	else:
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)


# O ponto da tela (em coordenadas de 1280x720) e o ponto da mesa que está ali, lançando um raio da câmera até o plano.
func to_table(screen: Vector2) -> Vector2:
	var origin := camera.project_ray_origin(screen)
	var direction := camera.project_ray_normal(screen)
	if absf(direction.y) < 0.0001:
		return screen
	var hit := origin + direction * (-origin.y / direction.y)
	return Vector2(hit.x, hit.z) + BASE * 0.5
