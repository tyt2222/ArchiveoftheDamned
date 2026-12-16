class_name MapTable
extends Node3D

# A mesa do mapa em 3D: a folha comprida, as velas dos dois lados e a câmera de quem está sentado, que sobe e desce.
const WOOD := preload("res://art/fundo/mesa_repete.png")
const PAPER := preload("res://art/mapa/folha.png")
const RELIEF := preload("res://art/mapa/folha_relevo.png")
const SHEET := preload("res://scenes/map/map_sheet.gdshader")
const FLAME := preload("res://scenes/map/candle_flame.gdshader")
const CANDLE := preload("res://art/velas/vela.glb")
const UNIT := 100.0 # pontos do desenho da folha por unidade da mesa
const EYE := Vector3(0.0, 17.2, 9.8) # a câmera, em relação ao ponto da folha que ela acompanha
const AIM := Vector3(0.0, 0.0, -0.6)
const REST := 0.13 # altura em que o pires assenta, logo acima do papel
const BASE := 0.493 # do meio do modelo da vela até o fundo do pires
const SAUCER := 0.46 # raio do pires
const WICK := Vector3(0.009, 0.398, -0.011) # a ponta do pavio no modelo
# Cada vela: x a partir da beira da folha (negativo = à esquerda), z a partir do meio, altura e giro.
const CANDLES := [[-1.6, 12.5, 3.6, 0.4], [1.5, 6.5, 4.2, 2.1], [-1.7, 1.0, 4.2, 3.6], [1.5, -6.5, 3.6, 5.0], [-1.0, -11.8, 4.2, 1.2], [0.8, -13.6, 3.2, 4.0]]

var camera := Camera3D.new()
var _half: Vector2 # metade da folha
var _candles: Array
var _eye: Vector3
var _aim: Vector3
var _lights: Array = []
var _homes: Array = []
var _time := 0.0
var _at := 0.0
var side := 0.0 # quanto a câmera está para o lado; só a mesa do menu usa
var _goal := 0.0
var _pace := 7.0
var _shadows := true
var _power := 0.4 # força de cada vela por unidade de altura


func _init(sheet: SubViewport, half := MapSheet.SIZE / UNIT / 2, candles := CANDLES, eye := EYE, aim := AIM) -> void:
	_half = half
	_candles = candles
	_eye = eye
	_aim = aim
	_build_wood()
	var page := MeshInstance3D.new()
	page.mesh = _page()
	var material := ShaderMaterial.new()
	material.shader = SHEET
	material.set_shader_parameter("paper", PAPER)
	material.set_shader_parameter("relief", RELIEF)
	material.set_shader_parameter("ink", sheet.get_texture())
	page.material_override = material
	add_child(page)
	for candle in _candles:
		_build_candle(_place(candle), candle[2], candle[3])
	var room := Environment.new()
	room.background_mode = Environment.BG_COLOR
	room.background_color = Color.BLACK
	room.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	room.ambient_light_color = Color(0.75, 0.66, 0.62)
	room.ambient_light_energy = 0.3
	room.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	camera.environment = room
	camera.fov = 42.0
	add_child(camera)


func _ready() -> void:
	fit_quality()
	camera.look_at_from_position(_eye, _aim) # já no lugar, para o to_screen valer desde o começo


# Cada vela com sombra é uma passada a mais na mesa inteira. Abaixo da qualidade alta elas iluminam todas juntas, com a luz
# acertada para a folha ficar do mesmo tom.
func fit_quality() -> void:
	camera.make_current()
	_shadows = Quality.level == Quality.HIGH
	_power = 0.4 if _shadows else 0.88
	camera.environment.ambient_light_color = Color(0.75, 0.66, 0.62) if _shadows else Color(0.75, 0.6, 0.48)
	camera.environment.ambient_light_energy = 0.3 if _shadows else 0.35
	for i in _lights.size():
		_lights[i].shadow_enabled = _shadows
		_lights[i].light_color = Color(1.0, 0.83, 0.66) if _shadows else Color(1.0, 0.68, 0.444)
		_lights[i].omni_attenuation = 1.15 if _shadows else 0.69
		_lights[i].position = _homes[i]


# ---- a câmera ----


# Leva a câmera até a altura da folha em que `spot` fica bem à vista. `pace`: quanto maior, mais depressa.
func show_spot(spot: Vector2, pace := 7.0) -> void:
	_goal = _limit(spot.y / UNIT - _half.y - 2.6)
	_pace = pace


func jump_to(spot: Vector2) -> void:
	show_spot(spot)
	_at = _goal


func scroll(amount: float) -> void:
	_goal = _limit(_goal + amount)
	_pace = 7.0


func _limit(at: float) -> float:
	return clampf(at, -_half.y + 8.2, _half.y - 6.2)


# Onde um ponto da folha aparece na tela.
func to_screen(spot: Vector2) -> Vector2:
	return point_to_screen(Vector3(spot.x / UNIT - _half.x, 0.05, spot.y / UNIT - _half.y))


# Onde um ponto qualquer da mesa aparece na tela.
func point_to_screen(point: Vector3) -> Vector2:
	var at := camera.unproject_position(point)
	return at * Vector2(1280, 720) / get_viewport().get_visible_rect().size # a mesa pode estar numa imagem menor


