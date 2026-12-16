class_name HandRig3D
extends HandRig

# Mão com modelo 3D e esqueleto próprio. Fala com o resto do jogo como a HandRig: posição, giro, escala,
# gripping, pointing, height e slap(). O modelo é desenhado num SubViewport transparente e a imagem entra
# no lugar da malha 2D, com a mesma sombra. O movimento (mola, agarrar, tique, respiração) vem da HandRig.
# A câmera tem perspectiva e a mão fica inclinada (o braço sobe para perto da câmera); a altura sobe de
# verdade, o tapa a achata na mesa e as luzes do duelo (lâmpada, velas) iluminam o modelo.
const VIEW_SIZE := Vector2i(760, 1194)
const RENDER_SCALE := 1.5 # pixels de arte por pixel da imagem 3D
# Onde cai a ponta do dedo médio na imagem, em pixels de arte.
const TIP := Vector2(572.6, 1683.0)
# Tamanho de referência: largura da palma (indicador a mínimo) mais comprimento do dedo médio. O modelo do Faminto
# mede 0.3692 e entra na escala 0.986. Os outros modelos são normalizados por essa medida, para todas as mãos terem o
# mesmo tamanho na tela; só HandProfile.model_scale foge disso (criança, mulher).
const REF_LENGTH := 0.3692
const REF_SCALE := 0.986
const WORLD_HEIGHT := 1.1 # altura do quadro, em unidades do modelo, no plano da ponta dos dedos
const DISTANCE := 1.8 # da câmera até a ponta dos dedos: menor, mais perspectiva
const TILT := -0.4 # inclinação em repouso, em radianos
const LIGHT_HEIGHT := 0.5 # altura das luzes sobre a mão, em unidades do modelo
const NAMES: Array[StringName] = [&"polegar", &"indicador", &"medio", &"anelar", &"minimo"]
const CURL := {"_1": 55.0, "_2": 75.0, "_3": 45.0}
const THUMB_CURL := {"_1": 5.0, "_2": 45.0, "_3": 40.0}
# Pegada de pinça na borda da carta: o indicador e o médio ficam mais abertos para segurá-la com o polegar;
# o anelar e o mínimo se recolhem.
const PINCH := [0.8, 0.4, 0.45, 0.72, 0.82]
const FAN_SIGN := 1.0 # sentido do giro que alinha um dedo aberto
const SIDEWAYS := -1.0 # sentido do balanço lateral dos dedos
const MAX_LAMPS := 4
const WARM := Color(1.0, 0.82, 0.58)
const GEM := preload("res://scenes/hand/shaders/hand_gem.gdshader")
const SKIN := preload("res://scenes/hand/shaders/hand_skin.gdshader")
const NAIL := preload("res://scenes/hand/shaders/hand_nail.gdshader")
const GOLD := preload("res://scenes/hand/shaders/hand_gold.gdshader")
const OUTLINE := preload("res://scenes/hand/shaders/hand_outline.gdshader")
const OUTLINE_PIXELS := 1.4 # espessura do contorno na tela do jogo (1280 x 720)
const OUTLINE_3D := preload("res://scenes/hand/shaders/hand_outline_3d.gdshader")
const SHADOW_3D := preload("res://scenes/hand/shaders/hand_shadow_3d.gdshader")
const STAGE_TILT := 0.45 # na mesa 3D o braço sobe, longe dos dedos, em radianos
const STAGE_LAMP_HEIGHT := 0.5

var _skeleton: Skeleton3D
var _pieces := {} # acessório -> o modelo dele na mão
var _view: SubViewport
var _sharp := Quality.sharpness() # a imagem da mão tem este tanto dos pontos do visual completo
var _camera: Camera3D
var _pivot := Node3D.new() # fica na ponta do dedo médio: inclinar e subir a mão gira em torno dela
var _bone_ids: Array = [] # por dedo: os três ossos
var _point := 0.0
var _dummies: Array = []
var _omnis: Array = []
var _outline := ShaderMaterial.new()
var _units := 1.0 # pixels de arte por unidade do modelo, no plano da ponta
var _axis := Vector3.DOWN # direção do antebraço aos dedos, no espaço do modelo
var _fan: Array = [0.0, 0.0, 0.0, 0.0, 0.0] # quanto cada dedo se abre em relação ao dedo médio, em radianos
var _stage: TableStage # a mesa 3D do duelo: a mão vive no mundo dela, não numa imagem
var _anchor: Node3D # onde a ponta do dedo médio está na mesa 3D
var _tilt := TILT
var _stage_omnis: Array = []
var _model_size := 1.0
var _outline_mat := ShaderMaterial.new()


