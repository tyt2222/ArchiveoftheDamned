class_name HandRig
extends Node2D

# Mão com esqueleto: a imagem vira uma malha presa a ossos criados por código.
# Para trocar a arte, troque o arquivo e ajuste as juntas abaixo (em pixels da imagem).
const TEXTURE := preload("res://art/maos/npc.png")
const POINTING := preload("res://art/maos/npc_apontando.png") # mesmo enquadramento
const POINT_TIP := Vector2(578, 1625) # ponta do indicador na imagem apontando
const SHADOW := preload("res://scenes/hand/hand_shadow.gdshader")
const SHADOW_OFFSET := Vector2(38, 48) # na tela, com a mão na altura normal
const CELL := 24.0
# Distância do fim do braço até a ponta dos dedos: a mão nunca desce mais que isso.
const ARM_LENGTH := 1635.0
const ARM_BASE := Vector2(440, 150)
const WRIST := Vector2(510, 1060)
const TIP := Vector2(532, 1635) # ponta do dedo médio: é a posição do nó
const FINGERS := [ # base, meio, ponta: polegar, indicador, médio, anelar, mínimo
	[Vector2(668, 1245), Vector2(728, 1298), Vector2(772, 1362)],
	[Vector2(592, 1335), Vector2(622, 1458), Vector2(652, 1598)],
	[Vector2(515, 1352), Vector2(524, 1478), Vector2(532, 1635)],
	[Vector2(434, 1340), Vector2(422, 1452), Vector2(414, 1595)],
	[Vector2(362, 1300), Vector2(326, 1384), Vector2(308, 1495)],
]
const KNUCKLE_BLEND := 55.0
const STIFFNESS := 130.0
const DAMPING := 11.0

var gripping := false
var pointing := false
var height := 1.0 # distância da mesa: afasta a sombra

var _drum := -1.0 # tempo da batucada de dedos em andamento
var _next_drum := 4.0

var _mesh: Polygon2D
var _pointer: Sprite2D
var _dark := ShaderMaterial.new()
var _shadow_mesh: Polygon2D
var _shadow_pointer: Sprite2D
var _bones: Array = [] # dois ossos por dedo: [base, meio]
var _palm: Bone2D
var _sway: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
var _speed: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
var _grip := 0.0
var _grip_speed := 0.0
var _spread := 0.0 # dedos abertos enquanto a mão viaja
var _press := 0.0 # 1 no instante do tapa na mesa, volta a 0
var _body: Node2D
var _last_position := Vector2.ZERO
var _time := 0.0


func _ready() -> void:
	var body := Node2D.new()
	body.position = -TIP
	add_child(body)
	_body = body

	var skeleton := Skeleton2D.new()
	var arm := _add_bone(skeleton, ARM_BASE, Vector2.ZERO, WRIST)
	_palm = _add_bone(arm, WRIST, ARM_BASE, FINGERS[2][0])
	for finger in FINGERS:
		var base := _add_bone(_palm, finger[0], WRIST, finger[1])
		var middle := _add_bone(base, finger[1], finger[0], finger[2])
		_bones.append([base, middle])
	_dark.shader = SHADOW
	_shadow_mesh = _build_mesh()
	_shadow_mesh.material = _dark
	body.add_child(_shadow_mesh)
	_shadow_pointer = Sprite2D.new()
	_shadow_pointer.texture = POINTING
	_shadow_pointer.centered = false
	_shadow_pointer.material = _dark
	body.add_child(_shadow_pointer)
	_mesh = _build_mesh()
	body.add_child(_mesh)
	body.add_child(skeleton)
	_bind(_mesh, skeleton, arm)
	_bind(_shadow_mesh, skeleton, arm)
	_pointer = Sprite2D.new()
	_pointer.texture = POINTING
	_pointer.centered = false
	_pointer.visible = false
	body.add_child(_pointer)
	_last_position = position


func _add_bone(parent: Node, at: Vector2, parent_at: Vector2, end: Vector2) -> Bone2D:
	var bone := Bone2D.new()
	bone.position = at - parent_at
	bone.rest = bone.transform
	bone.set_autocalculate_length_and_angle(false)
	bone.set_length(at.distance_to(end))
	bone.set_bone_angle((end - at).angle())
	parent.add_child(bone)
	return bone


# Grade de triângulos sobre a imagem; células totalmente transparentes ficam de fora.
func _build_mesh() -> Polygon2D:
	var image := TEXTURE.get_image()
	var size := Vector2(TEXTURE.get_size())
	var columns := int(ceil(size.x / CELL))
	var rows := int(ceil(size.y / CELL))
	var points := PackedVector2Array()
	for row in rows + 1:
		for column in columns + 1:
			points.append(Vector2(minf(column * CELL, size.x), minf(row * CELL, size.y)))
	var triangles: Array = []
	for row in rows:
		for column in columns:
			var corner := row * (columns + 1) + column
			var area := Rect2i(Vector2i(points[corner]), Vector2i(points[corner + columns + 2] - points[corner]))
			if image.get_region(area).is_invisible():
				continue
			triangles.append(PackedInt32Array([corner, corner + 1, corner + columns + 2]))
			triangles.append(PackedInt32Array([corner, corner + columns + 2, corner + columns + 1]))
	var mesh := Polygon2D.new()
	mesh.texture = TEXTURE
	mesh.polygon = points
	mesh.uv = points
	mesh.polygons = triangles
	return mesh


