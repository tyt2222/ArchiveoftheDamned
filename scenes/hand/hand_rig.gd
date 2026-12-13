class_name HandRig
extends Node2D

# Mão com esqueleto: a imagem vira uma malha presa a ossos criados por código.
# A arte, as juntas e o jeito de se mexer vêm do HandProfile.
const SHADOW := preload("res://scenes/hand/shaders/hand_shadow.gdshader")
const SHADOW_OFFSET := Vector2(38, 48) # na tela, com a mão na altura normal
const SHADOW_LENGTH := 0.5 # fração do deslocamento original: a sombra fica mais colada à mão
const SHADOW_RISE := 0.6 # quanto a altura da mão afasta a sombra (1 era o valor original)
const CELL := 24.0
# Distância do fim do braço até a ponta dos dedos: a mão nunca desce mais que isso.
const ARM_LENGTH := 1635.0
const KNUCKLE_BLEND := 55.0

var profile: HandProfile # definir antes de pôr na árvore
var gripping := false
var pointing := false
var height := 1.0 # distância da mesa: afasta a sombra

var _drum := -1.0 # tempo da batucada de dedos em andamento
var _next_drum := 4.0

var _mesh: Polygon2D
var _pointer: Sprite2D
var _dark := ShaderMaterial.new()
var _lamps: Array = [] # luzes do duelo, em coordenadas de tela: {at, radius, strength, tint}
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
# O que o tique da mão soma neste quadro.
var _turn: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
var _bend: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
var _offset := Vector2.ZERO
var _hop := 0.0 # pulinho: sai da mesa
var _episode_wait := 2.5
var _episode_time := -1.0
var _episode_count := 0
var _tic_turn: Array = [0.0, 0.0, 0.0, 0.0, 0.0] # o tique suavizado
var _tic_bend: Array = [0.0, 0.0, 0.0, 0.0, 0.0]


func _ready() -> void:
	var body := Node2D.new()
	body.position = -profile.tip
	add_child(body)
	_body = body

	var skeleton := Skeleton2D.new()
	var arm := _add_bone(skeleton, profile.arm_base, Vector2.ZERO, profile.wrist)
	_palm = _add_bone(arm, profile.wrist, profile.arm_base, _finger(2)[0])
	for f in 5:
		var finger := _finger(f)
		var base := _add_bone(_palm, finger[0], profile.wrist, finger[1])
		var middle := _add_bone(base, finger[1], finger[0], finger[2])
		_bones.append([base, middle])
	_dark.shader = SHADOW
	_shadow_mesh = _build_mesh()
	_shadow_mesh.material = _dark
	body.add_child(_shadow_mesh)
	_shadow_pointer = Sprite2D.new()
	_shadow_pointer.texture = profile.pointing
	_shadow_pointer.centered = false
	_shadow_pointer.material = _dark
	body.add_child(_shadow_pointer)
	_mesh = _build_mesh()
	body.add_child(_mesh)
	body.add_child(skeleton)
	_bind(_mesh, skeleton, arm)
	_bind(_shadow_mesh, skeleton, arm)
	_pointer = Sprite2D.new()
	_pointer.texture = profile.pointing
	_pointer.centered = false
	_pointer.visible = false
	body.add_child(_pointer)
	_last_position = position


# Base, meio e ponta do dedo `f`.
func _finger(f: int) -> PackedVector2Array:
	return profile.joints.slice(f * 3, f * 3 + 3)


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
	var image := profile.texture.get_image()
	var size := Vector2(profile.texture.get_size())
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
	mesh.texture = profile.texture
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
		for f in 5:
			var joint := _finger(f)
			var distance := minf(_distance(point, joint[0], joint[1]), _distance(point, joint[1], joint[2]))
			if distance < best:
				best = distance
				nearest = f
		var finger := _finger(nearest)
		var axis: Vector2 = (finger[2] - finger[0]).normalized()
		var along := (point - finger[0]).dot(axis)
		var in_finger := smoothstep(-KNUCKLE_BLEND, KNUCKLE_BLEND * 0.5, along) * (1.0 - smoothstep(45.0, 85.0, best))
		var to_middle := smoothstep(-30.0, 30.0, along - finger[0].distance_to(finger[1]))
		var in_arm := 1.0 - smoothstep(profile.wrist.y - 60.0, profile.wrist.y + 60.0, point.y)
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
# Luzes do duelo, as mesmas que iluminam a mesa (a HandRig3D usa para iluminar o modelo).
func set_lamps(points: Array) -> void:
	_lamps = points