func _process(delta: float) -> void:
	_time += delta
	_at = lerpf(_at, _goal, 1.0 - exp(-delta * _pace))
	camera.look_at_from_position(_eye + Vector3(side, 0, _at), _aim + Vector3(side, 0, _at))
	for i in _lights.size():
		var beat := i * 17.3
		_lights[i].light_energy = _power * _candles[i][2] * (1.0 + sin(_time * 7.3 + beat) * 0.05 + sin(_time * 12.7 + beat * 2.0) * 0.035 + sin(_time * 2.1 + beat) * 0.05)
		if not _shadows:
			continue
		_lights[i].position = _homes[i] + Vector3(sin(_time * 3.1 + beat), 0, cos(_time * 2.3 + beat)) * 0.07


# ---- a mesa ----


func _build_wood() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_texture = WOOD
	wood.albedo_color = Color(1.25, 1.2, 1.15)
	wood.uv1_scale = Vector3(4.11 * 130 / 90, 9.28, 1)
	wood.uv1_offset = Vector3(4.11 * (1 - 130 / 90.0) / 2, 0, 0) # o meio da mesa mostra sempre o mesmo veio
	wood.roughness = 0.55
	wood.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var top := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(130, 110)
	top.mesh = plane
	top.material_override = wood
	add_child(top)


func _place(candle: Array) -> Vector3:
	return Vector3(signf(candle[0]) * _half.x + candle[0], 0, candle[1])


# O papel não é liso: tem dobras e as beiradas levantam, menos perto das velas, onde o pires pesa.
func _page() -> ArrayMesh:
	var bumps := FastNoiseLite.new()
	bumps.frequency = 0.11
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var across := 60
	var down := 110
	for j in down + 1:
		for i in across + 1:
			var uv := Vector2(float(i) / across, float(j) / down)
			var p := (uv * 2.0 - Vector2.ONE) * _half
			var edge := minf(_half.x - absf(p.x), _half.y - absf(p.y))
			var curl := pow(clampf(1.0 - edge / 1.9, 0, 1), 2.0) * (0.55 + 0.55 * bumps.get_noise_2d(p.x * 2.0 + 40, p.y * 2.0))
			var height := maxf(curl, 0) + 0.10 - 0.10 * absf(sin(uv.y * 5.0 * PI)) + 0.10 * (bumps.get_noise_2d(p.x, p.y) + 0.5)
			for candle in _candles:
				var spot := _place(candle)
				height *= smoothstep(0.35, 1.9, p.distance_to(Vector2(spot.x, spot.z)) - SAUCER * candle[2])
			tool.set_uv(uv)
			tool.add_vertex(Vector3(p.x, 0.05 + height, p.y))
	for j in down:
		for i in across:
			var a := j * (across + 1) + i
			for corner in [a, a + 1, a + across + 1, a + 1, a + across + 2, a + across + 1]:
				tool.add_index(corner)
	tool.generate_normals()
	tool.generate_tangents()
	return tool.commit()


func _build_candle(spot: Vector3, height: float, turn: float) -> void:
	var candle := CANDLE.instantiate() as Node3D
	candle.transform = Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * height), spot + Vector3(0, BASE * height + REST, 0))
	var mesh: MeshInstance3D = candle.find_children("*", "MeshInstance3D", true, false)[0]
	var wax: StandardMaterial3D = mesh.mesh.surface_get_material(0).duplicate()
	wax.emission_enabled = true # a cera deixa passar um pouco da luz
	wax.emission_texture = wax.albedo_texture
	wax.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	wax.emission = Color(0.30, 0.17, 0.09)
	mesh.material_override = wax
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(candle)
	_build_shadow(spot, height)
	var wick := candle.transform * WICK
	var flame := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 5.0 * height / 4.0
	flame.mesh = quad
	var fire := ShaderMaterial.new()
	fire.shader = FLAME
	fire.set_shader_parameter("seed", turn)
	flame.material_override = fire
	flame.position = wick
	flame.extra_cull_margin = 4.0
	add_child(flame)
	var light := OmniLight3D.new()
	light.position = wick + Vector3(0, 2.2, 0)
	light.light_color = Color(1.0, 0.83, 0.66)
	light.omni_range = 21.0
	light.omni_attenuation = 1.15
	light.shadow_enabled = true # as beiradas do papel fazem sombra; a própria vela não, para não escurecer a folha
	light.shadow_bias = 0.08
	light.shadow_blur = 2.0
	add_child(light)
	_lights.append(light)
	_homes.append(light.position)


# A sombra macia embaixo do pires.
func _build_shadow(spot: Vector3, height: float) -> void:
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.set_color(0, Color(0, 0, 0, 0.85))
	fade.gradient.set_color(1, Color(0, 0, 0, 0))
	fade.gradient.set_offset(0, 0.62)
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(0.5, 0.5)
	fade.fill_to = Vector2(1.0, 0.5)
	var material := StandardMaterial3D.new()
	material.albedo_texture = fade
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var shadow := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * height * 1.25
	shadow.mesh = plane
	shadow.material_override = material
	shadow.position = spot + Vector3(0.12, REST * 0.75, 0.18)
	add_child(shadow)
