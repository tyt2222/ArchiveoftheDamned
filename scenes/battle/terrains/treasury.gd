class_name Treasury
extends ColorRect

# A sala do tesouro em volta da mesa: veludo (shader) e moedas soltas por cima.
# As moedas são empurradas por tudo o que está na mesa. Fica entre a madeira e as cartas.
const SHADER := preload("res://scenes/battle/terrains/treasury.gdshader")
const COIN_SHADER := preload("res://scenes/battle/vfx/coin.gdshader")
const SPREAD_TIME := 1.8 # o ouro cobrindo a mesa
const SPACING := 31.0 # distância média entre as moedas nos montes
const APART := 22.0 # moeda empurrada não para em cima de outra
const SPREAD_SPEED := 70.0
const COIN := 17.0 # raio de uma moeda média
const FACES := 6 # desenhos diferentes de moeda
const SHOVE := 420.0 # velocidade com que a moeda sai de baixo de um objeto
const SLIDE := 55.0 # o máximo que ela ainda escorrega, em pixels por segundo
const FRICTION := 11.0
const CELL := 64.0 # a mesa é dividida em casas para olhar só as moedas por perto
const SCREEN := Rect2(24, 24, 1280, 720) # a parte da sala que aparece; nenhuma moeda sai dela
const EDGE := 6.0

static var _sheet: ImageTexture

var opened := false
var amount := 0.0
# Devolve o que está sobre a mesa, em coordenadas da tela: [centro, meia medida, é redondo].
var items := Callable()

var _material := ShaderMaterial.new()
var _origin: Vector2
var _coins: Array = [] # {at, speed, size, face, depth, cell}, das de baixo para as de cima
var _cells := {} # casa -> moedas que estão nela
var _sliding := {} # moedas ainda em movimento
var _layer := MultiMeshInstance2D.new()
var _coin_material := ShaderMaterial.new()


func _init(area: Rect2, origin: Vector2) -> void:
	position = area.position
	size = area.size
	_origin = origin - area.position
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material.shader = SHADER
	_material.set_shader_parameter("area", area.size)
	_material.set_shader_parameter("origin", _origin)
	material = _material
	visible = false
	_coin_material.shader = COIN_SHADER
	_coin_material.set_shader_parameter("area", area.size)
	_coin_material.set_shader_parameter("origin", _origin)
	_coin_material.set_shader_parameter("faces", float(FACES))
	_layer.material = _coin_material
	_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_layer)
	TerrainPicture.new(self)


# Cunha e espalha as moedas. Chamar ao montar o duelo evita um engasgo quando a sala abre.
func prepare() -> void:
	if _coins.is_empty():
		_scatter()


func _process(delta: float) -> void:
	amount = move_toward(amount, 1.0 if opened else 0.0, delta / SPREAD_TIME)
	visible = amount > 0.0
	if not visible:
		return
	_material.set_shader_parameter("amount", amount)
	_coin_material.set_shader_parameter("reach", amount * 1500.0)
	prepare()
	_move(minf(delta, 1.0 / 30.0))


# Um tapa na mesa faz as moedas saltarem um pouco.
func jolt(strength: float) -> void:
	if not visible:
		return
	for i in _coins.size():
		_coins[i]["speed"] += Vector2.from_angle(randf() * TAU) * randf() * strength * 4.0
		_sliding[i] = true


