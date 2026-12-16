class_name CardStrings
extends Node2D

# Os fios do Marionetista nas suas cartas: tubos 3D brancos, do mesmo material e da mesma luz dos fios da mão, que descem
# do alto da tela até o topo de cada carta presa. Uma câmera reta cobre a mesa e a imagem entra por cima das cartas.
# Não dá para cortá-los: a carta presa passa para o lado dele (quem decide é o duelo).

const POINTS := 18
const SIDES := 6
const RADIUS := 1.5 # espessura, em pixels da mesa
const HANG := Vector2(640.0, -80.0) # de onde eles pendem, acima da tela

var _scene: BattleScene
var _time := 0.0
var _drop := {} # Vector2i(lado, gaveta) -> quanto do fio já desceu (0 a 1)
var _hold := {} # as que esperam a mão chegar ou a carta ser puxada
var _mesh := ImmediateMesh.new()
var _holder := MeshInstance3D.new()
var _view := SubViewport.new()
var _picture := TextureRect.new()


func _init(scene: BattleScene) -> void:
	_scene = scene


func _ready() -> void:
	var view := _view
	view.size = Vector2i(1280, 720)
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Quality.msaa(Viewport.MSAA_2X)
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 720.0
	camera.position = Vector3(0.0, 0.0, 600.0)
	camera.far = 1500.0
	view.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35.0, -25.0, 0.0)
	sun.light_energy = 1.0
	sun.light_color = Color(1.0, 0.86, 0.66)
	view.add_child(sun)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.5, 0.46, 0.42)
	world.environment.ambient_light_energy = 0.8
	view.add_child(world)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.94, 0.93, 0.9)
	material.roughness = 0.55
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_holder.mesh = _mesh
	_holder.material_override = material
	view.add_child(_holder)
	var picture := _picture
	picture.visible = false
	picture.texture = view.get_texture()
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.size = Vector2(1280, 720)
	add_child(picture)


# A mão ainda está a caminho: o fio dessa gaveta sua não aparece.
func hold(lane: int) -> void:
	hold_spot(Vector2i(BattleManager.PLAYER, lane))


func release(lane: int) -> void:
	release_spot(Vector2i(BattleManager.PLAYER, lane))


func hold_spot(spot: Vector2i) -> void:
	_hold[spot] = true
	_drop.erase(spot)


# A mão chegou: o fio começa a descer.
func release_spot(spot: Vector2i) -> void:
	_hold.erase(spot)


# Tem fio: a sua carta presa, esperando ser puxada, e qualquer carta que já é dele para sempre.
func _shown(spot: Vector2i) -> bool:
	var creature := _scene.battle.board.get_creature(spot.x, spot.y)
	if creature == null or _hold.has(spot):
		return false
	if not (creature.tied or (spot.x == BattleManager.PLAYER and creature.strung >= 0)):
		return false
	for event: Dictionary in _scene._effects:
		if (event["kind"] == &"prende" or event["kind"] == &"leva") and (event["to"] == spot or event["from"] == spot):
			return false
	return true


func _spots() -> Array:
	var spots: Array = []
	for side in 2:
		for lane in Board.LANES:
			spots.append(Vector2i(side, lane))
	return spots


func _process(delta: float) -> void:
	_time += delta
	for spot in _spots():
		if _shown(spot):
			_drop[spot] = minf(float(_drop.get(spot, 0.0)) + delta * 2.2, 1.0)
		else:
			_drop.erase(spot)
	_rebuild()


# O fio da carta: do alto até o meio dela, com uma barriga que balança.
func line(spot: Vector2i) -> PackedVector2Array:
	var card := _scene._lane_center(spot.x, spot.y)
	var top := Vector2(HANG.x + (card.x - HANG.x) * 0.4, HANG.y)
	var reach := float(_drop.get(spot, 0.0))
	var points := PackedVector2Array()
	for i in POINTS:
		var t := i / float(POINTS - 1) * reach
		points.append(top.lerp(card, t) + Vector2(sin(_time * 1.4 + t * 5.0 + spot.y * 2.1 + spot.x) * 9.0 * sin(PI * t), 0.0))
	return points


func _rebuild() -> void:
	_mesh.clear_surfaces()
	var begun := false
	for spot in _spots():
		if not _shown(spot) or float(_drop.get(spot, 0.0)) <= 0.02:
			continue
		var centers: Array = []
		for point in line(spot):
			centers.append(Vector3(point.x - 640.0, 360.0 - point.y, 0.0))
		if not begun:
			_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			begun = true
		var rings: Array = []
		for k in centers.size():
			var along: Vector3 = (centers[mini(k + 1, centers.size() - 1)] - centers[maxi(k - 1, 0)]).normalized()
			var side := along.cross(Vector3.BACK).normalized()
			var up := along.cross(side).normalized()
			var ring: Array = []
			for s in SIDES:
				var angle := TAU * s / SIDES
				ring.append(side * cos(angle) + up * sin(angle))
			rings.append(ring)
		for k in centers.size() - 1:
			for s in SIDES:
				var n := (s + 1) % SIDES
				for corner in [[k, s], [k + 1, s], [k + 1, n], [k, s], [k + 1, n], [k, n]]:
					var out: Vector3 = rings[corner[0]][corner[1]]
					_mesh.surface_set_normal(out)
					_mesh.surface_add_vertex(centers[corner[0]] + out * RADIUS)
	if begun:
		_mesh.surface_end()
	if begun != _picture.visible: # sem fio nenhum, a imagem nem é desenhada
		_picture.visible = begun
		_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if begun else SubViewport.UPDATE_DISABLED
