class_name Gem
extends ColorRect

# Uma pedra preciosa na mesa. Por enquanto é só um enfeite que o jogador guarda
# e arrasta para onde quiser. A pedra é 3D; o shader 2D desenha só a sombra e o reflexo.
signal dragged # está sendo levada: quem cuida da mesa afasta as outras
signal moved # o jogador soltou a pedra num lugar novo

const BOUNDS := Rect2(24, 24, 1232, 672) # onde cabe o centro dela, na tela
const SHADER := preload("res://scenes/battle/vfx/gem.gdshader")
const MARGIN := 1.7 # o mesmo do shader: o retângulo é maior que a pedra
const FRAME := 1.3 # quanto do retângulo a imagem 3D ocupa, em diâmetros
# id -> [nome, cor, lados, proporção, quanto é gota]
const KINDS := {
	&"rubi": ["Rubi", Color("7c2630"), 10.0, Vector2(0.82, 1.0), 0.0],
	&"safira": ["Safira", Color("2f456e"), 12.0, Vector2(1.0, 0.80), 0.0],
	&"esmeralda": ["Esmeralda", Color("33604a"), 8.0, Vector2(0.72, 1.0), 0.0],
	&"ametista": ["Ametista", Color("583d68"), 6.0, Vector2(0.94, 0.94), 0.0],
	&"topazio": ["Topázio", Color("94652b"), 10.0, Vector2(0.78, 1.0), 0.8],
	&"diamante": ["Diamante", Color("808f94"), 16.0, Vector2(0.95, 0.95), 0.0],
}

var kind: StringName

var _material := ShaderMaterial.new()
var _diameter: float
var _grab := Vector2.INF # onde o mouse segurou, em relação ao centro
var _stone := MeshInstance3D.new()
var _look: ShaderMaterial
var _seed := 0.0


func _init(gem: StringName, diameter: float) -> void:
	kind = gem
	_diameter = diameter
	var data: Array = KINDS[gem]
	size = Vector2.ONE * diameter * MARGIN
	pivot_offset = size / 2
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material.shader = SHADER
	_material.set_shader_parameter("tone", data[1])
	_material.set_shader_parameter("sides", data[2])
	_material.set_shader_parameter("stretch", data[3])
	_material.set_shader_parameter("drop", data[4])
	_material.set_shader_parameter("seed", float(KINDS.keys().find(gem)) * 0.37)
	_material.set_shader_parameter("body", 0.0)
	material = _material
	_seed = float(KINDS.keys().find(gem)) * 1.7
	_build_stone()


func _build_stone() -> void:
	var view := SubViewport.new()
	var pixels := int(ceil(_diameter * FRAME * 2.0)) # o dobro, para as arestas saírem lisas
	view.size = Vector2i(pixels, pixels)
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Quality.msaa(Viewport.MSAA_4X)
	add_child(view)
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = 2.0 * FRAME
	eye.position = Vector3(0, 0, 4)
	view.add_child(eye)
	_stone.mesh = GemMesh.build(kind)
	_look = GemMesh.look(kind)
	_stone.material_override = _look
	view.add_child(_stone)
	var picture := TextureRect.new()
	picture.texture = view.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	picture.size = Vector2.ONE * _diameter * FRAME
	picture.position = (size - picture.size) / 2
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)


# A pedra balança devagar, e as facetas vão pegando a luz.
func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	_stone.rotation = Vector3(-0.42 + sin(t * 0.7 + _seed) * 0.12, sin(t * 0.45 + _seed * 2.0) * 0.45, 0.0)


# Passa a poder ser pega com o mouse.
func make_movable() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


# Só a pedra responde ao mouse, não a folga em volta dela.
func _has_point(point: Vector2) -> bool:
	return point.distance_to(size / 2) < _diameter * 0.6


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_grab = event.global_position - center()
			z_index = 5
			scale = Vector2.ONE * 1.2
		elif _grab != Vector2.INF:
			_grab = Vector2.INF
			z_index = 0
			scale = Vector2.ONE
			moved.emit()
		accept_event()
	elif event is InputEventMouseMotion and _grab != Vector2.INF:
		place((event.global_position - _grab).clamp(BOUNDS.position, BOUNDS.end))
		dragged.emit()
		accept_event()


func place(center: Vector2) -> void:
	position = center - size / 2


func center() -> Vector2:
	return position + size / 2


func set_glow(value: float) -> void:
	_material.set_shader_parameter("glow", value)
	_look.set_shader_parameter("glow", value)


static func title(gem: StringName) -> String:
	return KINDS[gem][0]


# Duas pedras diferentes, de preferência entre as que o jogador ainda não tem.
static func offer(owned: Array) -> Array:
	var pool: Array = KINDS.keys().filter(func(gem: StringName) -> bool: return not owned.has(String(gem)))
	if pool.size() < 2:
		pool = KINDS.keys()
	pool.shuffle()
	return pool.slice(0, 2)
