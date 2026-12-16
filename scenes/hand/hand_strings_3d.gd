class_name HandStrings3D
extends Node3D

# Os fios do Marionetista, como objetos 3D dentro do mesmo mundo da mão: cada fio nasce num ponto do modelo (marcado em
# tools/maos/editor_fios.gd) e sobe até fora do quadro, onde estaria a entidade que move a mão. Só enfeite: balançam
# com o movimento da mão, mas não puxam nada.

const STAGE_TOP := 640.0 # na mesa 3D, a altura (em pixels) onde os fios somem, perto do teto
const POINTS := 14 # pontos por fio
const SIDES := 6 # lados do tubo
const RADIUS := 0.003 # espessura, em unidades do modelo
const TOP := 1.9 # altura (em unidades do quadro) onde os fios terminam, bem acima do alto da imagem
const GATHER := 0.92 # quanto os fios se juntam lá em cima (0 = todos no mesmo ponto, 1 = retos)
const SPRING := 38.0 # a mola que traz o fio de volta ao prumo
const DRAG := 5.5 # o amortecimento dessa mola
const LIFT := 0.07 # o quanto o fio se adianta para a câmera ao sair do ponto, para não atravessar o modelo
const LIFT_SPAN := 0.07 # em quanta subida ele chega a esse avanço
const REACH := 0.3 # o quanto um fio pode se afastar do prumo, em unidades do modelo
const INERTIA := 0.9 # quanto os fios ficam para trás quando a mão anda na tela

var _rig: HandRig3D
var _skeleton: Skeleton3D
var _anchors: Array = [] # {"bone": int, "pos": Vector3 (no espaço do osso)}
var _strings: Array = []
var _mesh := ImmediateMesh.new()
var _last_screen := Vector2.ZERO
var _started := false
var _u := 1.0 # na mesa 3D o mundo é em pixels: quantos pixels vale uma unidade do modelo
var _on_table := false
var _time := 0.0


func setup(rig: HandRig3D, skeleton: Skeleton3D, points: Array) -> void:
	_rig = rig
	_skeleton = skeleton
	for point in points:
		var bone := skeleton.find_bone(String(point["osso"]))
		if bone >= 0:
			_anchors.append({"bone": bone, "pos": Vector3(point["pos"][0], point["pos"][1], point["pos"][2])})


func _ready() -> void:
	var holder := MeshInstance3D.new()
	holder.mesh = _mesh
	holder.top_level = true
	holder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.94, 0.93, 0.9)
	material.roughness = 0.55 # sem brilho próprio: a luz da mesa é que dá o volume e a sombra
	material.metallic_specular = 0.6
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	holder.material_override = material
	add_child(holder)


func _anchor_world(i: int) -> Vector3:
	var a: Dictionary = _anchors[i]
	return _skeleton.global_transform * (_skeleton.get_bone_global_pose(a["bone"]) * a["pos"])


func _process(delta: float) -> void:
	if _rig == null or _anchors.is_empty() or delta <= 0.0:
		return
	delta = clampf(delta, 0.004, 1.0 / 30.0)
	_time += delta
	_on_table = _rig.stage_unit() > 0.0
	_u = _rig.stage_unit() if _on_table else 1.0
	# A mão anda pela tela, mas dentro do quadro 3D ela fica parada: os fios ficam para trás pelo mesmo tanto.
	var shift := Vector3.ZERO
	var screen := _rig.global_position
	if _started:
		var scale := maxf(absf(_rig.global_transform.get_scale().x), 0.01) * _rig._units
		var moved := (screen - _last_screen) / scale
		shift = (Vector3(moved.x, 0.0, moved.y) * scale if _on_table else Vector3(moved.x, -moved.y, 0.0)) * INERTIA
	_last_screen = screen
	var world: Array = []
	var mean_x := 0.0
	for i in _anchors.size():
		world.append(_anchor_world(i))
		mean_x += world[i].x
	mean_x /= _anchors.size()
	while _strings.size() < _anchors.size():
		_strings.append({"p": PackedVector3Array(), "sway": Vector3.ZERO, "speed": Vector3.ZERO})
	for i in _anchors.size():
		var from: Vector3 = world[i]
		var to := Vector3(mean_x + (from.x - mean_x) * GATHER, STAGE_TOP if _on_table else TOP, from.z)
		_step(_strings[i], from, to, shift, delta, i)
	_started = true
	_rebuild()


func _step(string: Dictionary, from: Vector3, to: Vector3, shift: Vector3, delta: float, index: int) -> void:
	# Cada fio é uma curva da mão ao alto; o meio dele balança numa mola, empurrada quando a mão anda e por uma brisa leve.
	var sway: Vector3 = string["sway"]
	var speed: Vector3 = string["speed"]
	sway -= shift
	speed += (-sway * SPRING - speed * DRAG) * delta
	sway += speed * delta
	if sway.length() > REACH * _u:
		sway = sway.normalized() * REACH * _u
	string["sway"] = sway
	string["speed"] = speed
	var breeze := Vector3(sin(_time * 0.9 + index * 0.2), 0.0, cos(_time * 0.7 + index * 0.25)) * 0.02 * _u
	var points := PackedVector3Array()
	for k in POINTS:
		var along := float(k) / (POINTS - 1)
		var bulge := sin(PI * along)
		var rise := along * from.distance_to(to)
		var lift := Vector3.ZERO if _on_table else Vector3(0.0, 0.0, LIFT * (1.0 - exp(-rise / LIFT_SPAN)))
		# Um fio de verdade nunca é uma reta: tem uma barriga leve para um lado e uma ondulação que corre por ele.
		var bow := Vector3(cos(0.6 + index * 0.1), 0.0, sin(0.6 + index * 0.1)) * 0.035 * _u * bulge
		var wave := Vector3(sin(_time * 1.3 + along * 9.0 + index * 0.25), 0.0, cos(_time * 1.1 + along * 7.0 + index * 0.2)) * 0.008 * _u * bulge
		points.append(from.lerp(to, along) + lift + bow + wave + (sway + breeze) * bulge)
	string["p"] = points


func _rebuild() -> void:
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for string in _strings:
		var points: PackedVector3Array = string["p"]
		if points.size() != POINTS:
			continue
		var rings: Array = []
		var normals: Array = []
		for k in POINTS:
			var along := (points[mini(k + 1, POINTS - 1)] - points[maxi(k - 1, 0)]).normalized()
			var side := along.cross(Vector3.FORWARD)
			if side.length() < 0.01:
				side = along.cross(Vector3.RIGHT)
			side = side.normalized()
			var up := along.cross(side).normalized()
			var ring := PackedVector3Array()
			var ring_normals := PackedVector3Array()
			for s in SIDES:
				var angle := TAU * s / SIDES
				var out := side * cos(angle) + up * sin(angle)
				ring.append(points[k] + out * RADIUS * _u)
				ring_normals.append(out)
			rings.append(ring)
			normals.append(ring_normals)
		for k in POINTS - 1:
			for s in SIDES:
				var n := (s + 1) % SIDES
				for corner in [[k, s], [k + 1, s], [k + 1, n], [k, s], [k + 1, n], [k, n]]:
					_mesh.surface_set_normal(normals[corner[0]][corner[1]])
					_mesh.surface_add_vertex(rings[corner[0]][corner[1]])
	_mesh.surface_end()
