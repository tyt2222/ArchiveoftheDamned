class_name TableWindow
extends Control

# A mesa 3D (MapTable) como fundo de uma tela. Na qualidade alta ela é desenhada direto; abaixo, numa imagem menor que a tela.
const TALL := [540, 800] # altura dessa imagem, por qualidade

var _table: MapTable
var _frame: SubViewport
var _picture := TextureRect.new()
var _held := false # a mesa virou uma imagem parada


func _init(table: MapTable) -> void:
	_table = table
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	add_child(_table)
	_picture.size = size
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_picture)
	add_to_group(Quality.GROUP)
	get_window().size_changed.connect(fit_quality)
	fit_quality()
	add_child(_dim_edges())


func _exit_tree() -> void:
	get_window().size_changed.disconnect(fit_quality)


# Enquanto algo cobre a mesa, ela fica parada: uma imagem só, sem custo. `on` falso a faz voltar a viver.
func hold(on: bool) -> void:
	_held = on
	fit_quality()
	if not on:
		return
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if _held and is_inside_tree():
		_frame.render_target_update_mode = SubViewport.UPDATE_DISABLED


func fit_quality() -> void:
	var high := Quality.level == Quality.HIGH
	var small := not high or _held
	if small and _frame == null:
		_frame = SubViewport.new()
		_frame.own_world_3d = true
		_frame.gui_disable_input = true
		add_child(_frame)
		_picture.texture = _frame.get_texture()
	if small:
		var tall := get_window().size.y if high else mini(TALL[Quality.level], get_window().size.y)
		_frame.msaa_3d = get_viewport().msaa_3d if high else Viewport.MSAA_DISABLED
		_frame.render_target_update_mode = SubViewport.UPDATE_ALWAYS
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
