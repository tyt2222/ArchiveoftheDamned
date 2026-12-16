extends SceneTree
## Editor de acessórios da mão 3D. Cada tipo de peça (anel, dedal, pulso) tem uma marca por lugar, e todas as peças do tipo usam a mesma.
## Uso: Godot --path magnum_opus -s res://tools/maos/editor_acessorios.gd -- generico [auto]
## Lê art/acessorios/*.glb e grava art/maos/<nome>3d/acessorios.json. As marcas que faltam são medidas na malha da mão;
## com "auto", ele só completa as que faltam, salva e fecha.

const FINGERS := ["indicador", "medio", "anelar", "minimo", "polegar"]
const WRIST := "pulso"
const RING_RADIUS := 0.0172 # raio de dentro de um anel, em gerar.py
const THIMBLE := Vector2(0.0160, 0.0318) # raio e fundo do dedal, em gerar_reliquias.py
const WRIST_SIZE := Vector2(0.0660, 0.0435) # meias medidas das peças de pulso
const CURL := {"_1": 55.0, "_2": 75.0, "_3": 45.0}
const THUMB_CURL := {"_1": 25.0, "_2": 40.0, "_3": 35.0}
const POSES := {
	KEY_1: {},
	KEY_2: {"indicador": 0.55, "medio": 0.6, "anelar": 0.6, "minimo": 0.55, "polegar": 0.4},
	KEY_3: {"indicador": 1.0, "medio": 1.0, "anelar": 1.0, "minimo": 1.0, "polegar": 0.7},
	KEY_4: {"medio": 1.0, "anelar": 1.0, "minimo": 1.0, "polegar": 0.8},
}