func slap() -> void:
	_press = 1.0
	for f in _speed.size():
		_speed[f] += (f - 2) * 1.8 * profile.slap_force


# Os dedos ficam para trás quando a mão se move e voltam como mola.
func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	var show_pointer := pointing and profile.pointing != null
	_pointer.visible = show_pointer
	_mesh.visible = not show_pointer
	_shadow_pointer.visible = show_pointer
	_shadow_mesh.visible = not show_pointer
	delta = minf(delta, 1.0 / 30.0)
	_press = move_toward(_press, 0.0, delta * 4.5)
	var hit := sin(_press * PI)
	_time += delta
	_run_tic(delta)
	# A sombra cai sempre para o mesmo lado da tela, mesmo com o braço girado.
	_dark.set_shader_parameter("shift", global_transform.affine_inverse().basis_xform(SHADOW_OFFSET * SHADOW_LENGTH * (1.0 + (height + _hop - 1.0) * SHADOW_RISE) * (1.0 - minf(hit * 0.8 * profile.slap_force, 1.0))))
	var velocity := (position - _last_position) / delta
	_last_position = position
	var drag := clampf(-velocity.rotated(-global_rotation).x * 0.00022, -0.22, 0.22)
	# A garra fecha como mola: passa um pouco do ponto e assenta.
	_grip_speed += (((1.0 if gripping else 0.0) - _grip) * 240.0 - _grip_speed * 19.0) * delta
	_grip += _grip_speed * delta
	_spread = lerpf(_spread, 0.0 if gripping else clampf(velocity.length() / 1400.0, 0.0, 1.0), 1.0 - exp(-delta * 10.0))
	# Parada, a mão respira; encolhe um pouco no tapa. A ponta do dedo não sai do lugar.
	var squash := (1.0 - hit * 0.05 * profile.slap_force) * (1.0 + _hop * 0.05)
	var calm := clampf(1.0 - _grip, 0.0, 1.0)
	var breath := Vector2(sin(_time * profile.breath_rate.x) * profile.breath.x, sin(_time * profile.breath_rate.y) * profile.breath.y)
	var shiver := Vector2(sin(_time * 47.0), sin(_time * 61.0 + 1.0)) * profile.tremor
	_body.scale = Vector2.ONE * squash
	_body.position = -profile.tip * squash + (breath + _offset) * calm + shiver
	# De vez em quando, os dedos tamborilam na mesa.
	_next_drum -= delta
	if _next_drum <= 0.0 and profile.drum_every.y > 0.0 and not gripping and not pointing:
		_drum = 0.0
		_next_drum = randf_range(profile.drum_every.x, profile.drum_every.y)
	if _drum >= 0.0:
		_drum += delta
		if _drum > 1.2:
			_drum = -1.0
	var free := 0.0 if pointing else calm # o tique para quando a mão tem o que fazer
	for f in _bones.size():
		var limp: bool = f == profile.limp_finger
		var idle := sin(_time * 1.6 + f * 0.9) * 0.012
		var target: float = drag * (1.0 + f * 0.12) + idle + (0.1 if limp else 0.0)
		var stiffness := profile.finger_stiffness * (0.15 if limp else 1.0)
		var damping := profile.finger_damping * (0.3 if limp else 1.0)
		_speed[f] += ((target - _sway[f]) * stiffness - _speed[f] * damping) * delta
		_sway[f] += _speed[f] * delta
		var close: float = (2 - f) * 0.15 * _grip - (2 - f) * 0.09 * _spread # agarra juntando os dedos; viaja com eles abertos
		var tap := 0.0
		if _drum >= 0.0 and f > 0 and not pointing:
			var phase := fmod(_drum, 0.6) - (4 - f) * 0.09
			if phase > 0.0 and phase < 0.18:
				tap = sin(phase / 0.18 * PI)
		var base: Bone2D = _bones[f][0]
		var middle: Bone2D = _bones[f][1]
		base.rotation = _sway[f] * 0.6 + close + _turn[f] * free
		middle.rotation = _sway[f] * 0.8 + close * 1.5 + _turn[f] * 0.8 * free
		# O dedo que tamborila (e todos, ao agarrar) encurta: visto de cima, está se dobrando.
		var curl := clampf(_grip, 0.0, 1.0) * (0.04 if f == 0 else 0.09)
		base.scale = Vector2(1.0, 1.0 - tap * 0.1 - curl - _bend[f] * free)
	_palm.rotation = (_sway[2] as float) * 0.25 + sin(_time * 1.1) * 0.008