# Montes nas beiradas e quase nada no meio, onde se joga.
func _scatter() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.008
	var random := RandomNumberGenerator.new()
	random.seed = 11
	var middle := Vector2(size.x * 0.5, size.y * 0.46)
	for row in int(size.y / SPACING) + 1:
		for column in int(size.x / SPACING) + 1:
			var at := Vector2(column, row) * SPACING + Vector2(random.randf_range(-11, 11), random.randf_range(-11, 11))
			var out := ((at - middle) / Vector2(size.x * 0.43, size.y * 0.50)).length() + noise.get_noise_2dv(at) * 0.55
			var chance := smoothstep(0.70, 1.10, out)
			if random.randf() < 0.012:
				chance = 1.0 # uma ou outra perdida no meio
			if random.randf() >= chance:
				continue
			_coins.append({"at": _keep_inside(at), "speed": Vector2.ZERO, "size": COIN * random.randf_range(0.82, 1.16),
					"face": random.randi() % FACES, "depth": random.randf(), "cell": Vector2i.ZERO})
	_coins.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["depth"] < b["depth"])

	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_2D
	many.use_custom_data = true
	many.mesh = _make_quad()
	many.instance_count = _coins.size()
	_layer.multimesh = many
	_layer.texture = _coin_sheet()
	for i in _coins.size():
		var cell := _cell_of(_coins[i]["at"])
		_coins[i]["cell"] = cell
		if not _cells.has(cell):
			_cells[cell] = []
		_cells[cell].append(i)
		_show_coin(i)


# Só olha as moedas nas casas que cada objeto cobre, e as que ainda estão escorregando.
func _move(delta: float) -> void:
	var things: Array = items.call() if items.is_valid() else []
	var moved := {}
	for thing: Array in things:
		var center: Vector2 = thing[0] - position
		var reach: Vector2 = thing[1] + Vector2(COIN, COIN)
		var first := _cell_of(center - reach)
		var last := _cell_of(center + reach)
		for x in range(first.x, last.x + 1):
			for y in range(first.y, last.y + 1):
				for i: int in _cells.get(Vector2i(x, y), []):
					_shove(i, center, thing[1], thing[2], delta, moved)
	var slow := exp(-delta * FRICTION)
	for i: int in _sliding.keys():
		var coin: Dictionary = _coins[i]
		coin["at"] = _keep_inside(coin["at"] + coin["speed"] * delta)
		coin["speed"] *= slow
		moved[i] = true
		_spread(i, delta)
		if (coin["speed"] as Vector2).length_squared() < 9.0:
			coin["speed"] = Vector2.ZERO
			_sliding.erase(i)
	for i: int in moved:
		var coin: Dictionary = _coins[i]
		var cell := _cell_of(coin["at"])
		if cell != coin["cell"]:
			_cells[coin["cell"]].erase(i)
			if not _cells.has(cell):
				_cells[cell] = []
			_cells[cell].append(i)
			coin["cell"] = cell
		_show_coin(i)


# A moeda em movimento escorrega para longe das vizinhas, para não juntar um bolo na frente de quem empurra.
func _spread(i: int, delta: float) -> void:
	var coin: Dictionary = _coins[i]
	var at: Vector2 = coin["at"]
	var home := _cell_of(at)
	var push := Vector2.ZERO
	for x in range(-1, 2):
		for y in range(-1, 2):
			for other: int in _cells.get(home + Vector2i(x, y), []):
				var away: Vector2 = at - _coins[other]["at"]
				var distance := away.length()
				if other != i and distance < APART and distance > 0.1:
					push += away / distance * (1.0 - distance / APART)
	if push != Vector2.ZERO:
		coin["at"] = _keep_inside(at + push.limit_length(1.0) * SPREAD_SPEED * delta)


# Tira a moeda de baixo de um objeto.
func _shove(i: int, center: Vector2, measure: Vector2, round_shape: bool, delta: float, moved: Dictionary) -> void:
	var coin: Dictionary = _coins[i]
	var away: Vector2 = coin["at"] - center
	var grown: float = coin["size"] * 0.8
	var half := measure + Vector2(grown, grown)
	if absf(away.x) >= half.x or absf(away.y) >= half.y:
		return
	var push := Vector2.ZERO
	if round_shape: # sai pelo raio
		var distance := away.length()
		if distance < half.x:
			push = (away / distance if distance > 0.1 else Vector2.RIGHT) * (half.x - distance)
	else: # retângulo: sai pelo lado mais próximo
		var depth := half - away.abs()
		if depth.x < depth.y:
			push = Vector2(depth.x * (1.0 if away.x >= 0.0 else -1.0), 0.0)
		else:
			push = Vector2(0.0, depth.y * (1.0 if away.y >= 0.0 else -1.0))
	if push.length_squared() < 0.04:
		return
	var at: Vector2 = coin["at"]
	var next := _keep_inside(at + push.limit_length(SHOVE * delta))
	if next.is_equal_approx(at):
		return # encostada na borda da tela: fica ali
	coin["at"] = next
	coin["speed"] = push.normalized() * SLIDE # ainda escorrega um pouquinho, sem acumular
	_sliding[i] = true
	moved[i] = true