# Cada ponto da malha segue o osso mais próximo, com mistura suave nas juntas.
func _bind(mesh: Polygon2D, skeleton: Skeleton2D, arm: Bone2D) -> void:
	var bones: Array = [arm, _palm]
	for pair in _bones:
		bones.append_array(pair)
	var weights: Array = []
	for bone in bones:
		var list := PackedFloat32Array()
		list.resize(mesh.polygon.size())
		weights.append(list)

	for i in mesh.polygon.size():
		var point := mesh.polygon[i]
		var nearest := 0
		var best := INF
		for f in FINGERS.size():
			var distance := minf(_distance(point, FINGERS[f][0], FINGERS[f][1]), _distance(point, FINGERS[f][1], FINGERS[f][2]))
			if distance < best:
				best = distance
				nearest = f
		var finger: Array = FINGERS[nearest]
		var axis: Vector2 = (finger[2] - finger[0]).normalized()
		var along := (point - finger[0] as Vector2).dot(axis)
		var in_finger := smoothstep(-KNUCKLE_BLEND, KNUCKLE_BLEND * 0.5, along) * (1.0 - smoothstep(45.0, 85.0, best))
		var to_middle := smoothstep(-30.0, 30.0, along - finger[0].distance_to(finger[1]))
		var in_arm := 1.0 - smoothstep(WRIST.y - 60.0, WRIST.y + 60.0, point.y)
		weights[0][i] = (1.0 - in_finger) * in_arm
		weights[1][i] = (1.0 - in_finger) * (1.0 - in_arm)
		weights[2 + nearest * 2][i] = in_finger * (1.0 - to_middle)
		weights[3 + nearest * 2][i] = in_finger * to_middle

	mesh.skeleton = mesh.get_path_to(skeleton)
	for b in bones.size():
		mesh.add_bone(skeleton.get_path_to(bones[b]), weights[b])


func _distance(point: Vector2, from: Vector2, to: Vector2) -> float:
	return point.distance_to(Geometry2D.get_closest_point_to_segment(point, from, to))


# Tapa na mesa ao largar uma carta: a mão achata, a sombra encosta e os dedos abrem.
func slap() -> void:
	_press = 1.0
	for f in _speed.size():
		_speed[f] += (f - 2) * 1.8


# Os dedos ficam para trás quando a mão se move e voltam como mola.
func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	_pointer.visible = pointing
	_mesh.visible = not pointing
	_shadow_pointer.visible = pointing
	_shadow_mesh.visible = not pointing
	delta = minf(delta, 1.0 / 30.0)
	_press = move_toward(_press, 0.0, delta * 4.5)
	var hit := sin(_press * PI)
	# A sombra cai sempre para o mesmo lado da tela, mesmo com o braço girado.
	_dark.set_shader_parameter("shift", (SHADOW_OFFSET * height * (1.0 - hit * 0.8)).rotated(-global_rotation) / global_scale.x)
	_time += delta
	var velocity := (position - _last_position) / delta
	_last_position = position
	var drag := clampf(-velocity.rotated(-global_rotation).x * 0.00022, -0.22, 0.22)
	# A garra fecha como mola: passa um pouco do ponto e assenta.
	_grip_speed += (((1.0 if gripping else 0.0) - _grip) * 240.0 - _grip_speed * 19.0) * delta
	_grip += _grip_speed * delta
	_spread = lerpf(_spread, 0.0 if gripping else clampf(velocity.length() / 1400.0, 0.0, 1.0), 1.0 - exp(-delta * 10.0))
	# Parada, a mão respira; encolhe um pouco no tapa. A ponta do dedo não sai do lugar.
	var squash := 1.0 - hit * 0.05
	var breath := Vector2(sin(_time * 0.7) * 10.0, sin(_time * 1.15) * 15.0) * clampf(1.0 - _grip, 0.0, 1.0)
	_body.scale = Vector2.ONE * squash
	_body.position = -TIP * squash + breath
	# De vez em quando, os dedos tamborilam na mesa.
	_next_drum -= delta
	if _next_drum <= 0.0 and not gripping and not pointing:
		_drum = 0.0
		_next_drum = randf_range(5.0, 10.0)
	if _drum >= 0.0:
		_drum += delta
		if _drum > 1.2:
			_drum = -1.0
	for f in _bones.size():
		var idle := sin(_time * 1.6 + f * 0.9) * 0.012
		var target: float = drag * (1.0 + f * 0.12) + idle
		_speed[f] += ((target - _sway[f]) * STIFFNESS - _speed[f] * DAMPING) * delta
		_sway[f] += _speed[f] * delta
		var close: float = (2 - f) * 0.15 * _grip - (2 - f) * 0.09 * _spread # agarra juntando os dedos; viaja com eles abertos
		var tap := 0.0
		if _drum >= 0.0 and f > 0 and not pointing:
			var phase := fmod(_drum, 0.6) - (4 - f) * 0.09
			if phase > 0.0 and phase < 0.18:
				tap = sin(phase / 0.18 * PI)
		var base: Bone2D = _bones[f][0]
		var middle: Bone2D = _bones[f][1]
		base.rotation = _sway[f] * 0.6 + close
		middle.rotation = _sway[f] * 0.8 + close * 1.5
		# O dedo que tamborila (e todos, ao agarrar) encurta: visto de cima, está se dobrando.
		var curl := clampf(_grip, 0.0, 1.0) * (0.04 if f == 0 else 0.09)
		base.scale = Vector2(1.0, 1.0 - tap * 0.1 - curl)
	_palm.rotation = (_sway[2] as float) * 0.25 + sin(_time * 1.1) * 0.008
