extends SceneTree

# Fotografa a mão de cada rival para a página dele no livro, com fundo transparente: art/livro/rivais/<rival>.png.
# Rodar: godot --path . -s res://tools/livro/retratos.gd (e depois --import)
const WHO := ["generico", "gatuno", "desenterrado", "faminto", "marionetista", "menino", "nobre"]
const OUT := "res://art/livro/rivais/"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for who: String in WHO:
		var view := SubViewport.new()
		view.size = Vector2i(1280, 1000)
		view.transparent_bg = true
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		var hand: Node2D = load("res://scenes/hand/hand_rig_3d.gd").new()
		hand.profile = load("res://data/hands/%s.tres" % who).duplicate()
		hand.profile.vary = false
		hand.position = Vector2(640, 860)
		hand.scale = Vector2.ONE * 0.8
		view.add_child(hand)
		hand.set_lamps([{"at": Vector2(560, 300), "radius": 1600.0, "strength": 0.95}])
		await create_timer(1.2).timeout
		await RenderingServer.frame_post_draw
		_cut(view.get_texture().get_image()).save_png(OUT + who + ".png")
		view.queue_free()
	quit()


# Só a mão e um pedaço do braço, que some no papel em vez de acabar cortado.
static func _cut(photo: Image) -> Image:
	var cut := photo.get_region(Rect2i(390, 90, 580, 890))
	cut.convert(Image.FORMAT_RGBA8)
	for y in 300:
		for x in cut.get_width():
			var dot := cut.get_pixel(x, y)
			dot.a *= smoothstep(0.0, 1.0, y / 300.0)
			cut.set_pixel(x, y, dot)
	cut.resize(348, 534, Image.INTERPOLATE_LANCZOS)
	return cut