# ---- tiques: o que cada mão faz sozinha ----


func _run_tic(delta: float) -> void:
	_turn.fill(0.0)
	_bend.fill(0.0)
	_offset = Vector2.ZERO
	_hop = 0.0
	# O tique só roda com a mão parada: viajando, levantada, agarrando, apontando ou batendo na mesa, ele para.
	var traveling := (position - _last_position).length() / maxf(delta, 0.001) > 40.0
	if traveling or absf(height - 1.0) > 0.12 or gripping or pointing or _press > 0.01:
		_episode_time = -1.0
	else:
		_run_style(delta)
	# O que o tique pede vai sendo alcançado, sem saltos: um dedo que sobe ou desce de vez não "teletransporta".
	var follow := 1.0 - exp(-delta * 9.0)
	for f in 5:
		_tic_turn[f] = lerpf(_tic_turn[f], _turn[f], follow)
		_tic_bend[f] = lerpf(_tic_bend[f], _bend[f], follow)
		_turn[f] = _tic_turn[f]
		_bend[f] = _tic_bend[f]


func _run_style(delta: float) -> void:
	match profile.style:
		&"menino":
			_tic_menino(delta)
		&"generico":
			_tic_generico(delta)
		&"gatuno":
			_tic_gatuno(delta)
		&"faminto":
			_tic_faminto()
		&"desenterrado":
			_tic_desenterrado(delta)
		&"nobre":
			_tic_nobre(delta)
		&"quill":
			_tic_quill(delta)
		&"mercenaria":
			_tic_mercenaria(delta)


# Avanço (0 a 1) de um gesto que se repete de tempos em tempos; -1 entre um e outro.
func _episode(delta: float, wait_min: float, wait_max: float, duration: float) -> float:
	if _episode_time < 0.0:
		_episode_wait -= delta
		if _episode_wait > 0.0:
			return -1.0
		_episode_wait = randf_range(wait_min, wait_max)
		_episode_time = 0.0
		_episode_count += 1
	_episode_time += delta
	if _episode_time >= duration:
		_episode_time = -1.0
		return -1.0
	return _episode_time / duration


# Não para quieto: os dedos se mexem um de cada vez e a mão dá dois pulinhos.
func _tic_menino(delta: float) -> void:
	for f in range(1, 5):
		_turn[f] = pow(maxf(0.0, sin(_time * 7.0 - f * 1.7)), 3.0) * 0.08
		_bend[f] = pow(maxf(0.0, sin(_time * 5.3 + f * 2.4)), 6.0) * 0.11
	var hop := _episode(delta, 2.0, 4.0, 0.7)
	if hop >= 0.0:
		_hop = absf(sin(hop * TAU)) * 0.9
		_offset.y = -_hop * 40.0