class Editor extends Node:
	var hand := "menino"
	var scene: Node3D
	var skeleton: Skeleton3D
	var skin: Array = []
	var cam: Camera3D
	var pivot := Node3D.new()
	var yaw := 0.9
	var pitch := -0.55
	var dist := 0.5
	var label := Label.new()
	var joints: Dictionary = {}
	var ref := 0.3692
	var names: Array = []
	var current := 0
	var finger := 2
	var slots := {} # tipo -> lugar -> {"osso", "pos": Vector3, "rot": Quaternion, "escala"}
	var triangles := PackedVector3Array() # a malha da mão, para medir
	var nails := {} # dedo -> para onde a unha olha
	var holders: Array = []
	var pieces := {} # dedo -> Node3D do acessório mostrado
	var edit := true
	var ghost := true
	var dirty := false
	var orbiting := false
	var panning := false
	var dragging := false
	var drag_offset := Vector3.ZERO
	var message := ""
	var amount := {}
	var target := {}

	func _path(file: String) -> String:
		return "res://art/maos/%s3d/%s" % [hand, file]

	func _ready() -> void:
		var args := OS.get_cmdline_user_args()
		if args.size() > 0:
			hand = args[0]
		joints = JSON.parse_string(FileAccess.get_file_as_string(_path("juntas.json")))
		for f in FINGERS:
			amount[f] = 0.0
			target[f] = 0.0
		var dir := DirAccess.open("res://art/acessorios")
		for file in dir.get_files():
			if file.ends_with(".glb"):
				names.append(file.get_basename())
		names.sort()
		cam = Camera3D.new()
		cam.fov = 30.0
		add_child(pivot)
		pivot.add_child(cam)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-40, -50, 0)
		add_child(sun)
		var world := WorldEnvironment.new()
		var air := Environment.new()
		air.background_mode = Environment.BG_COLOR
		air.background_color = Color(0.16, 0.14, 0.13)
		air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		air.ambient_light_color = Color(0.7, 0.7, 0.7)
		var glow := ProceduralSkyMaterial.new()
		glow.sky_top_color = Color(0.12, 0.09, 0.07)
		glow.sky_horizon_color = Color(1.0, 0.84, 0.6)
		glow.ground_horizon_color = Color(0.95, 0.78, 0.55)
		glow.ground_bottom_color = Color(0.06, 0.045, 0.035)
		var sky := Sky.new()
		sky.sky_material = glow
		air.sky = sky
		air.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		world.environment = air
		add_child(world)
		var layer := CanvasLayer.new()
		add_child(layer)
		label.position = Vector2(14, 10)
		label.add_theme_font_size_override("font_size", 17)
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 6)
		layer.add_child(label)
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		doc.append_from_file(ProjectSettings.globalize_path(_path("%s.glb" % hand)), state)
		scene = doc.generate_scene(state)
		add_child(scene)
		skeleton = scene.find_children("*", "Skeleton3D", true, false)[0]
		skin = scene.find_children("*", "MeshInstance3D", true, false)
		_ghost()
		for m in skin:
			triangles.append_array((m as MeshInstance3D).mesh.get_faces())
		_read_file()
		_find_nails()
		_fill_missing()
		if args.size() > 1 and args[1] == "auto":
			for place in slots["anel"]:
				_face_nail(slots["anel"][place], place)
			_save()
			get_tree().quit()
			return
		var nos: Array = joints["nos"]
		pivot.position = Vector3(nos[0], nos[1], nos[2])
		await get_tree().process_frame
		_refresh()

	func _measure() -> float:
		var a := _joint(joints["indicador"][0]).distance_to(_joint(joints["minimo"][0]))
		return a + _joint(joints["medio"][0]).distance_to(_joint(joints["medio"][3]))

	func _joint(v: Array) -> Vector3:
		return Vector3(v[0], v[1], v[2])

	func _ghost() -> void:
		for m in skin:
			m.transparency = 0.6 if (ghost and edit) else (0.8 if ghost else 0.0)

	func _read_file() -> void:
		slots.clear()
		var path := _path("acessorios.json")
		if not FileAccess.file_exists(path):
			return
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		ref = float(data.get("ref", ref))
		var scale_now := _measure() / ref
		for name: String in data.get("itens", {}):
			slots[name] = {}
			for f: String in data["itens"][name]:
				var s: Dictionary = data["itens"][name][f]
				slots[name][f] = {"osso": s["osso"], "pos": Vector3(s["pos"][0], s["pos"][1], s["pos"][2]) * scale_now,
					"rot": Quaternion(s["rot"][0], s["rot"][1], s["rot"][2], s["rot"][3]), "escala": float(s["escala"]) * scale_now}

	func _save() -> void:
		var out := {"ref": snappedf(_measure(), 0.00001), "itens": {}}
		for name: String in slots:
			if slots[name].is_empty():
				continue
			out["itens"][name] = {}
			for f: String in slots[name]:
				var s: Dictionary = slots[name][f]
				out["itens"][name][f] = {"osso": s["osso"], "pos": [snappedf(s["pos"].x, 0.00001), snappedf(s["pos"].y, 0.00001), snappedf(s["pos"].z, 0.00001)],
					"rot": [snappedf(s["rot"].x, 0.00001), snappedf(s["rot"].y, 0.00001), snappedf(s["rot"].z, 0.00001), snappedf(s["rot"].w, 0.00001)],
					"escala": snappedf(s["escala"], 0.00001)}
		var file := FileAccess.open(_path("acessorios.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify(out, " "))
		file.close()
		ref = _measure()
		dirty = false
		message = "salvo em " + _path("acessorios.json")

	func _fill_missing() -> void:
		for kind in ["anel", "dedal", WRIST]:
			if not slots.has(kind):
				slots[kind] = {}
			for place: String in ([WRIST] if kind == WRIST else FINGERS):
				if not slots[kind].has(place):
					slots[kind][place] = _measured(kind, place)
					dirty = true

	# Cada dedo olha para um lado, o polegar mais que todos: a unha diz qual é o "para cima" dele.
	func _find_nails() -> void:
		var sums := {}
		for m: MeshInstance3D in skin:
			for s in m.mesh.get_surface_count():
				if m.mesh.surface_get_material(s).resource_name != "unha":
					continue
				var arrays: Array = m.mesh.surface_get_arrays(s)
				for i in arrays[Mesh.ARRAY_VERTEX].size():
					var f := _closest_finger(arrays[Mesh.ARRAY_VERTEX][i])
					sums[f] = sums.get(f, Vector3.ZERO) + arrays[Mesh.ARRAY_NORMAL][i]
		for f: String in sums:
			nails[f] = sums[f].normalized()

	# Gira a peça em volta do dedo até o topo dela ficar do lado da unha, sem tirá-la do lugar.
	func _face_nail(s: Dictionary, place: String) -> void:
		if not nails.has(place):
			return
		var frame := skeleton.get_bone_global_rest(skeleton.find_bone(s["osso"])).basis.orthonormalized()
		var axis := (frame * (s["rot"] as Quaternion * Vector3.UP)).normalized()
		var up: Vector3 = (nails[place] - axis * nails[place].dot(axis)).normalized()
		s["rot"] = (frame.inverse() * Basis(axis.cross(-up), axis, -up)).get_rotation_quaternion()

	# Corta a malha por um plano e devolve o meio e as meias medidas do contorno (de lado e de altura).
	func _cut(at: Vector3, axis: Vector3, dorsum: Vector3, reach: float, place: String) -> Dictionary:
		var up := (dorsum - axis * dorsum.dot(axis)).normalized()
		var side := axis.cross(up)
		var low := Vector2.INF
		var high := -Vector2.INF
		for i in range(0, triangles.size(), 3):
			for e in 3:
				var a := triangles[i + e]
				var b := triangles[i + (e + 1) % 3]
				var da := (a - at).dot(axis)
				var db := (b - at).dot(axis)
				if (da < 0.0) == (db < 0.0):
					continue
				var point := a.lerp(b, da / (da - db))
				if point.distance_to(at) > reach or (place != WRIST and _closest_finger(point) != place):
					continue
				var flat := Vector2((point - at).dot(side), (point - at).dot(up))
				low = low.min(flat)
				high = high.max(flat)
		var mid := (low + high) / 2.0
		return {"meio": at + side * mid.x + up * mid.y, "medidas": (high - low) / 2.0}

	func _closest_finger(point: Vector3) -> String:
		var best := ""
		var least := INF
		for f: String in FINGERS:
			for j in 3:
				var near := Geometry3D.get_closest_point_to_segment(point, _joint(joints[f][j]), _joint(joints[f][j + 1]))
				if near.distance_to(point) < least:
					least = near.distance_to(point)
					best = f
		return best

	# A marca calculada pela grossura da mão naquele lugar: o eixo da peça (Y) segue o dedo e o topo (-Z) olha para o dorso.
	func _measured(kind: String, place: String) -> Dictionary:
		var dorsum := _joint(joints["dorso"]) - (_joint(joints["pulso"]) + _joint(joints["nos"])) * 0.5
		dorsum = nails.get(place, dorsum)
		var bone := "mao" # um pouco acima do pulso: no duelo, o botão de encerrar o turno cobre o braço
		var axis: Vector3
		var at: Vector3
		var size := 1.0
		if kind == WRIST:
			axis = (_joint(joints["pulso"]) - _joint(joints["cotovelo"])).normalized()
			var ring := _cut(_joint(joints["pulso"]) + axis * 0.06, axis, dorsum, 0.2, place)
			at = ring["meio"]
			size = maxf(ring["medidas"].x / WRIST_SIZE.x, ring["medidas"].y / WRIST_SIZE.y) * 1.02
		elif kind == "anel":
			var first := 1 if place == "polegar" else 0
			var from := _joint(joints[place][first])
			var to := _joint(joints[place][first + 1])
			axis = (to - from).normalized()
			var ring := _cut(from.lerp(to, 0.45 if first == 1 else 0.7), axis, dorsum, 0.06, place)
			at = ring["meio"]
			size = (ring["medidas"].x + ring["medidas"].y) / 2.0 / RING_RADIUS * 1.02
			bone = "%s_%d" % [place, first + 1]
		else:
			var from := _joint(joints[place][2])
			var to := _joint(joints[place][3])
			axis = (to - from).normalized()
			var low := _cut(from.lerp(to, 0.35), axis, dorsum, 0.05, place)
			var high := _cut(from.lerp(to, 0.75), axis, dorsum, 0.05, place)
			axis = (high["meio"] - low["meio"]).normalized()
			size = maxf(low["medidas"].x, low["medidas"].y) / THIMBLE.x * 1.02
			var tip := 0.0
			for point in triangles:
				if _closest_finger(point) == place:
					tip = maxf(tip, (point - low["meio"]).dot(axis))
			at = low["meio"] + axis * (tip - THIMBLE.y * size)
			bone = place + "_3"
		var up := (dorsum - axis * dorsum.dot(axis)).normalized()
		var rest := skeleton.get_bone_global_rest(skeleton.find_bone(bone))
		var turn := rest.basis.orthonormalized().inverse() * Basis(axis.cross(-up), axis, -up)
		return {"osso": bone, "pos": rest.affine_inverse() * at, "rot": turn.get_rotation_quaternion(), "escala": size}

	func _name() -> String:
		return names[current] if not names.is_empty() else ""

	func _kind() -> String:
		return HandVariant.kind_of(_name())

	func _place() -> String:
		return WRIST if _kind() == WRIST else FINGERS[finger]

	# A marca que as teclas mexem.
	func _slot() -> Dictionary:
		return slots[_kind()][_place()]

	func _touch() -> void:
		dirty = true
		_apply()

	func _refresh() -> void:
		for h in holders:
			h.queue_free()
		holders.clear()
		pieces.clear()
		if names.is_empty():
			return
		for f: String in slots[_kind()]:
			var s: Dictionary = slots[_kind()][f]
			var doc := GLTFDocument.new()
			var state := GLTFState.new()
			doc.append_from_file(ProjectSettings.globalize_path("res://art/acessorios/%s.glb" % _name()), state)
			var piece := doc.generate_scene(state)
			HandRig3D.dress_gems(piece)
			var holder := BoneAttachment3D.new()
			skeleton.add_child(holder)
			holder.bone_idx = skeleton.find_bone(s["osso"])
			holder.add_child(piece)
			holders.append(holder)
			pieces[f] = piece
		_apply()

	func _apply() -> void:
		for f: String in pieces:
			var s: Dictionary = slots[_kind()][f]
			pieces[f].transform = Transform3D(Basis(s["rot"]).scaled_local(Vector3.ONE * s["escala"]), s["pos"])

	func _piece_screen() -> Vector2:
		var f := _place()
		return cam.unproject_position(pieces[f].global_position) if pieces.has(f) else Vector2(-999, -999)

	func _ray_hit(at: Vector2, through: Vector3) -> Vector3:
		var plane := Plane(-cam.global_transform.basis.z, through)
		var hit = plane.intersects_ray(cam.project_ray_origin(at), cam.project_ray_normal(at))
		return hit if hit != null else through

	func _unhandled_input(event: InputEvent) -> void:
		var fine := 0.25 if Input.is_key_pressed(KEY_SHIFT) else 1.0
		if event is InputEventMouseButton:
			var at: Vector2 = event.position
			if event.button_index == MOUSE_BUTTON_LEFT:
				if event.pressed:
					var f := _place()
					dragging = edit and pieces.has(f) and _piece_screen().distance_to(at) < 45.0
					if dragging:
						drag_offset = pieces[f].global_position - _ray_hit(at, pieces[f].global_position)
					else:
						orbiting = true
				else:
					dragging = false
					orbiting = false
			elif event.button_index == MOUSE_BUTTON_RIGHT or event.button_index == MOUSE_BUTTON_MIDDLE:
				panning = event.pressed
			elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
				dist = maxf(0.08, dist * 0.92)
			elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				dist = minf(2.0, dist * 1.08)
		elif event is InputEventMouseMotion:
			if dragging:
				var s := _slot()
				var f := _place()
				var holder: Node3D = pieces[f].get_parent()
				var world := _ray_hit(event.position, pieces[f].global_position) + drag_offset
				s["pos"] = holder.global_transform.affine_inverse() * world
				_touch()
			elif orbiting:
				yaw -= event.relative.x * 0.008
				pitch = clampf(pitch - event.relative.y * 0.008, -1.5, 1.5)
			elif panning:
				pivot.position += (-cam.global_transform.basis.x * event.relative.x + cam.global_transform.basis.y * event.relative.y) * dist * 0.0012
		elif event is InputEventKey and event.pressed:
			_key(event, fine)

	func _key(event: InputEventKey, fine: float) -> void:
		var k := event.keycode
		if k == KEY_ESCAPE:
			if dirty:
				_save()
			get_tree().quit()
		elif k == KEY_TAB and not event.echo:
			edit = not edit
			_ghost()
			if edit:
				for i in skeleton.get_bone_count():
					skeleton.set_bone_pose_rotation(i, skeleton.get_bone_rest(i).basis.get_rotation_quaternion())
		elif k == KEY_M and not event.echo:
			ghost = not ghost
			_ghost()
		elif k == KEY_S and not event.echo:
			_save()
		elif not edit:
			if POSES.has(k) and not event.echo:
				for f in FINGERS:
					target[f] = POSES[k].get(f, 0.0)
		elif k >= KEY_1 and k <= KEY_5 and not event.echo:
			finger = k - KEY_1
		elif (k == KEY_Q or k == KEY_E) and not event.echo and not names.is_empty():
			current = posmod(current + (1 if k == KEY_E else -1), names.size())
			_refresh()
		elif k == KEY_A and not event.echo:
			slots[_kind()][_place()] = _measured(_kind(), _place())
			_touch()
			_refresh()
			message = "marca recalculada: %s, %s" % [_kind(), _place()]
		else:
			var s := _slot()
			var q: Quaternion = s["rot"]
			var step := deg_to_rad(3.0) * fine
			var move: float = 0.002 * fine * float(s["escala"])
			var changed := true
			match k:
				KEY_BRACKETRIGHT: s["escala"] *= 1.0 + 0.03 * fine
				KEY_BRACKETLEFT: s["escala"] /= 1.0 + 0.03 * fine
				KEY_Z: s["rot"] = q * Quaternion(Vector3.UP, step)
				KEY_X: s["rot"] = q * Quaternion(Vector3.UP, -step)
				KEY_C: s["rot"] = q * Quaternion(Vector3.RIGHT, step)
				KEY_V: s["rot"] = q * Quaternion(Vector3.RIGHT, -step)
				KEY_B: s["rot"] = q * Quaternion(Vector3.BACK, step)
				KEY_N: s["rot"] = q * Quaternion(Vector3.BACK, -step)
				KEY_UP: s["pos"] += q * Vector3.UP * move
				KEY_DOWN: s["pos"] -= q * Vector3.UP * move
				KEY_RIGHT: s["pos"] += q * Vector3.RIGHT * move
				KEY_LEFT: s["pos"] -= q * Vector3.RIGHT * move
				KEY_PAGEUP: s["pos"] += q * Vector3.FORWARD * move
				KEY_PAGEDOWN: s["pos"] -= q * Vector3.FORWARD * move
				_: changed = false
			if changed:
				_touch()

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
		var list := ""
		for i in names.size():
			list += "%s%s\n" % ["> " if i == current else "   ", names[i]]
		var head := "EDIÇÃO" if edit else "TESTE (poses 1 aberta, 2 agarrar, 3 punho, 4 apontar)"
		label.text = "%s%s\npeça (Q/E):\n%smarca: %s, %s\n\nA marca vale para todas as peças do tipo.\n1 a 5: dedo · esquerdo: arrastar a peça / girar a câmera · direito: deslocar · roda: zoom · Shift: passo fino\nsetas: ao longo do dedo e de lado · PgUp/PgDn: para cima e para baixo · [ ]: tamanho\nZ/X: girar em volta do dedo · C/V e B/N: inclinar\nA: medir de novo · Tab: edição/teste · M: pele transparente · S: salvar · Esc: salvar e sair\n%s" % [
			head, "  [não salvo]" if dirty else "", list, _kind(), _place(), message]


func _initialize() -> void:
	root.size = Vector2i(1280, 800)
	root.add_child(Editor.new())
