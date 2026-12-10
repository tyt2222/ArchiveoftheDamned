class_name VfxTextures
extends RefCounted

# Texturas de efeitos feitas por código e guardadas depois da primeira vez.
static var _cache := {}


# Nuvem irregular: borda mole e densidade manchada, para a fumaça não parecer bolinha.
static func smoke() -> Texture2D:
	if _cache.has("smoke"):
		return _cache["smoke"]
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.06
	noise.fractal_octaves = 3
	var size := 64
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var distance := Vector2(x - 31.5, y - 31.5).length() / 32.0
			var cloud := noise.get_noise_2d(x, y) * 0.5 + 0.5
			var alpha := pow(clampf(1.0 - distance, 0.0, 1.0), 1.3) * (0.25 + 1.0 * cloud)
			image.set_pixel(x, y, Color(1, 1, 1, clampf(alpha, 0.0, 1.0)))
	_cache["smoke"] = ImageTexture.create_from_image(image)
	return _cache["smoke"]


# Ponto de brasa com brilho em volta.
static func ember() -> Texture2D:
	if _cache.has("ember"):
		return _cache["ember"]
	var size := 32
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var distance := Vector2(x - 15.5, y - 15.5).length() / 16.0
			image.set_pixel(x, y, Color(1, 1, 1, pow(clampf(1.0 - distance, 0.0, 1.0), 2.0)))
	_cache["ember"] = ImageTexture.create_from_image(image)
	return _cache["ember"]


# Lasca de papel queimado: cantos tortos, nada de quadrado.
static func flake() -> Texture2D:
	if _cache.has("flake"):
		return _cache["flake"]
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var points := PackedVector2Array()
	for i in 7:
		var angle := i * TAU / 7.0
		points.append(Vector2(8, 8) + Vector2.from_angle(angle) * random.randf_range(3.0, 7.5))
	var size := 16
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), points):
				image.set_pixel(x, y, Color(1, 1, 1, random.randf_range(0.75, 1.0)))
	_cache["flake"] = ImageTexture.create_from_image(image)
	return _cache["flake"]