# Sem pressa, de tempos em tempos faz uma coisa só: tamborila o indicador na mesa (três batidas) ou gira o polegar sobre
# o anelar, mexendo no anel.
func _tic_generico(delta: float) -> void:
	var act := _episode(delta, 2.0, 4.5, 2.4)
	if act < 0.0:
		return
	var envelope := sin(act * PI)
	if _episode_count % 2 == 1:
		var tap := pow(absf(sin(act * PI * 3.0)), 2.0) * envelope
		_bend[1] = tap * 0.32
		_offset.y = tap * 8.0
	else:
		var circle := sin(act * TAU * 2.0)
		_turn[0] = circle * 0.25 * envelope
		_bend[0] = (0.16 + 0.1 * circle) * envelope
		_bend[3] = 0.09 * envelope


# Rola os dedos em onda, como quem gira uma moeda, e às vezes escorrega a mão para o seu lado.
func _tic_gatuno(delta: float) -> void:
	var rolling := smoothstep(-0.2, 0.5, sin(_time * 1.3))
	for f in 5:
		_bend[f] = maxf(0.0, sin(_time * 7.0 - f * 0.9)) * 0.12 * rolling
		_turn[f] = cos(_time * 7.0 - f * 0.9) * 0.045 * rolling
	var slide := _episode(delta, 5.0, 9.0, 1.7)
	if slide >= 0.0:
		_offset = Vector2(80, 170) * pow(sin(slide * PI), 2.0)


# Fecha a mão como garra, devagar, sem nunca parar de tremer.
func _tic_faminto() -> void:
	var claw := pow(maxf(0.0, sin(_time * 2.1)), 4.0)
	for f in 5:
		_turn[f] = (2 - f) * 0.13 * claw + sin(_time * 38.0 + f * 2.0) * 0.012
		_bend[f] = claw * 0.14
	_offset.y = -claw * 35.0


# Parada como quem espera a presa; de vez em quando o indicador aperta um gatilho que não está lá.
func _tic_mercenaria(delta: float) -> void:
	var squeeze := _episode(delta, 2.5, 5.0, 0.55)
	if squeeze >= 0.0:
		var pull := minf(squeeze / 0.12, 1.0 - squeeze)
		_bend[1] = pull * 0.3
		_turn[1] = -pull * 0.05
		_offset.y = pull * 9.0


# Um dedo se contrai de repente e relaxa devagar.
func _tic_desenterrado(delta: float) -> void:
	var twitch := _episode(delta, 1.2, 3.5, 0.45)
	if twitch >= 0.0:
		var f: int = [1, 4, 2, 0][_episode_count % 4]
		var snap := minf(twitch / 0.1, 1.0 - twitch)
		_turn[f] = (0.28 if f > 2 else -0.28) * snap
		_bend[f] = 0.16 * snap


# Mestre paciente: de vez em quando junta o polegar e o indicador como quem segura uma pena e escreve no ar,
# deslizando a mão de leve de um lado para o outro.
func _tic_quill(delta: float) -> void:
	var write := _episode(delta, 3.0, 6.0, 1.6)
	if write >= 0.0:
		var ease := sin(write * PI)
		_bend[0] = ease * 0.18
		_bend[1] = ease * 0.12
		_turn[1] = sin(write * TAU * 3.0) * 0.05 * ease
		_offset = Vector2(sin(write * TAU * 3.0) * 14.0, 0.0) * ease


# O mínimo sempre erguido; entediado, bate um dedo de cada vez, sem pressa.
func _tic_nobre(delta: float) -> void:
	_turn[4] = 0.17
	_bend[4] = 0.1
	var tap := _episode(delta, 1.8, 3.0, 0.9)
	if tap >= 0.0:
		var f := 3 - _episode_count % 3
		_bend[f] = sin(tap * PI) * 0.14
