class_name PaperTexture
extends RefCounted

# Folha de papel velho feita por código: manchas de umidade, vincos de dobra, fibras e
# borda queimada de contorno irregular. Gerada uma vez e guardada.
static var _cache := {}


static func sheet(size: Vector2i, seed_value: int) -> Texture2D:
	var key := "%s_%d" % [size, seed_value]
	if _cache.has(key):
		return _cache[key]
	var stains := _noise(seed_value, 0.007, 4)
	var mottle := _noise(seed_value + 1, 0.09, 2)
	var fibres := _noise(seed_value + 2, 0.18, 2)
	var rim := _noise(seed_value + 3, 0.035, 3)
	var width := size.x
	var height := size.y
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	var base := UiStyle.PAPER.lightened(0.04)
	var burnt := Color(0.2, 0.1, 0.05)
	# Dobras como numa folha dobrada em três ao comprido (deitada) ou ao alto (em pé).
	var landscape := width > height
	var folds_x := [width / 3.0, width * 2.0 / 3.0 + 3.0] if landscape else [width * 0.5 + 3.0]
	var folds_y := [height * 0.5 - 2.0] if landscape else [height / 3.0, height * 2.0 / 3.0 - 4.0]
	for y in height:
		for x in width:
			var edge := minf(minf(x, width - 1 - x), minf(y, height - 1 - y)) + rim.get_noise_2d(x, y) * 9.0 - 3.0
			var alpha := clampf(edge / 2.0, 0.0, 1.0)
			if alpha <= 0.0:
				image.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var damp := stains.get_noise_2d(x, y)
			var tone := 1.0 + damp * 0.2 + mottle.get_noise_2d(x, y) * 0.05 + fibres.get_noise_2d(x * 0.3, y * 1.6) * 0.045
			if damp > 0.3:
				tone -= (damp - 0.3) * 0.5 # mancha de umidade: escura e de borda mole
			# Vincos: um traço escuro com um brilho de lado.
			var crease := 0.0
			for line: float in folds_x:
				crease += exp(-pow(x - line, 2.0) / 3.0)
			for line: float in folds_y:
				crease += exp(-pow(y - line, 2.0) / 3.0)
			tone -= crease * 0.11
			var color := Color(base.r * tone, base.g * tone, base.b * tone)
			var burn := pow(clampf(1.0 - edge / 42.0, 0.0, 1.0), 2.0)
			color = color.lerp(burnt, burn * 0.85)
			color.a = alpha
			image.set_pixel(x, y, color)
	_cache[key] = ImageTexture.create_from_image(image)
	return _cache[key]


static func _noise(seed_value: int, frequency: float, octaves: int) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	return noise
