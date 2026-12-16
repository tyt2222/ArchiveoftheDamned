class_name Garden
extends ColorRect

# O jardim que toma a mesa enquanto o Jardim está em jogo. Fica entre a madeira e as cartas.
const SHADER := preload("res://scenes/battle/terrains/garden.gdshader")
const SPREAD_TIME := 2.0 # o jardim crescendo ou murchando
const FLOWERS := 26 # espalhadas pelas bordas
const BLOOM_FLOWERS := 9 # em volta de uma carta curada
const BLOOM_LIFE := 2.4
const PETALS := [Color("d9cdb0"), Color("b9737a"), Color("9d8ab0"), Color("d2a34c")]
const AMBIENT := preload("res://audio/ambiente_jardim.ogg")
const AMBIENT_DB := -17.0 # pássaros e vento ao longe
const CELL := 64 # lado de cada desenho na folha de flores
const DRAWN := 23.0 # raio com que a flor é desenhada ali

static var _sheet: ImageTexture # uma flor de cada cor e número de pétalas, e a sombra no fim

var growing := false
var amount := 0.0

var _material := ShaderMaterial.new()
var _flowers: Array = [] # {at, size, petals, color, turn, wait}
var _blooms: Array = [] # o mesmo, mais age
var _time := 0.0
var _top := Control.new() # onde as flores são desenhadas
var _ambient := AmbientLoop.new(AMBIENT, AMBIENT_DB)


func _init(area: Rect2, origin: Vector2) -> void:
	position = area.position
	size = area.size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material.shader = SHADER
	_material.set_shader_parameter("area", area.size)
	_material.set_shader_parameter("origin", origin - area.position)
	material = _material
	visible = false
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.size = area.size
	_top.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_top.draw.connect(_draw_flowers)
	add_child(_top)
	add_child(_ambient)
	TerrainPicture.new(self)
	_plant()


# Sempre os mesmos lugares: perto das bordas, em pequenos grupos.
func _plant() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	while _flowers.size() < FLOWERS:
		var at := Vector2(rng.randf_range(40, size.x - 40), rng.randf_range(40, size.y - 40))
		if ((at - size / 2) * Vector2(0.82, 1.30)).length() < 430.0:
			continue
		for i in rng.randi_range(1, 3):
			var near := at + Vector2(rng.randf_range(-26, 26), rng.randf_range(-22, 22))
			_flowers.append(_flower(near, rng.randf_range(5.0, 9.0), rng))


func _flower(at: Vector2, radius: float, rng: RandomNumberGenerator) -> Dictionary:
	return {"at": at, "size": radius, "petals": rng.randi_range(5, 6),
			"color": rng.randi_range(0, PETALS.size() - 1), "turn": rng.randf() * TAU, "wait": rng.randf()}


# Flores brotam em volta de uma carta que acabou de ser curada.
func bloom(at: Vector2, half: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in BLOOM_FLOWERS:
		var angle := TAU * i / BLOOM_FLOWERS + rng.randf_range(-0.25, 0.25)
		var spot := at - position + Vector2(cos(angle), sin(angle)) * (half + Vector2(10, 10)) * rng.randf_range(0.95, 1.2)
		var flower := _flower(spot, rng.randf_range(6.0, 9.5), rng)
		flower["age"] = -rng.randf() * 0.35
		_blooms.append(flower)


func _process(delta: float) -> void:
	amount = move_toward(amount, 1.0 if growing else 0.0, delta / SPREAD_TIME)
	visible = amount > 0.0
	_ambient.follow(amount)
	if not visible:
		_blooms.clear()
		return
	_time += delta
	for flower in _blooms:
		flower["age"] += delta
	_blooms = _blooms.filter(func(flower: Dictionary) -> bool: return flower["age"] < BLOOM_LIFE)
	_material.set_shader_parameter("amount", amount)
	_top.queue_redraw()


func _draw_flowers() -> void:
	for flower in _flowers:
		# Cada uma abre no seu momento, depois que as folhas chegam.
		_draw_flower(flower, clampf((amount - 0.55 - flower["wait"] * 0.3) / 0.15, 0.0, 1.0))
	for flower in _blooms:
		var age: float = flower["age"]
		var open := clampf(age / 0.35, 0.0, 1.0) * clampf((BLOOM_LIFE - age) / 0.5, 0.0, 1.0)
		_draw_flower(flower, open)


func _draw_flower(flower: Dictionary, open: float) -> void:
	if open <= 0.0:
		return
	if _sheet == null:
		_sheet = _paint_sheet()
	var at: Vector2 = flower["at"]
	var radius: float = flower["size"] * ease(open, 0.4)
	var turn: float = flower["turn"] + sin(_time * 0.9 + flower["turn"] * 3.0) * 0.08
	var half := Vector2.ONE * radius * (CELL / 2.0) / DRAWN
	var shadow := Rect2(PETALS.size() * 2 * CELL, 0, CELL, CELL)
	_top.draw_set_transform(Vector2.ZERO)
	_top.draw_texture_rect_region(_sheet, Rect2(at + Vector2(3.5, 4.5) - half, half * 2), shadow, Color(1, 1, 1, open))
	var cell: int = flower["color"] * 2 + flower["petals"] - 5
	_top.draw_set_transform(at, turn)
	_top.draw_texture_rect_region(_sheet, Rect2(-half, half * 2), Rect2(cell * CELL, 0, CELL, CELL))
	_top.draw_set_transform(Vector2.ZERO)


static func _paint_sheet() -> ImageTexture:
	var cells := PETALS.size() * 2 + 1
	var image := Image.create(CELL * cells, CELL, false, Image.FORMAT_RGBA8)
	var middle := Vector2(CELL, CELL) / 2
	for color_index in PETALS.size():
		var color: Color = PETALS[color_index]
		for extra in 2:
			var left := (color_index * 2 + extra) * CELL
			var petals := 5 + extra
			for i in petals:
				var angle := TAU * i / petals
				var center := middle + Vector2.from_angle(angle) * DRAWN * 0.62
				_paint_oval(image, left, center, Vector2(1.0, 0.68) * DRAWN * 0.68, angle, color.darkened(0.28))
				var light := center + (Vector2(DRAWN * 0.08, -DRAWN * 0.08) * Vector2(1.0, 0.68)).rotated(angle)
				_paint_oval(image, left, light, Vector2(1.0, 0.68) * DRAWN * 0.52, angle, color)
			_paint_oval(image, left, middle, Vector2.ONE * DRAWN * 0.38, 0.0, Color("6d4a14"))
			_paint_oval(image, left, middle - Vector2.ONE * DRAWN * 0.1, Vector2.ONE * DRAWN * 0.24, 0.0, Color("e0b338"))
	_paint_oval(image, (cells - 1) * CELL, middle, Vector2.ONE * DRAWN * 1.15, 0.0, Color(0.02, 0.05, 0.0, 0.38))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


# Uma elipse de borda lisa, pintada por cima do que já está na célula.
static func _paint_oval(image: Image, left: int, center: Vector2, radius: Vector2, angle: float, color: Color) -> void:
	for y in CELL:
		for x in CELL:
			var local := (Vector2(x + 0.5, y + 0.5) - center).rotated(-angle)
			var out := ((local / radius).length() - 1.0) * minf(radius.x, radius.y)
			var cover := clampf(0.5 - out, 0.0, 1.0)
			if cover > 0.0:
				var under := image.get_pixel(left + x, y)
				image.set_pixel(left + x, y, under.blend(Color(color, color.a * cover)))
