extends SceneTree
## Editor de ossos da mão 3D. Arrastar uma bolinha move a junta; o resto do esqueleto segue só o que você mexer.
## Uso: Godot --path magnum_opus -s res://tools/maos/editor_mao.gd -- faminto
## O argumento é o nome da mão: usa art/maos/<nome>3d/<nome>.glb e juntas.json, e tools/maos/fonte/<nome>3d.fbx.

const RIG := "res://tools/maos/rig_faminto3d.py"
const BLENDER := "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe"
const COLORS := {"cotovelo": Color("e8e8e8"), "pulso": Color("ffffff"), "nos": Color("ffffff"), "dorso": Color("30e0e0"), "indicador": Color("ff5a4a"),
	"medio": Color("ffb43a"), "anelar": Color("6ee060"), "minimo": Color("4ab4ff"), "polegar": Color("d070ff")}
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
	var hand := "faminto"
	var glb_path := ""
	var joints_path := ""
	var fbx_path := ""
	var blend_path := ""
	var scene: Node3D
	var skeleton: Skeleton3D
	var meshes: Array = []
	var cam: Camera3D
	var pivot := Node3D.new()
	var yaw := 0.9
	var pitch := -0.25
	var dist := 0.75
	var points := {}  # nome -> Vector3, ou nome -> Array de Vector3
	var handles: Array = []  # [chave, índice (-1 se não for lista)]
	var balls: Array = []
	var lines := MeshInstance3D.new()
	var line_mesh := ImmediateMesh.new()
	var label := Label.new()
	var edit := true
	var ghost := true
	var dragging := -1
	var drag_offset := Vector3.ZERO
	var orbiting := false
	var panning := false
	var dirty := false
	var message := ""
	var amount := {}
	var target := {}
	var pose_name := "1"

	func _ready() -> void:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			hand = args[0]
		glb_path = "res://art/maos/%s3d/%s.glb" % [hand, hand]
		joints_path = "res://art/maos/%s3d/juntas.json" % hand
		fbx_path = "res://tools/maos/fonte/%s3d.fbx" % hand
		if not FileAccess.file_exists(fbx_path):
			fbx_path = "res://tools/maos/fonte/%s3d.glb" % hand
		blend_path = "res://art/maos/fonte/%s3d.blend" % hand
		cam = Camera3D.new()
		cam.fov = 30.0
		pivot.position = Vector3(0.17, -0.3, 0.03)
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
		_load_points()
		pivot.position = points["nos"]
		_load_model()

	func _load_points() -> void:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(joints_path))
		points.clear()
		handles.clear()
		for key in data:
			if data[key][0] is Array:
				points[key] = []
				for i in data[key].size():
					points[key].append(Vector3(data[key][i][0], data[key][i][1], data[key][i][2]))
					handles.append([key, i])
			else:
				points[key] = Vector3(data[key][0], data[key][1], data[key][2])
				handles.append([key, -1])
		for b in balls:
			b.queue_free()
		balls.clear()
		for h in handles:
			var ball := MeshInstance3D.new()
			var sphere := SphereMesh.new()
			sphere.radius = 0.0075
			sphere.height = 0.015
			ball.mesh = sphere
			var material := StandardMaterial3D.new()
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			material.albedo_color = COLORS[h[0]]
			material.no_depth_test = true
			material.render_priority = 11
			ball.material_override = material
			add_child(ball)
			balls.append(ball)

	func _load_model() -> void:
		if scene:
			scene.queue_free()
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var err := doc.append_from_file(ProjectSettings.globalize_path(glb_path), state)
		if err != OK:
			message = "erro ao ler o modelo (%d)" % err
			return
		scene = doc.generate_scene(state)
		HandRig3D.dress_gems(scene)
		add_child(scene)
		skeleton = scene.find_children("*", "Skeleton3D", true, false)[0]
		meshes = scene.find_children("*", "MeshInstance3D", true, false)
		_ghost()

	func _ghost() -> void:
		for m in meshes:
			m.transparency = 0.55 if (ghost and edit) else (0.75 if ghost else 0.0)

	func _get_point(h: Array) -> Vector3:
		return points[h[0]] if h[1] < 0 else points[h[0]][h[1]]

	func _set_point(h: Array, v: Vector3) -> void:
		if h[1] < 0:
			points[h[0]] = v
		else:
			points[h[0]][h[1]] = v

	func _save() -> void:
		var out := {}
		for key in points:
			if points[key] is Array:
				out[key] = points[key].map(func(v): return [snappedf(v.x, 0.00001), snappedf(v.y, 0.00001), snappedf(v.z, 0.00001)])
			else:
				out[key] = [snappedf(points[key].x, 0.00001), snappedf(points[key].y, 0.00001), snappedf(points[key].z, 0.00001)]
		var f := FileAccess.open(joints_path, FileAccess.WRITE)
		f.store_string(JSON.stringify(out, " "))
		f.close()
		dirty = false

	func _rebuild() -> void:
		_save()
		message = "reconstruindo o esqueleto e os pesos no Blender (uns 20 s)..."
		label.text = message
		await get_tree().process_frame
		await get_tree().process_frame
		var output := []
		var code := OS.execute(BLENDER, ["--background", "--python", ProjectSettings.globalize_path(RIG), "--",
			ProjectSettings.globalize_path(fbx_path), ProjectSettings.globalize_path(glb_path), ProjectSettings.globalize_path(blend_path),
			ProjectSettings.globalize_path(joints_path)], output, true)
		if code != 0:
			message = "o Blender falhou (código %d)" % code
			return
		_load_model()
		message = "esqueleto reconstruído e recarregado"

	func _pick(at: Vector2) -> int:
		var best := -1
		var best_d := 18.0
		for i in handles.size():
			var world: Vector3 = _get_point(handles[i])
			if cam.is_position_behind(world):
				continue
			var d := cam.unproject_position(world).distance_to(at)
			if d < best_d:
				best_d = d
				best = i
		return best

	func _ray_hit(at: Vector2, through: Vector3) -> Vector3:
		var plane := Plane(-cam.global_transform.basis.z, through)
		var hit = plane.intersects_ray(cam.project_ray_origin(at), cam.project_ray_normal(at))
		return hit if hit != null else through

	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var at: Vector2 = event.position
			if event.button_index == MOUSE_BUTTON_LEFT:
				if event.pressed:
					dragging = _pick(at) if edit else -1
					if dragging >= 0:
						drag_offset = _get_point(handles[dragging]) - _ray_hit(at, _get_point(handles[dragging]))
					else:
						orbiting = true
				else:
					dragging = -1
					orbiting = false
			elif event.button_index == MOUSE_BUTTON_RIGHT or event.button_index == MOUSE_BUTTON_MIDDLE:
				panning = event.pressed
			elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
				dist = maxf(0.12, dist * 0.92)
			elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				dist = minf(2.0, dist * 1.08)
		elif event is InputEventMouseMotion:
			if dragging >= 0:
				var h: Array = handles[dragging]
				_set_point(h, _ray_hit(event.position, _get_point(h)) + drag_offset)
				dirty = true
			elif orbiting:
				yaw -= event.relative.x * 0.008
				pitch = clampf(pitch - event.relative.y * 0.008, -1.5, 1.5)
			elif panning:
				var move: Vector3 = (-cam.global_transform.basis.x * event.relative.x + cam.global_transform.basis.y * event.relative.y) * dist * 0.0012
				pivot.position += move
		elif event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_TAB:
				edit = not edit
				_ghost()
				if edit:
					_reset_pose()
			elif event.keycode == KEY_M:
				ghost = not ghost
				_ghost()
			elif event.keycode == KEY_S:
				_save()
				message = "juntas salvas em " + joints_path
			elif event.keycode == KEY_R:
				_rebuild()
			elif event.keycode == KEY_ESCAPE:
				quit_now()
			elif POSES.has(event.keycode) and not edit:
				pose_name = char(event.keycode)
				for f in FINGERS:
					target[f] = POSES[event.keycode].get(f, 0.0)

	func quit_now() -> void:
		if dirty:
			_save()
		get_tree().quit()

	func _reset_pose() -> void:
		if skeleton == null:
			return
		for i in skeleton.get_bone_count():
			skeleton.set_bone_pose_rotation(i, skeleton.get_bone_rest(i).basis.get_rotation_quaternion())

	func _process(delta: float) -> void:
		pivot.rotation = Vector3(pitch, yaw, 0.0)
		cam.position = Vector3(0, 0, dist)
		if skeleton and not edit:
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
		line_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
		for key in points:
			if points[key] is Array:
				for i in points[key].size() - 1:
					line_mesh.surface_set_color(COLORS[key])
					line_mesh.surface_add_vertex(points[key][i])
					line_mesh.surface_set_color(COLORS[key])
					line_mesh.surface_add_vertex(points[key][i + 1])
		for pair in [["cotovelo", "pulso"], ["pulso", "nos"], ["nos", "dorso"]]:
			line_mesh.surface_set_color(Color.WHITE)
			line_mesh.surface_add_vertex(points[pair[0]])
			line_mesh.surface_set_color(Color.WHITE)
			line_mesh.surface_add_vertex(points[pair[1]])
		for f in FINGERS:
			line_mesh.surface_set_color(Color(1, 1, 1, 0.4))
			line_mesh.surface_add_vertex(points["pulso"] if f == "polegar" else points["nos"])
			line_mesh.surface_set_color(Color(1, 1, 1, 0.4))
			line_mesh.surface_add_vertex(points[f][0])
		line_mesh.surface_end()
		lines.visible = edit
		var hover := _pick(get_viewport().get_mouse_position()) if edit else -1
		for i in handles.size():
			balls[i].visible = edit
			balls[i].position = _get_point(handles[i])
			balls[i].scale = Vector3.ONE * (1.7 if (i == dragging or (dragging < 0 and i == hover)) else 1.0)
		var head := "MODO EDIÇÃO: arraste as bolinhas (as juntas) para o lugar certo" if edit else "MODO TESTE: poses 1 aberta, 2 agarrar, 3 punho, 4 apontar (pose " + pose_name + ")"
		label.text = "%s%s\n%s\nesquerdo: mover junta / girar · direito: deslocar · roda: zoom · Tab: edição/teste · M: pele transparente\nS: salvar · R: recalcular pesos no Blender e recarregar (salva antes) · Esc: sair\n%s" % [head, "  [não salvo]" if dirty else "", "bolinha branca = cotovelo, pulso e centro dos nós · ciano = ponto sobre o dorso (para onde ele olha) · cores por dedo: indicador vermelho, médio laranja, anelar verde, mínimo azul, polegar roxo", message]


func _initialize() -> void:
	root.size = Vector2i(1280, 800)
	root.add_child(Editor.new())