func _ready() -> void:
	profile = profile.duplicate()
	if profile.vary:
		HandVariant.apply(profile)
	profile.tip = TIP
	_body = Node2D.new()
	_body.position = -profile.tip
	add_child(_body)
	# A HandRig espera estes nós no _process; aqui eles não desenham nada.
	_mesh = Polygon2D.new()
	_shadow_mesh = Polygon2D.new()
	_pointer = Sprite2D.new()
	_shadow_pointer = Sprite2D.new()
	_palm = Bone2D.new()
	_dummies.append_array([_mesh, _shadow_mesh, _pointer, _shadow_pointer, _palm])
	for f in 5:
		var pair := [Bone2D.new(), Bone2D.new()]
		_bones.append(pair)
		_dummies.append_array(pair)
	_dark.shader = SHADOW
	_dark.set_shader_parameter("radius", 16.0 * _sharp)
	_dark.set_shader_parameter("sharp", _sharp)
	_dark.set_shader_parameter("arm_fade", 0.4) # o modelo é só um pedaço de braço: a sombra dele não pode mostrar onde acaba

	_view = SubViewport.new()
	_view.size = Vector2i(VIEW_SIZE * _sharp)
	_view.transparent_bg = true
	_view.own_world_3d = true
	_view.msaa_3d = Quality.msaa(Viewport.MSAA_2X)
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_setup_stage()
	if _stage != null:
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	_camera = Camera3D.new()
	_camera.fov = rad_to_deg(2.0 * atan(WORLD_HEIGHT * 0.5 / DISTANCE))
	_camera.position = Vector3(0.0, 0.0, DISTANCE)
	_camera.far = 10.0
	_view.add_child(_camera)
	var world := WorldEnvironment.new()
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color(0.5, 0.46, 0.42)
	air.ambient_light_energy = 0.55
	# Céu só para o reflexo dos metais (o fundo continua transparente): faixa quente no horizonte, escuro em volta.
	var glow := ProceduralSkyMaterial.new()
	glow.sky_top_color = Color(0.12, 0.09, 0.07)
	glow.sky_horizon_color = Color(1.0, 0.84, 0.6)
	glow.sky_curve = 0.12
	glow.ground_horizon_color = Color(0.95, 0.78, 0.55)
	glow.ground_bottom_color = Color(0.06, 0.045, 0.035)
	glow.ground_curve = 0.1
	glow.sun_angle_max = 25.0
	glow.sky_energy_multiplier = 1.5
	glow.ground_energy_multiplier = 1.2
	var sky := Sky.new()
	sky.sky_material = glow
	air.sky = sky
	air.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	world.environment = air
	_view.add_child(world)
	for i in MAX_LAMPS:
		var omni := OmniLight3D.new()
		omni.omni_range = 4.0
		omni.light_energy = 0.0
		_view.add_child(omni)
		_omnis.append(omni)

	var model: Node3D = profile.model.instantiate()
	_pivot.add_child(model)
	(_anchor if _stage != null else _view).add_child(_pivot)
	_skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	for name in NAMES:
		var ids: Array = []
		for j in 3:
			var id := _skeleton.find_bone("%s_%d" % [name, j + 1])
			if id >= 0:
				ids.append(id)
		_bone_ids.append(ids)
	_place_model(model)
	if _stage != null:
		_dress_stage(model)
	_measure_fan()
	dress_gems(model)
	_tint_skin(model)
	_attach_accessories()

	for pass_index in (0 if _stage != null else 2):
		var picture := Sprite2D.new()
		picture.texture = _view.get_texture()
		picture.centered = false
		picture.scale = Vector2.ONE * RENDER_SCALE / _sharp
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		if pass_index == 0:
			picture.material = _dark
		else:
			_outline.shader = OUTLINE
			picture.material = _outline
		_body.add_child(picture)
	_last_position = position
	if profile.strings:
		_attach_strings()


