class_name TerrainPicture
extends TextureRect

# Os terrenos são o desenho mais caro do duelo. Abaixo da qualidade alta, o efeito é feito aqui, numa imagem menor
# e refeita só em alguns quadros, e o terreno mostra essa imagem no lugar. No alto, nada muda: ele desenha direto.
const SCALE := [0.42, 0.65] # tamanho da imagem, por nível
const EVERY := [3, 2] # de quantos em quantos quadros ela é refeita, por nível

static var _shaders := {} # o mesmo shader, gravando a própria transparência na imagem

var _land: ColorRect
var _full: ShaderMaterial
var _shader: Shader
var _view: SubViewport
var _wood := TextureRect.new() # os shaders leem a madeira que está embaixo
var _turn := 0


func _init(land: ColorRect) -> void:
	_land = land
	_full = land.material
	_shader = _full.shader
	size = land.size
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	land.add_child(self)
	land.move_child(self, 0)


func _ready() -> void:
	add_to_group(Quality.GROUP)
	fit_quality()


func fit_quality() -> void:
	var small := Quality.level != Quality.HIGH
	visible = small
	_land.material = null if small else _full
	_land.color = Color.TRANSPARENT if small else Color.WHITE
	_full.shader = _copy_of(_shader) if small else _shader
	set_process(small)
	if not small:
		if _view != null:
			_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	if _view == null:
		_build()
	_view.size = Vector2i(size * (SCALE[Quality.level] as float))


func _build() -> void:
	_view = SubViewport.new()
	_view.size_2d_override = Vector2i(size)
	_view.size_2d_override_stretch = true
	_view.transparent_bg = true
	_view.disable_3d = true
	_view.gui_disable_input = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	_wood.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_wood.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_wood.size = size
	_view.add_child(_wood)
	var effect := ColorRect.new()
	effect.size = size
	effect.material = _full
	_view.add_child(effect)
	texture = _view.get_texture()


static func _copy_of(shader: Shader) -> Shader:
	if not _shaders.has(shader):
		var copy := Shader.new()
		copy.code = shader.code.replace("shader_type canvas_item;", "shader_type canvas_item;\nrender_mode blend_disabled;")
		_shaders[shader] = copy
	return _shaders[shader]


func _process(_delta: float) -> void:
	if not _land.is_visible_in_tree():
		_turn = 0
		return
	_turn -= 1
	if _turn > 0:
		return
	_turn = EVERY[Quality.level]
	var table = _land.get_parent().get("_table")
	if table is TextureRect:
		_wood.texture = table.texture
		_wood.material = table.material
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
