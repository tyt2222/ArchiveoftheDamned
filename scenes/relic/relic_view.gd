class_name RelicView
extends Control

# Uma relíquia em 3D num quadro transparente: na mesa, na ficha de escolha e no mapa.
const TILT := 0.6 # o quanto se vê de cima
const REST := 0.45 # o giro em que ela fica parada

var spinning := false
var _turn := REST
var _pivot := Node3D.new()
var _view := SubViewport.new()


func _init(id: StringName, side: float, spin := false) -> void:
	size = Vector2.ONE * side
	pivot_offset = size / 2
	spinning = spin
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.size = Vector2i.ONE * int(side * 2.0)
	_view.transparent_bg = true
	_view.own_world_3d = true
	_view.msaa_3d = Quality.msaa(Viewport.MSAA_4X)
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if spin else SubViewport.UPDATE_ONCE
	add_child(_view)
	_view.add_child(_air())
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = Vector3(-50, -35, 0)
	lamp.light_color = Color(1.0, 0.92, 0.8)
	lamp.light_energy = 1.25
	_view.add_child(lamp)
	_view.add_child(_pivot)
	var piece := model(id)
	_pivot.add_child(piece)
	var bounds := bounds_of(piece)
	piece.position = -bounds.get_center()
	var camera := Camera3D.new()
	camera.fov = 28.0
	camera.near = 0.01
	camera.position.z = bounds.size.length() * 1.75
	_view.add_child(camera)
	_place()
	var picture := TextureRect.new()
	picture.texture = _view.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.size = size
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)


static func model(id: StringName) -> Node3D:
	var piece: Node3D = (load("res://art/acessorios/%s.glb" % id) as PackedScene).instantiate()
	HandRig3D.dress_gems(piece)
	return piece


static func bounds_of(piece: Node3D) -> AABB:
	var bounds := AABB()
	for node in piece.find_children("*", "MeshInstance3D", true, false):
		bounds = bounds.merge((node as MeshInstance3D).get_aabb())
	return bounds


func _process(delta: float) -> void:
	if spinning:
		_turn += delta * 0.6
		_place()


# O eixo do dedo fica em pé, com a frente da peça para quem olha, e ela gira em volta dele.
func _place() -> void:
	_pivot.basis = Basis(Vector3.RIGHT, TILT) * Basis(Vector3.UP, PI + _turn)


# Horizonte quente e o resto escuro, como na mão: é o que o metal reflete.
func _air() -> WorldEnvironment:
	var glow := ProceduralSkyMaterial.new()
	glow.sky_top_color = Color(0.12, 0.09, 0.07)
	glow.sky_horizon_color = Color(1.0, 0.84, 0.6)
	glow.ground_horizon_color = Color(0.95, 0.78, 0.55)
	glow.ground_bottom_color = Color(0.06, 0.045, 0.035)
	var sky := Sky.new()
	sky.sky_material = glow
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color(0, 0, 0, 0)
	air.sky = sky
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color(0.62, 0.55, 0.5)
	air.ambient_light_energy = 0.7
	air.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var world := WorldEnvironment.new()
	world.environment = air
	return world
