class_name Still
extends TextureRect

# Um desenho feito de muitos traços que quase nunca muda: é desenhado uma vez numa imagem, do tamanho em que aparece na tela, e
# a tela mostra só a imagem.
var _view := SubViewport.new()
var _area: Rect2
var _grown: float


# `area`: o que cabe na imagem, nas coordenadas do desenho. `grown`: a escala com que ela aparece na tela de 1280x720.
func _init(drawing: Control, area: Rect2, grown := 1.0) -> void:
	_area = area
	_grown = grown
	position = area.position
	size = area.size
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.transparent_bg = true
	_view.disable_3d = true
	_view.gui_disable_input = true
	_view.size_2d_override = Vector2i(area.size)
	_view.size_2d_override_stretch = true
	drawing.position = -area.position
	_view.add_child(drawing)
	add_child(_view)
	texture = _view.get_texture()


func _ready() -> void:
	get_window().size_changed.connect(refresh)
	refresh()


func _exit_tree() -> void:
	get_window().size_changed.disconnect(refresh)


# Desenha de novo: a janela mudou de tamanho ou o desenho mudou.
func refresh() -> void:
	var window := Vector2(get_window().size)
	var pixels := maxf(minf(window.x / 1280.0, window.y / 720.0), 0.5) * _grown * 1.25 # uma folga, porque ela pode estar girada
	_view.size = Vector2i((_area.size * pixels).ceil())
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
