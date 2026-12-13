extends SceneTree
## Editor de acessórios da mão 3D (anéis). Você escolhe o acessório e o dedo, posiciona e registra; o jogo usa o que foi registrado.
## Uso: Godot --path magnum_opus -s res://tools/maos/editor_acessorios.gd -- menino
## Lê art/acessorios/*.glb e grava art/maos/<nome>3d/acessorios.json. Um acessório só aparece nos dedos em que foi registrado.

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
	var slots := {} # nome -> dedo -> {"segmento", "pos": Vector3, "rot": Quaternion, "escala"}
	var draft := {} # posição inicial do dedo atual enquanto ainda não foi registrada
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
		_read_file()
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
				slots[name][f] = {"segmento": int(s["segmento"]), "pos": Vector3(s["pos"][0], s["pos"][1], s["pos"][2]) * scale_now,
					"rot": Quaternion(s["rot"][0], s["rot"][1], s["rot"][2], s["rot"][3]), "escala": float(s["escala"]) * scale_now}

	func _save() -> void:
		var out := {"ref": snappedf(_measure(), 0.00001), "itens": {}}
		for name: String in slots:
			if slots[name].is_empty():
				continue
			out["itens"][name] = {}
			for f: String in slots[name]:
				var s: Dictionary = slots[name][f]
				out["itens"][name][f] = {"segmento": s["segmento"], "pos": [snappedf(s["pos"].x, 0.00001), snappedf(s["pos"].y, 0.00001), snappedf(s["pos"].z, 0.00001)],
					"rot": [snappedf(s["rot"].x, 0.00001), snappedf(s["rot"].y, 0.00001), snappedf(s["rot"].z, 0.00001), snappedf(s["rot"].w, 0.00001)],
					"escala": snappedf(s["escala"], 0.00001)}
		var file := FileAccess.open(_path("acessorios.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify(out, " "))
		file.close()
		ref = _measure()
		dirty = false
		message = "salvo em " + _path("acessorios.json")

	# Posição inicial: 70% do primeiro segmento do dedo, com o eixo do anel (Y) ao longo do dedo e o topo (-Z) para o dorso.
	func _default_slot(f: String) -> Dictionary:
		var bone := skeleton.find_bone(f + "_1")
		var next := skeleton.find_bone(f + "_2")
		var rest := skeleton.get_bone_global_rest(bone)
		var frame := rest.basis.orthonormalized().inverse()
		var along := skeleton.get_bone_global_rest(next).origin - rest.origin
		var axis := (frame * along).normalized()
		var turn := Basis(Quaternion(Vector3.UP, axis))
		var dorsum := _joint(joints["dorso"]) - (_joint(joints["pulso"]) + _joint(joints["nos"])) * 0.5
		var local_dorsum := frame * dorsum.normalized()
		var top := turn * Vector3(0, 0, -1)
		var flat_top := (top - axis * top.dot(axis)).normalized()
		var flat_dorsum := (local_dorsum - axis * local_dorsum.dot(axis)).normalized()
		turn = Basis(axis, flat_top.signed_angle_to(flat_dorsum, axis)) * turn
		return {"segmento": 1, "pos": frame * (along * 0.7), "rot": turn.get_rotation_quaternion(), "escala": _measure() / ref * 1.35}

	func _name() -> String:
		return names[current] if not names.is_empty() else ""

	# O slot que as teclas mexem: o registrado ou, enquanto não há, o rascunho (que vira registro ao ser mexido).
	func _slot() -> Dictionary:
		var f: String = FINGERS[finger]
		if slots.get(_name(), {}).has(f):
			return slots[_name()][f]
		if draft.is_empty():
			draft = _default_slot(f)
		return draft

	func _touch() -> void:
		var f: String = FINGERS[finger]
		if not slots.has(_name()):
			slots[_name()] = {}
		if not slots[_name()].has(f):
			slots[_name()][f] = draft
		draft = {}
		dirty = true
		_apply()

	func _refresh() -> void:
		for h in holders:
			h.queue_free()
		holders.clear()
		pieces.clear()
		if names.is_empty():
			return
		var shown: Array = []
		for f in FINGERS:
			if slots.get(_name(), {}).has(f) or f == FINGERS[finger]:
				shown.append(f)
		for f: String in shown:
			var s: Dictionary = slots[_name()][f] if slots.get(_name(), {}).has(f) else _slot_for(f)
			var doc := GLTFDocument.new()
			var state := GLTFState.new()
			doc.append_from_file(ProjectSettings.globalize_path("res://art/acessorios/%s.glb" % _name()), state)
			var piece := doc.generate_scene(state)
			HandRig3D.dress_gems(piece)
			var holder := BoneAttachment3D.new()
			skeleton.add_child(holder)
			holder.bone_idx = skeleton.find_bone("%s_%d" % [f, s["segmento"]])
			holder.add_child(piece)
			holders.append(holder)
			pieces[f] = piece
		_apply()

	func _slot_for(f: String) -> Dictionary:
		if f == FINGERS[finger]:
			return _slot()
		return _default_slot(f)

	func _apply() -> void:
		for f: String in pieces:
			var s: Dictionary = slots[_name()][f] if slots.get(_name(), {}).has(f) else _slot_for(f)
			pieces[f].transform = Transform3D(Basis(s["rot"]).scaled_local(Vector3.ONE * s["escala"]), s["pos"])

	func _piece_screen() -> Vector2:
		var f: String = FINGERS[finger]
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
					var f: String = FINGERS[finger]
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
				var f: String = FINGERS[finger]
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
			draft = {}
			_refresh()
		elif (k == KEY_Q or k == KEY_E) and not event.echo and not names.is_empty():
			current = posmod(current + (1 if k == KEY_E else -1), names.size())
			draft = {}
			_refresh()
		elif k == KEY_ENTER and not event.echo:
			_slot()
			_touch()
			_refresh()
			message = "registrado: %s no dedo %s" % [_name(), FINGERS[finger]]
		elif k == KEY_DELETE and not event.echo:
			if slots.get(_name(), {}).erase(FINGERS[finger]):
				dirty = true
				message = "removido: %s do dedo %s" % [_name(), FINGERS[finger]]
			draft = {}
			_refresh()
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
				if pieces.size() != _count_shown():
					_refresh()

	func _count_shown() -> int:
		var n := 0
		for f in FINGERS:
			if slots.get(_name(), {}).has(f) or f == FINGERS[finger]:
				n += 1
		return n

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
			var where: Array = slots.get(names[i], {}).keys()
			list += "%s%s  [%s]\n" % ["> " if i == current else "   ", names[i], ", ".join(where)]
		var f: String = FINGERS[finger]
		var registered: bool = slots.get(_name(), {}).has(f)
		var head := "EDIÇÃO" if edit else "TESTE (poses 1 aberta, 2 agarrar, 3 punho, 4 apontar)"
		label.text = "%s%s\nacessório (Q/E):\n%sdedo (1 a 5): %s%s\n\nesquerdo: arrastar o anel / girar a câmera · direito: deslocar · roda: zoom · Shift: passo fino\nsetas: ao longo do dedo e de lado · PgUp/PgDn: para cima e para baixo · [ ]: tamanho\nZ/X: girar em volta do dedo · C/V e B/N: inclinar\nEnter: registrar neste dedo · Delete: remover deste dedo · Tab: edição/teste · M: pele transparente · S: salvar · Esc: sair\n%s" % [
			head, "  [não salvo]" if dirty else "", list, f, "  (registrado)" if registered else "  (ainda não registrado: mexa ou aperte Enter)", message]


func _initialize() -> void:
	root.size = Vector2i(1280, 800)
	root.add_child(Editor.new())