# Na mesa 3D (TableStage com câmera sentada) o modelo da mão fica no mundo dela, com altura, luz e sombra de verdade.
func _setup_stage() -> void:
	var parent := get_viewport().get_parent() if get_viewport() != null else null
	if not (parent is TableStage and TableStage.SEATED):
		return
	_stage = parent
	_tilt = STAGE_TILT
	_anchor = Node3D.new()
	_stage.add_child(_anchor)
	for i in MAX_LAMPS:
		var omni := OmniLight3D.new()
		omni.light_energy = 0.0
		_stage.add_child(omni)
		_stage_omnis.append(omni)


# Pixels da mesa por unidade do modelo, quando a mão vive na mesa 3D (0 fora dela).
func stage_unit() -> float:
	return _units * absf(global_transform.get_scale().x) if _stage != null else 0.0


# O contorno e a sombra entram como camadas extras de cada malha do modelo.
func _dress_stage(model: Node3D) -> void:
	_pivot.position.x = 0.0
	_pivot.position.y = 0.0
	_model_size = model.transform.basis.get_scale().x
	_outline_mat.shader = OUTLINE_3D
	var shadow := ShaderMaterial.new()
	shadow.shader = SHADOW_3D
	_outline_mat.next_pass = shadow
	for node in model.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_overlay = _outline_mat
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# Cada quadro: a âncora vai para onde a mão está na mesa (a posição, o giro e o tamanho da mão 2D) e o contorno acompanha a escala.
func _sync_stage() -> void:
	var per_unit := _units * absf(global_transform.get_scale().x) # pixels da mesa por unidade do modelo
	var to_world := Basis(Vector3.RIGHT, Vector3(0.0, 0.0, -1.0), Vector3.UP) # imagem de cima -> mundo da mesa
	var spin := Basis(Vector3.UP, -global_rotation)
	_anchor.global_transform = Transform3D(spin * to_world * Basis.from_scale(Vector3.ONE * per_unit),
			Vector3(global_position.x - 640.0, 0.0, global_position.y - 360.0))
	_anchor.visible = is_visible_in_tree()
	_outline_mat.set_shader_parameter("width", OUTLINE_PIXELS / maxf(per_unit * _model_size, 0.001))


# As luzes do duelo (em pixels da mesa) viram luzes 3D acima do tampo.
func _light_stage() -> void:
	var per_unit := _units * absf(global_transform.get_scale().x)
	var scored: Array = []
	for lamp in _lamps:
		var local: Vector2 = global_transform.affine_inverse() * (lamp["at"] as Vector2)
		var reach: float = lamp["radius"] * absf(scale.x)
		scored.append([lamp.get("strength", 1.0) / (1.0 + local.length() * absf(scale.x) / maxf(reach, 1.0)), lamp])
	scored.sort_custom(func(a, b): return a[0] > b[0])
	for i in MAX_LAMPS:
		var omni: OmniLight3D = _stage_omnis[i]
		if i >= scored.size() or not is_visible_in_tree():
			omni.light_energy = 0.0
			continue
		var at: Vector2 = scored[i][1]["at"]
		omni.position = Vector3(at.x - 640.0, STAGE_LAMP_HEIGHT * per_unit, at.y - 360.0)
		omni.omni_range = 4.0 * per_unit
		omni.light_color = scored[i][1].get("tint", WARM)
		omni.light_energy = scored[i][0] * 1.6


# Fios de marionete (HandProfile.strings): objetos 3D presos aos pontos marcados em tools/maos/editor_fios.gd, que ficam em
# fios.json ao lado das juntas. Sobem até fora do quadro.
func _attach_strings() -> void:
	var path: String = profile.joints_3d.resource_path.get_base_dir().path_join("fios.json")
	if not FileAccess.file_exists(path):
		return
	var strings := HandStrings3D.new()
	strings.setup(self, _skeleton, JSON.parse_string(FileAccess.get_file_as_string(path)).get("pontos", []))
	(_anchor if _stage != null else _view).add_child(strings)


