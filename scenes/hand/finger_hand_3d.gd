class_name FingerHand3D
extends HandRig3D

# A mão 3D de sempre, com dedos perdidos que ficam fechados em descanso. Quando ela trabalha (pega, aponta ou viaja),
# os dedos abrem, para as animações de sempre valerem inteiras, e voltam a se fechar no fim.
const ORDER := [1, 2, 3, 4, 0] # do indicador ao mínimo, e o polegar por último, como quem fecha um punho
const FOLD := [68.0, 88.0, 55.0] # graus de cada junta de um dedo fechado
const THUMB_FOLD := [26.0, 42.0, 45.0]
const GATHER := 0.85 # quanto os dedos abertos em leque se alinham ao fechar

const AWAY := 70.0 # a esta distância do descanso, a mão está trabalhando

var home := Vector2.ZERO # onde ela descansa
var tease := false # o próximo dedo se encolhe, mostrando qual se fecharia
var _work := 0.0 # 0 em descanso, 1 trabalhando
var _dead := false # os cinco fechados: não abre mais
var _lost := [0.0, 0.0, 0.0, 0.0, 0.0] # quanto cada dedo deve estar dobrado
var _now := [0.0, 0.0, 0.0, 0.0, 0.0]
var _pull := [0.0, 0.0, 0.0, 0.0, 0.0]


func set_life(life: int, resist: int) -> void:
	var damage := 5 * resist - life
	_dead = life <= 0
	for i in 5:
		var part := clampf(float(damage - i * resist) / resist, 0.0, 1.0)
		_lost[ORDER[i]] = 1.12 if part >= 1.0 else part * 0.45 # ferido, ele só se encolhe


func _process(delta: float) -> void:
	var step := minf(delta, 1.0 / 30.0)
	var working := not _dead and (gripping or pointing or position.distance_to(home) > AWAY)
	_work = lerpf(_work, 1.0 if working else 0.0, 1.0 - exp(-step * (14.0 if working else 5.0))) # abre depressa, fecha devagar
	var next := -1
	if tease:
		for f: int in ORDER:
			if _lost[f] < 1.0:
				next = f
				break
	for f in 5:
		var goal: float = maxf(_lost[f], 0.6) if f == next else _lost[f]
		_pull[f] += ((goal - _now[f]) * 160.0 - _pull[f] * 15.0) * step
		_now[f] += _pull[f] * step
	super(delta)


func _bend_finger(f: int, amount: float, sideways: float) -> void:
	var closed: float = _now[f] * (1.0 - _work)
	super(f, amount, sideways)
	if closed > 0.001:
		_fold(f, closed)


# Fecha o dedo reto, no eixo da mão. Os ossos de cada modelo têm o próprio giro, e dobrar por eles entortava o mínimo.
func _fold(f: int, closed: float) -> void:
	var data: Dictionary = profile.joints_3d.data
	var ahead := (_joint(data["medio"][3]) - _joint(data["medio"][0])).normalized() # para onde os dedos apontam
	var back := _joint(data["dorso"]) - (_joint(data["pulso"]) + _joint(data["nos"])) * 0.5
	back = (back - ahead * back.dot(ahead)).normalized() # do dorso para cima
	var along: Array = data[NAMES[f]]
	var direction := (_joint(along[3]) - _joint(along[0])).normalized()
	var flat := (direction - back * direction.dot(back)).normalized()
	var spread := ahead.signed_angle_to(flat, back)
	var gather := Quaternion(back, -spread * (0.6 if f == 0 else GATHER) * minf(closed, 1.0))
	var pull := -back # os dedos dobram para a palma
	var angles := FOLD
	if f == 0:
		# O polegar também atravessa a palma, na direção do mínimo.
		var across := _joint(data["minimo"][0]) - _joint(data["indicador"][0])
		pull = (across.normalized() * 0.7 - back * 0.7).normalized()
		angles = THUMB_FOLD
	var hinge := (gather * flat).cross(pull).normalized()
	var ids: Array = _bone_ids[f]
	var parent := _skeleton.get_bone_parent(ids[0])
	var before := _skeleton.get_bone_global_rest(parent).basis.get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY
	var angle := 0.0
	for j in ids.size():
		angle += deg_to_rad(angles[j]) * closed
		if f > 0:
			# Um dedo curvo no modelo, dobrado, escaparia para o lado: cada junta se alinha por conta própria.
			var piece := _joint(along[j + 1]) - _joint(along[j])
			piece = (piece - back * piece.dot(back)).normalized()
			gather = Quaternion(back, (spread * (-0.35 if f == 4 else 1.0 - GATHER) - ahead.signed_angle_to(piece, back)) * minf(closed, 1.0))
		var pose := Quaternion(hinge, angle) * gather * _skeleton.get_bone_global_rest(ids[j]).basis.get_rotation_quaternion()
		var local := (before.inverse() * pose).normalized()
		_skeleton.set_bone_pose_rotation(ids[j], _skeleton.get_bone_pose_rotation(ids[j]).slerp(local, clampf(closed * 2.5, 0.0, 1.0)))
		before = pose
