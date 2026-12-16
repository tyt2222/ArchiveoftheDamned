class_name CardMirror
extends Node

# A carta na mesa 3D: a CardSprite continua sendo quem se move, anima e recebe os efeitos (rasgo, fogo, ouro, virada),
# mas some da imagem 2D. O que ela desenha vai para um SubViewport próprio e aparece num quadro 3D que acompanha a posição,
# o giro, o tamanho, a altura e a inclinação dela, visto pela câmera sentada do jogador.
const RES := 0.6 # a imagem da carta, em relação ao tamanho de arte
const FLOOR := 2.0 # altura de uma carta pousada, em pixels da mesa
const REACH := 70.0 # quanto a carta sobe quando levantada (lift = 1)
const PER_LAYER := 6.0 # cada camada (z_index) fica um pouco mais alta
const PER_SIBLING := 0.4 # e cada irmã depois da outra, para a ordem do leque continuar

var _sprite: CardSprite
var _stage: TableStage
var _view := SubViewport.new()
var _copy := TextureRect.new()
var _node := Node3D.new()


func _init(sprite: CardSprite, stage: TableStage) -> void:
	_sprite = sprite
	_stage = stage


func _ready() -> void:
	_view.size = Vector2i(CardFace.SIZE * RES)
	_view.size_2d_override = Vector2i(CardFace.SIZE)
	_view.size_2d_override_stretch = true
	_view.transparent_bg = true
	_view.disable_3d = true
	_view.gui_disable_input = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	_copy.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_copy.size = CardFace.SIZE
	_copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_copy.texture = _sprite.texture
	_copy.material = _sprite.material # o mesmo shader e os mesmos parâmetros: os efeitos aparecem aqui também
	_view.add_child(_copy)
	var quad := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = CardFace.SIZE
	quad.mesh = mesh
	quad.rotation_degrees = Vector3(-90.0, 0.0, 0.0) # deitada sobre a mesa, com o alto da carta para o fundo
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = _view.get_texture()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	quad.material_override = material
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_node.add_child(quad)
	_stage.add_child(_node)


func _exit_tree() -> void:
	if is_instance_valid(_node):
		_node.queue_free()


# Chamado a cada quadro pela carta: `tilt` e `height` são as molas dela.
func sync(tilt: Vector2, height: float) -> void:
	_copy.texture = _sprite.texture
	_copy.modulate = _sprite.modulate
	_node.visible = _sprite.is_visible_in_tree()
	var xf := _sprite.get_global_transform()
	var center := xf * _sprite.pivot_offset
	var layer := 0
	var item: CanvasItem = _sprite
	while item != null:
		layer += item.z_index
		if not item.z_as_relative:
			break
		item = item.get_parent() as CanvasItem
	var scale := xf.get_scale()
	var turned := Basis(Vector3.UP, -xf.get_rotation()) * Basis(Vector3.RIGHT, tilt.x * 0.5) * Basis(Vector3.BACK, tilt.y * 0.5)
	_node.transform = Transform3D(turned * Basis.from_scale(Vector3(scale.x, 1.0, scale.y)),
			Vector3(center.x - 640.0, FLOOR + height * REACH + layer * PER_LAYER + _sprite.get_index() * PER_SIBLING, center.y - 360.0))