# Acessórios (HandProfile.accessories: {"name": "anel_ouro", "finger": &"anelar"}; os de pulso usam &"pulso"). A marca de cada lugar vem do
# acessorios.json ao lado das juntas da mão, feito à mão em tools/maos/editor_acessorios.gd. Os valores são do osso do
# dedo e do tamanho da mão em que foram posicionados ("ref"); em outra mão eles acompanham a proporção.
func _attach_accessories() -> void:
	if profile.accessories.is_empty():
		return
	var slots := HandVariant.load_slots(profile)
	if slots.is_empty():
		return
	var data: Dictionary = profile.joints_3d.data
	var palm := _joint(data["indicador"][0]).distance_to(_joint(data["minimo"][0]))
	var ratio := (palm + _joint(data["medio"][0]).distance_to(_joint(data["medio"][3]))) / float(slots.get("ref", REF_LENGTH))
	for item: Dictionary in profile.accessories:
		var slot: Dictionary = slots.get("itens", {}).get(HandVariant.kind_of(item["name"]), {}).get(String(item["finger"]), {})
		var bone := _skeleton.find_bone(slot.get("osso", ""))
		if bone < 0:
			continue
		var rot: Array = slot["rot"]
		var pos: Array = slot["pos"]
		var piece: Node3D = (load("res://art/acessorios/%s.glb" % item["name"]) as PackedScene).instantiate()
		piece.transform = Transform3D(Basis(Quaternion(rot[0], rot[1], rot[2], rot[3])).scaled_local(Vector3.ONE * float(slot["escala"]) * ratio), Vector3(pos[0], pos[1], pos[2]) * ratio)
		dress_gems(piece)
		var holder := BoneAttachment3D.new()
		_skeleton.add_child(holder)
		holder.bone_idx = bone
		holder.add_child(piece)
		_pieces[StringName(item["name"])] = piece


# Um pulo rápido da peça, para mostrar que foi ela que agiu.
func nudge_accessory(id: StringName) -> void:
	var piece: Node3D = _pieces.get(id)
	if piece == null:
		return
	var rest: Vector3 = piece.get_meta("rest", piece.scale)
	piece.set_meta("rest", rest)
	piece.scale = rest * 1.35
	piece.create_tween().tween_property(piece, "scale", rest, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _tint_skin(model: Node3D) -> void:
	if profile.skin_tint == Color.WHITE and profile.skin_look.is_empty():
		return
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_node: MeshInstance3D = node
		for surface in mesh_node.mesh.get_surface_count():
			var source := mesh_node.mesh.surface_get_material(surface)
			if source is BaseMaterial3D and mesh_node.get_surface_override_material(surface) == null and not profile.skin_look.is_empty():
				var skin := ShaderMaterial.new()
				skin.shader = NAIL if source.resource_name == "unha" else SKIN
				skin.set_shader_parameter("albedo_texture", (source as BaseMaterial3D).albedo_texture)
				skin.set_shader_parameter("tone", profile.skin_look["tone"])
				skin.set_shader_parameter("rough", profile.skin_look.get("rough", 0.5))
				skin.set_shader_parameter("contrast", profile.skin_look.get("contrast", 1.0))
				skin.set_shader_parameter("specular", profile.skin_look.get("specular", 0.3))
				mesh_node.set_surface_override_material(surface, skin)
			elif source is BaseMaterial3D and mesh_node.get_surface_override_material(surface) == null:
				var tinted := source.duplicate() as BaseMaterial3D
				tinted.albedo_color = profile.skin_tint
				mesh_node.set_surface_override_material(surface, tinted)


# As joias dos anéis (superfícies "gema" do modelo) ganham um shader próprio, com a textura do modelo.
static func dress_gems(model: Node3D) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_node: MeshInstance3D = node
		for surface in mesh_node.mesh.get_surface_count():
			var source := mesh_node.mesh.surface_get_material(surface)
			if source == null or not [&"gema", &"ouro", &"prata"].has(StringName(source.resource_name)):
				continue
			var gem := ShaderMaterial.new()
			gem.shader = GEM if source.resource_name == "gema" else GOLD
			if source.resource_name == "prata":
				gem.set_shader_parameter("gold", Color(0.84, 0.87, 0.92))
				gem.set_shader_parameter("richness", 0.35)
				gem.set_shader_parameter("roughness", 0.22)
				gem.set_shader_parameter("glint", Color(0.85, 0.92, 1.0))
			if source is BaseMaterial3D:
				gem.set_shader_parameter("albedo_texture", (source as BaseMaterial3D).albedo_texture)
			mesh_node.set_surface_override_material(surface, gem)


# Vista de cima, como a arte 2D: dedos para baixo, dorso para a câmera, polegar do lado direito (o modelo
# precisa ser de mão direita, aberta). A orientação sai das juntas do modelo (o ponto "dorso"). A ponta
# do dedo médio cai em TIP e o fim do braço sai do quadro, qualquer que seja a perspectiva.
func _place_model(model: Node3D) -> void:
	var data: Dictionary = profile.joints_3d.data
	var elbow := _joint(data["cotovelo"])
	var tip := _joint(data["medio"][3])
	var down := (tip - elbow).normalized()
	_axis = down
	var up := -down
	var toward := _joint(data["dorso"]) - (_joint(data["pulso"]) + _joint(data["nos"])) * 0.5
	var back := (toward - up * toward.dot(up)).normalized()
	var orient := Basis(up.cross(back), up, back).transposed()
	var focal := VIEW_SIZE.y * 0.5 / tan(deg_to_rad(_camera.fov) * 0.5) # pixels a uma unidade de distância
	var tip_px := TIP / RENDER_SCALE
	_units = focal / DISTANCE * RENDER_SCALE
	_pivot.position = Vector3((tip_px.x - VIEW_SIZE.x * 0.5) * DISTANCE / focal, (VIEW_SIZE.y * 0.5 - tip_px.y) * DISTANCE / focal, 0.0)
	var palm := _joint(data["indicador"][0]).distance_to(_joint(data["minimo"][0]))
	var finger := _joint(data["medio"][0]).distance_to(tip)
	var size := REF_SCALE * profile.model_scale * REF_LENGTH / (palm + finger)
	# O aumento (model_scale) cresce a partir do meio da mão, para a ponta avançar na mesa e o braço não sair mais da tela.
	var anchor := tip.lerp(_joint(data["pulso"]), 0.5)
	var base_size := size / profile.model_scale
	model.transform = Transform3D(orient.scaled(Vector3.ONE * size), orient * ((anchor - tip) * base_size - anchor * size))
	_pivot.rotation.x = _tilt
	# A ponta do indicador estendido, para o resto do jogo saber onde está o cano.
	var reach := orient * (_joint(data["indicador"][3]) - tip) * size
	profile.point_tip = TIP + Vector2(reach.x, -reach.y) * _units


# Em repouso, os dedos do modelo podem estar abertos em leque. Mede o desvio de cada um em relação ao dedo médio, no
# plano da palma, para o agarrar poder alinhá-los (HandProfile.close_fingers).
func _measure_fan() -> void:
	var data: Dictionary = profile.joints_3d.data
	var dorsum := (_joint(data["dorso"]) - (_joint(data["pulso"]) + _joint(data["nos"])) * 0.5).normalized()
	var reference := _joint(data["medio"][3]) - _joint(data["medio"][0])
	reference = (reference - dorsum * reference.dot(dorsum)).normalized()
	for f in range(1, 5):
		var along: Array = data[NAMES[f]]
		var direction := _joint(along[3]) - _joint(along[0])
		direction = (direction - dorsum * direction.dot(dorsum)).normalized()
		_fan[f] = reference.signed_angle_to(direction, dorsum)


func _joint(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])


