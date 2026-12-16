extends SceneTree
## Editor dos fios da mão 3D (Marionetista). Você clica no modelo onde cada fio se prende; o jogo desenha o fio até fora do quadro.
## Uso: Godot --path magnum_opus -s res://tools/maos/editor_fios.gd -- marionetista
## Lê e grava art/maos/<nome>3d/fios.json: cada ponto fica preso ao osso que move aquela peça do modelo.

const FINGERS := ["indicador", "medio", "anelar", "minimo", "polegar"]
const CURL := {"_1": 55.0, "_2": 75.0, "_3": 45.0}
const THUMB_CURL := {"_1": 25.0, "_2": 40.0, "_3": 35.0}
const POSES := {
	KEY_1: {},
	KEY_2: {"indicador": 0.55, "medio": 0.6, "anelar": 0.6, "minimo": 0.55, "polegar": 0.4},
	KEY_3: {"indicador": 1.0, "medio": 1.0, "anelar": 1.0, "minimo": 1.0, "polegar": 0.7},
	KEY_4: {"medio": 1.0, "anelar": 1.0, "minimo": 1.0, "polegar": 0.8},
}


class Editor extends Node:
	var hand := "marionetista"
	var scene: Node3D
	var skeleton: Skeleton3D
	var meshes: Array = []
	var triangles := {} # MeshInstance3D -> TriangleMesh
	var cam: Camera3D
	var pivot := Node3D.new()
	var yaw := 0.9
	var pitch := -0.9
	var dist := 0.5
	var label := Label.new()
	var points: Array = [] # {"osso": String, "pos": Vector3 (no espaço do osso)}
	var balls: Array = []
	var lines := MeshInstance3D.new()
	var line_mesh := ImmediateMesh.new()
	var selected := -1
	var edit := true
	var dirty := false
	var orbiting := false
	var panning := false
	var dragging := -1
	var press_at := Vector2.ZERO
	var press_moved := false
	var message := ""
	var amount := {}
	var target := {}
	var pose_name := "1"

	func _file() -> String:
		return "res://art/maos/%s3d/fios.json" % hand

	func _ready() -> void:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			hand = args[0]
		cam = Camera3D.new()
		cam.fov = 30.0
		add_child(pivot)
		pivot.add_child(cam)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-40, -50, 0)
		add_child(sun)
		var env := WorldEnvironment.new()
		var e := Environment.new()
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color(0.16, 0.14, 0.13)
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.7, 0.7, 0.7)
		env.environment = e
		add_child(env)
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.vertex_color_use_as_albedo = true
		material.no_depth_test = true
		material.render_priority = 10
		lines.mesh = line_mesh
		lines.material_override = material
		lines.top_level = true
		add_child(lines)
		var layer := CanvasLayer.new()
		add_child(layer)
		label.position = Vector2(14, 10)
		label.add_theme_font_size_override("font_size", 18)
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 6)
		layer.add_child(label)
		for f in FINGERS:
			amount[f] = 0.0
			target[f] = 0.0
		_load_model()
		var joints: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/maos/%s3d/juntas.json" % hand))
		var nos: Array = joints["nos"]
		pivot.position = Vector3(nos[0], nos[1], nos[2])
		if FileAccess.file_exists(_file()):
			for p in JSON.parse_string(FileAccess.get_file_as_string(_file())).get("pontos", []):
				points.append({"osso": String(p["osso"]), "pos": Vector3(p["pos"][0], p["pos"][1], p["pos"][2])})
		_rebuild_balls()

	func _load_model() -> void:
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var err := doc.append_from_file(ProjectSettings.globalize_path("res://art/maos/%s3d/%s.glb" % [hand, hand]), state)
		if err != OK:
			message = "erro ao ler o modelo (%d)" % err
			return
		scene = doc.generate_scene(state)
		add_child(scene)
		skeleton = scene.find_children("*", "Skeleton3D", true, false)[0]
		meshes = scene.find_children("*", "MeshInstance3D", true, false)
		for m in meshes:
			triangles[m] = m.mesh.generate_triangle_mesh()

	func _rebuild_balls() -> void:
		for b in balls:
			b.queue_free()
		balls.clear()
		for i in points.size():
			var ball := MeshInstance3D.new()
			var sphere := SphereMesh.new()
			sphere.radius = 0.005
			sphere.height = 0.01
			ball.mesh = sphere
			var material := StandardMaterial3D.new()
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			material.no_depth_test = true
			material.render_priority = 11
			ball.material_override = material
			add_child(ball)
			balls.append(ball)

	func _world(i: int) -> Vector3:
		var bone := skeleton.find_bone(points[i]["osso"])
		return skeleton.global_transform * (skeleton.get_bone_global_pose(bone) * points[i]["pos"])

	# O ponto do modelo sob o cursor: {"world": Vector3, "bone": String} ou vazio.
	func _surface(at: Vector2) -> Dictionary:
		var origin := cam.project_ray_origin(at)
		var direction := cam.project_ray_normal(at)
		var best := {}
		var best_d := INF
		for m in meshes:
			var inverse: Transform3D = m.global_transform.affine_inverse()
			var hit = triangles[m].intersect_ray(inverse * origin, inverse.basis * direction)
			if hit == null or hit.is_empty():
				continue
			var world: Vector3 = m.global_transform * hit["position"]
			var d := origin.distance_to(world)
			if d < best_d:
				best_d = d
				best = {"world": world, "mesh": m, "local": hit["position"]}
		if best.is_empty():
			return {}
		best["bone"] = _bone_of(best["mesh"], best["local"])
		return best

	# O osso que move a peça: o de maior peso no vértice mais próximo do ponto.
	func _bone_of(mesh: MeshInstance3D, local: Vector3) -> String:
		var nearest := INF
		var bone_name := ""
		for s in mesh.mesh.get_surface_count():
			var arrays: Array = mesh.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			if verts.is_empty() or bones.is_empty():
				continue
			var per := bones.size() / verts.size()
			for v in verts.size():
				var d := verts[v].distance_squared_to(local)
				if d < nearest:
					nearest = d
					var top := 0
					for k in per:
						if weights[v * per + k] > weights[v * per + top]:
							top = k
					var index := bones[v * per + top]
					bone_name = mesh.skin.get_bind_name(index) if mesh.skin and mesh.skin.get_bind_name(index) != "" else skeleton.get_bone_name(mesh.skin.get_bind_bone(index) if mesh.skin else index)
		return bone_name

	func _pick(at: Vector2) -> int:
		var best := -1
		var best_d := 16.0
		for i in points.size():
			var world := _world(i)
			if cam.is_position_behind(world):
				continue
			var d := cam.unproject_position(world).distance_to(at)
			if d < best_d:
				best_d = d
				best = i
		return best

	func _save() -> void:
		var out := []
		for p in points:
			out.append({"osso": p["osso"], "pos": [snappedf(p["pos"].x, 0.00001), snappedf(p["pos"].y, 0.00001), snappedf(p["pos"].z, 0.00001)]})
		var file := FileAccess.open(_file(), FileAccess.WRITE)
		file.store_string(JSON.stringify({"pontos": out}, " "))
		file.close()
		dirty = false
		message = "%d fios salvos em %s" % [points.size(), _file()]

	func _place(i: int, hit: Dictionary) -> void:
		var bone := skeleton.find_bone(hit["bone"])
		var local: Vector3 = skeleton.get_bone_global_pose(bone).affine_inverse() * (skeleton.global_transform.affine_inverse() * hit["world"])
		points[i] = {"osso": hit["bone"], "pos": local}
		dirty = true

	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var at: Vector2 = event.position
			if event.button_index == MOUSE_BUTTON_LEFT:
				if event.pressed:
					press_at = at
					press_moved = false
					dragging = _pick(at) if edit else -1
					if dragging >= 0:
						selected = dragging
					else:
						orbiting = true
				else:
					if edit and dragging < 0 and not press_moved:
						var hit := _surface(at)
						if not hit.is_empty() and hit["bone"] != "":
							points.append({"osso": "", "pos": Vector3.ZERO})
							_place(points.size() - 1, hit)
							selected = points.size() - 1
							_rebuild_balls()
					dragging = -1
					orbiting = false
			elif event.button_index == MOUSE_BUTTON_RIGHT or event.button_index == MOUSE_BUTTON_MIDDLE:
				panning = event.pressed
			elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
				dist = maxf(0.08, dist * 0.92)
			elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				dist = minf(2.0, dist * 1.08)
		elif event is InputEventMouseMotion:
			if press_at.distance_to(event.position) > 5.0:
				press_moved = true
			if dragging >= 0 and press_moved:
				var hit := _surface(event.position)
				if not hit.is_empty() and hit["bone"] != "":
					_place(dragging, hit)
			elif orbiting:
				yaw -= event.relative.x * 0.008
				pitch = clampf(pitch - event.relative.y * 0.008, -1.5, 1.5)
			elif panning:
				pivot.position += (-cam.global_transform.basis.x * event.relative.x + cam.global_transform.basis.y * event.relative.y) * dist * 0.0012
		elif event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_TAB:
				edit = not edit
				if edit:
					_reset_pose()
			elif event.keycode == KEY_S:
				_save()
			elif event.keycode == KEY_DELETE or event.keycode == KEY_BACKSPACE or event.keycode == KEY_X:
				if edit and selected >= 0 and selected < points.size():
					points.remove_at(selected)
					selected = -1
					dirty = true
					_rebuild_balls()
			elif event.keycode == KEY_ESCAPE:
				if dirty:
					_save()
				get_tree().quit()
			elif POSES.has(event.keycode) and not edit:
				pose_name = char(event.keycode)
				for f in FINGERS:
					target[f] = POSES[event.keycode].get(f, 0.0)

	func _reset_pose() -> void:
		for i in skeleton.get_bone_count():
			skeleton.set_bone_pose_rotation(i, skeleton.get_bone_rest(i).basis.get_rotation_quaternion())

	func _process(delta: float) -> void:
		pivot.rotation = Vector3(pitch, yaw, 0.0)
		cam.position = Vector3(0, 0, dist)
		if skeleton == null:
			return
		if not edit:
			for f in FINGERS:
				amount[f] = lerpf(amount[f], target[f], 1.0 - exp(-delta * 7.0))
			for i in skeleton.get_bone_count():
				var bone_name := skeleton.get_bone_name(i)
				var rest := skeleton.get_bone_rest(i).basis.get_rotation_quaternion()
				var bend := 0.0
				var group := bone_name.split("_")[0]
				var suffix := bone_name.substr(bone_name.length() - 2)
				if amount.has(group) and CURL.has(suffix):
					bend = (THUMB_CURL if group == "polegar" else CURL)[suffix] * amount[group]
				skeleton.set_bone_pose_rotation(i, rest * Quaternion(Vector3.RIGHT, -deg_to_rad(bend)))
		line_mesh.clear_surfaces()
		if not points.is_empty():
			line_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
			var top := _world(0).y + 0.5
			for i in points.size():
				var world := _world(i)
				line_mesh.surface_set_color(Color(1, 1, 1, 0.8))
				line_mesh.surface_add_vertex(world)
				line_mesh.surface_set_color(Color(1, 1, 1, 0.8))
				line_mesh.surface_add_vertex(Vector3(world.x, top, world.z))
			line_mesh.surface_end()
		for i in balls.size():
			balls[i].position = _world(i)
			balls[i].scale = Vector3.ONE * (1.6 if i == selected else 1.0)
			(balls[i].material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.85, 0.2) if i == selected else Color.WHITE
		var head := "MODO EDIÇÃO: clique no modelo para prender um fio · arraste um ponto para mover" if edit else "MODO TESTE: poses 1 aberta, 2 agarrar, 3 punho, 4 apontar (pose " + pose_name + ")"
		label.text = "%s%s · %d fios\nesquerdo vazio: girar · direito: deslocar · roda: zoom · Tab: edição/teste\nDelete ou X: apaga o ponto selecionado (amarelo) · S: salvar · Esc: salvar e sair\n%s" % [head, "  [não salvo]" if dirty else "", points.size(), message]


func _initialize() -> void:
	root.size = Vector2i(1280, 800)
	root.add_child(Editor.new())
