extends SceneTree

# Gera imagens prontas a partir do que o jogo já desenha:
# - art/logo/icone.png: três cartas de costas em leque, como o monte do mapa (ícone do jogo);
# - art/acessorios/icones/<id>.png: a foto de cada artefato, para a página do livro abrir sem carregar os 20 modelos.
# Rodar: godot --path . -s res://tools/icones.gd
const ICON := 512
const CARD := Vector2(278, 389)
const PIECE := 192


class Fan extends Control:
	var back: Texture2D

	func _draw() -> void:
		for i in 3:
			var turn := (i - 1) * 0.24
			draw_set_transform(Vector2(ICON / 2.0 + (i - 1) * 58, ICON / 2.0 + absf(i - 1) * 14), turn)
			for ring in 5: # sombra macia
				draw_rect(Rect2(-CARD / 2 + Vector2(6, 9), CARD).grow(ring * 2.5), Color(0, 0, 0, 0.14))
			draw_texture_rect(back, Rect2(-CARD / 2, CARD), false, Color.WHITE if i == 2 else Color(0.84, 0.81, 0.77))
		draw_set_transform(Vector2.ZERO)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var faces: Node = load("res://scenes/card/card_faces.gd").new()
	root.add_child(faces)
	var view := _view(ICON)
	var fan := Fan.new()
	fan.back = faces.texture(null)
	fan.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	view.add_child(fan)
	await _photo(view, "res://art/logo/icone.png")
	DirAccess.make_dir_recursive_absolute("res://art/acessorios/icones")
	for id: StringName in Relics.ALL:
		var frame := _view(PIECE)
		frame.add_child(load("res://scenes/relic/relic_view.gd").new(id, PIECE))
		await _photo(frame, "res://art/acessorios/icones/%s.png" % id)
	quit()


func _view(side: int) -> SubViewport:
	var view := SubViewport.new()
	view.size = Vector2i.ONE * side
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	return view


func _photo(view: SubViewport, path: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	# A imagem sai da placa com a cor já multiplicada pela transparência; o arquivo pede a cor cheia.
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if c.a > 0.0 and c.a < 1.0:
				image.set_pixel(x, y, Color(minf(c.r / c.a, 1.0), minf(c.g / c.a, 1.0), minf(c.b / c.a, 1.0), c.a))
	image.save_png(ProjectSettings.globalize_path(path))
	view.queue_free()