func _exit_tree() -> void:
	for node in [_anchor] + _stage_omnis:
		if is_instance_valid(node):
			node.queue_free()
	for node in _dummies:
		if is_instance_valid(node):
			node.free()
	_dummies.clear()


func _process(delta: float) -> void:
	super._process(delta)
	if delta <= 0.0 or _skeleton == null:
		return
	delta = minf(delta, 1.0 / 30.0)
	var free := 0.0 if pointing else clampf(1.0 - _grip, 0.0, 1.0)
	var hit := sin(_press * PI)
	_point = lerpf(_point, 1.0 if pointing else 0.0, 1.0 - exp(-delta * 12.0))
	for f in 5:
		var tap := 0.0
		if _drum >= 0.0 and f > 0 and not pointing:
			var phase := fmod(_drum, 0.6) - (4 - f) * 0.09
			if phase > 0.0 and phase < 0.18:
				tap = sin(phase / 0.18 * PI)
		var amount: float = clampf(_grip, 0.0, 1.15) * PINCH[f]
		amount += _bend[f] * free * 2.5 + tap * 0.35 + absf(_sway[f]) * 0.3
		var held := 0.85 if f == 0 else 1.0
		amount = lerpf(amount, 0.0 if f == 1 else held, _point)
		amount *= (1.0 - hit * 0.6) * profile.curl_limit * (profile.finger_limits[f] if profile.finger_limits.size() == 5 else 1.0)
		var sideways: float = (2 - f) * 0.15 * _grip - (2 - f) * 0.09 * _spread + _sway[f] * 0.6 + _turn[f] * free
		if profile.close_fingers > 0.0:
			# Dedos abertos em leque: no lugar de juntar de leve, alinha com o médio ao agarrar e ao apontar.
			var closed := clampf(maxf(_grip, _point), 0.0, 1.0) * profile.close_fingers
			closed = maxf(closed, profile.straighten * (1.0 - _spread))
			sideways = lerpf(sideways, _fan[f] * FAN_SIGN + _sway[f] * 0.6 + _turn[f] * free, closed)
		_bend_finger(f, amount, sideways * SIDEWAYS)
	if _point > 0.001:
		_straighten(1)
	# A mão sobe de verdade (fica maior e mais plana) e o tapa a derruba na mesa.
	var lift := maxf(height - 1.0, 0.0) + _hop
	_pivot.position.z = lift * 0.12 - hit * 0.06
	_pivot.rotation.x = _tilt * (1.0 - clampf(lift * 0.25, 0.0, 0.5)) * (1.0 - hit * 0.7) * clampf(height, 0.0, 1.0)
	_light_hand()
	if _stage != null:
		_sync_stage()
	_outline.set_shader_parameter("width", OUTLINE_PIXELS * _sharp / (RENDER_SCALE * absf(global_transform.get_scale().x)))