func _keep_inside(at: Vector2) -> Vector2:
	return at.clamp(SCREEN.position + Vector2(EDGE, EDGE), SCREEN.end - Vector2(EDGE, EDGE))


func _cell_of(at: Vector2) -> Vector2i:
	return Vector2i((at / CELL).floor())


func _show_coin(i: int) -> void:
	var coin: Dictionary = _coins[i]
	var at: Vector2 = coin["at"]
	var wide: float = coin["size"] * 64.0 / 24.0 # a imagem tem margem para a sombra
	_layer.multimesh.set_instance_transform_2d(i, Transform2D(Vector2(wide, 0), Vector2(0, wide), at))
	_layer.multimesh.set_instance_custom_data(i, Color(coin["face"], coin["depth"], at.x, at.y))


# Um quadrado de lado 1, com a imagem em pé.
static func _make_quad() -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# Os desenhos lado a lado numa imagem só, feita uma vez por jogo.
static func _coin_sheet() -> ImageTexture:
	if _sheet == null:
		var sheet := Image.create(128 * FACES, 128, false, Image.FORMAT_RGBA8)
		for i in FACES:
			sheet.blit_rect(_strike_coin(i), Rect2i(0, 0, 128, 128), Vector2i(128 * i, 0))
		sheet.generate_mipmaps()
		_sheet = ImageTexture.create_from_image(sheet)
	return _sheet


# Desenha uma moeda gasta, redonda, com borda alta, cunho no meio e a própria sombra.
static func _strike_coin(variant: int) -> Image:
	var random := RandomNumberGenerator.new()
	random.seed = 100 + variant
	var wear := FastNoiseLite.new()
	wear.seed = variant * 13 + 1
	wear.frequency = 0.045
	var points := 5 + variant % 4 # a figura cunhada muda de moeda para moeda
	var turn := random.randf() * TAU
	var dark := Color(0.27, 0.15, 0.025)
	var mid := Color(0.66, 0.45, 0.09)
	var bright := Color(0.93, 0.74, 0.28)
	var toward_light := Vector2(-0.55, -0.83)
	var image := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var p := Vector2(x - 64, y - 64) / 48.0
			var r := p.length()
			var shadow := (1.0 - smoothstep(0.85, 1.28, (p - Vector2(0.13, 0.2)).length())) * 0.55
			var color := Color(0.04, 0.01, 0.0, shadow)
			if r < 1.02:
				var side := p.normalized().dot(toward_light)
				var tone := 0.50 - p.dot(Vector2(0.55, 0.83)) * 0.16 + wear.get_noise_2d(x, y) * 0.22
				if r > 0.80: # borda: clara do lado da luz, escura do outro
					tone += side * 0.30 + 0.06
				elif r > 0.72: # o sulco antes da borda
					tone -= side * 0.22 + 0.10
				else:
					var spoke := cos((atan2(p.y, p.x) + turn) * points)
					var figure := 0.30 + 0.13 * spoke
					var edge := 1.0 - smoothstep(0.0, 0.07, absf(r - figure))
					tone += edge * (side * 0.24 - 0.05)
					if r < figure:
						tone += 0.07
				var metal := dark.lerp(mid, clampf(tone * 2.0, 0.0, 1.0))
				if tone > 0.5:
					metal = mid.lerp(bright, clampf((tone - 0.5) * 2.0, 0.0, 1.0))
				var inside := 1.0 - smoothstep(0.96, 1.02, r)
				color = color.lerp(Color(metal.r, metal.g, metal.b, 1.0), inside)
			image.set_pixel(x, y, color)
	return image
