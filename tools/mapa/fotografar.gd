extends SceneTree

# Fotografa as mãos dos rivais e o baú, de onde saem os carimbos do mapa (tools/mapa/gerar_mapa.py).
# Rodar: godot --path . -s res://tools/mapa/fotografar.gd -- <pasta>
var OUT: String = OS.get_cmdline_user_args()[0] + "/"
var vp := SubViewport.new()
var cam := Camera3D.new()
func _initialize() -> void:
	_go.call_deferred()
func _bounds(n: Node, at: Transform3D, box: Array) -> void:
	var t := at
	if n is Node3D: t = at * n.transform
	if n is MeshInstance3D and n.mesh != null:
		var a: AABB = t * n.get_aabb()
		box[0] = a if box[0] == null else box[0].merge(a)
	for c in n.get_children(): _bounds(c, t, box)
func _shoot(node: Node3D, name: String, dirs: Dictionary) -> void:
	vp.add_child(node)
	var box := [null]
	_bounds(node, Transform3D(), box)
	var a: AABB = box[0]
	print(name, " ", a)
	for d in dirs:
		var dir: Vector3 = dirs[d]
		var up := Vector3.UP if absf(dir.normalized().y) < 0.95 else Vector3.FORWARD
		cam.look_at_from_position(a.get_center() + dir.normalized() * a.size.length() * 2.0, a.get_center(), up)
		cam.size = a.size.length() * 1.02
		cam.far = a.size.length() * 5.0
		for i in 4: await process_frame
		vp.get_texture().get_image().save_png(OUT + name + "_" + d + ".png")
	vp.remove_child(node)
	node.queue_free()
func _go() -> void:
	vp.size = Vector2i(1000, 1000)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.35
	cam.environment = env
	vp.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -45, 0)
	sun.light_energy = 1.3
	vp.add_child(sun)
	for h in ["menino", "gatuno", "faminto", "desenterrado", "generico", "marionetista", "nobre"]:
		var p = load("res://data/hands/%s.tres" % h)
		await _shoot(p.model.instantiate(), h, {"y": Vector3(0, 1, 0.001)})
	var chest: Node3D = load("res://scenes/treasure/chest_model.gd").build()
	chest.get_node("Tampa").rotation_degrees.x = -70
	await _shoot(chest, "bau", {"f": Vector3(0.5, 0.45, 1)})
	quit()