func _bend_finger(f: int, amount: float, sideways: float) -> void:
	var curls: Dictionary = THUMB_CURL if f == 0 else CURL
	var suffixes := ["_1", "_2", "_3"]
	for j in _bone_ids[f].size():
		var bone: int = _bone_ids[f][j]
		var rest := _skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
		var turn := Quaternion(Vector3.BACK, sideways) if j == 0 else Quaternion.IDENTITY
		_skeleton.set_bone_pose_rotation(bone, rest * turn * Quaternion(Vector3.RIGHT, -deg_to_rad(curls[suffixes[j]] * amount)))


# Cada luz do duelo vira uma luz 3D acima da mão, na mesma direção em que está na tela.
func _light_hand() -> void:
	if _stage != null:
		_light_stage()
		return
	var to_hand := global_transform.affine_inverse()
	var scored: Array = []
	for lamp in _lamps:
		var local: Vector2 = to_hand * (lamp["at"] as Vector2)
		var reach: float = lamp["radius"] * absf(scale.x)
		var weight: float = lamp.get("strength", 1.0) / (1.0 + local.length() * absf(scale.x) / maxf(reach, 1.0))
		scored.append([weight, local, lamp])
	scored.sort_custom(func(a, b): return a[0] > b[0])
	for i in MAX_LAMPS:
		var omni: OmniLight3D = _omnis[i]
		if i >= scored.size():
			omni.light_energy = 0.0
			continue
		var local: Vector2 = scored[i][1]
		var tint: Color = scored[i][2].get("tint", WARM)
		omni.position = _pivot.position + Vector3(local.x / _units, -local.y / _units, LIGHT_HEIGHT)
		omni.light_color = tint
		omni.light_energy = scored[i][0] * 1.6


# O indicador, ao apontar, fica reto na direção do antebraço: a mão do modelo tem os dedos levemente abertos e
# dobrados, e só estender os ossos deixava o dedo torto.
func _straighten(f: int) -> void:
	var ids: Array = _bone_ids[f]
	for j in ids.size():
		var bone: int = ids[j]
		var parent := _skeleton.get_bone_parent(bone)
		var parent_pose := _skeleton.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
		var parent_rest := _skeleton.get_bone_global_rest(parent).basis if parent >= 0 else Basis.IDENTITY
		var rest_global := _skeleton.get_bone_global_rest(bone)
		var along: Vector3
		if j + 1 < ids.size():
			along = _skeleton.get_bone_global_rest(ids[j + 1]).origin - rest_global.origin
		else:
			along = rest_global.origin - _skeleton.get_bone_global_rest(ids[j - 1]).origin
		var local_along := (parent_rest * _skeleton.get_bone_rest(bone).basis).inverse() * along.normalized()
		var current := parent_pose * Basis(_skeleton.get_bone_pose_rotation(bone))
		var turn := Quaternion(current * local_along, _axis)
		var straight := (parent_pose.inverse() * Basis(turn) * current).get_rotation_quaternion()
		_skeleton.set_bone_pose_rotation(bone, _skeleton.get_bone_pose_rotation(bone).slerp(straight, _point))
