class_name MapInk
extends RefCounted

# Traços de tinta do mapa, feitos uma vez por sala: tudo ligeiramente torto, como à mão.


# Caminho curvo e trêmulo de `from` a `to`, com folga em volta das salas.
static func path(from: Vector2, to: Vector2, seed_value: int, gap_start := 26.0, gap_end := 26.0) -> PackedVector2Array:
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	var direction := (to - from).normalized()
	var a := from + direction * gap_start
	var b := to - direction * gap_end
	var bend := direction.orthogonal() * random.randf_range(-16.0, 16.0)
	var control := (a + b) / 2.0 + bend
	var points := PackedVector2Array()
	var steps := 18
	for i in steps + 1:
		var t := float(i) / steps
		var point := a.lerp(control, t).lerp(control.lerp(b, t), t)
		points.append(point + Vector2(random.randf_range(-0.8, 0.8), random.randf_range(-0.8, 0.8)))
	return points


# Círculo desenhado à mão: não fecha direito e o raio muda ao longo do traço.
static func ring(radius: float, seed_value: int, sweep := 1.08) -> PackedVector2Array:
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	var points := PackedVector2Array()
	var steps := 28
	var start := random.randf_range(0.0, TAU)
	for i in steps + 1:
		var angle := start + TAU * sweep * i / steps
		var drift := radius + random.randf_range(-0.9, 0.9) + float(i) / steps * 1.6
		points.append(Vector2.from_angle(angle) * drift)
	return points


# O desenho de dentro da sala: cada traço é uma lista de pontos.
static func glyph(kind: int, seed_value: int) -> Array:
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	var strokes: Array = []
	match kind:
		MapGen.Kind.FIGHT, MapGen.Kind.HARD:
			strokes.append(_line(Vector2(-9, -9), Vector2(9, 9), random, 1.2))
			strokes.append(_line(Vector2(9, -9), Vector2(-9, 9), random, 1.2))
			if kind == MapGen.Kind.HARD:
				strokes.append(ring(3.0, seed_value + 5, 1.2))
		MapGen.Kind.MEMORY:
			var upper := PackedVector2Array()
			var lower := PackedVector2Array()
			for i in 11:
				var t := lerpf(-1.0, 1.0, i / 10.0)
				var lid := 7.5 * (1.0 - t * t)
				upper.append(Vector2(13.0 * t, -lid) + _jitter(random, 0.4))
				lower.append(Vector2(13.0 * t, lid * 0.8) + _jitter(random, 0.4))
			strokes.append(upper)
			strokes.append(lower)
			strokes.append(ring(3.2, seed_value + 9, 1.15))
		MapGen.Kind.SHOP: # uma balança
			strokes.append(_line(Vector2(0, -12), Vector2(0, 11), random, 0.8))
			strokes.append(_line(Vector2(-13, -8), Vector2(13, -8), random, 0.8))
			strokes.append(_line(Vector2(-7, 12), Vector2(7, 12), random, 0.8))
			for side in [-1.0, 1.0]:
				var dish := PackedVector2Array()
				for i in 9:
					var angle := lerpf(0.0, PI, i / 8.0)
					dish.append(Vector2(side * 11.5 + cos(angle) * 5.5, 3.0 + sin(angle) * 4.0))
				strokes.append(dish)
				strokes.append(_line(Vector2(side * 13, -8), Vector2(side * 17, 3), random, 0.6))
				strokes.append(_line(Vector2(side * 13, -8), Vector2(side * 6, 3), random, 0.6))
		MapGen.Kind.TREASURE: # um baú com a tampa levantada
			strokes.append(PackedVector2Array([Vector2(-12, -1), Vector2(-12, 11), Vector2(12, 11), Vector2(12, -1), Vector2(-12, -1)]))
			var lid := PackedVector2Array()
			for i in 9:
				var t := lerpf(-1.0, 1.0, i / 8.0)
				lid.append(Vector2(12.0 * t, -2.0 - 8.5 * (1.0 - t * t)) + _jitter(random, 0.4))
			strokes.append(lid)
			strokes.append(_line(Vector2(-12, -2), Vector2(12, -2), random, 0.6))
			strokes.append(ring(2.0, seed_value + 11, 1.0))
		MapGen.Kind.BOSS:
			var head := ring(5.5, seed_value + 3, 1.0)
			for i in head.size():
				head[i] += Vector2(0, -5)
			strokes.append(head)
			strokes.append(PackedVector2Array([Vector2(-3, -1), Vector2(-7, 14), Vector2(7, 14), Vector2(3, -1)]))
	return strokes


static func _line(from: Vector2, to: Vector2, random: RandomNumberGenerator, wobble: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var bend := (to - from).normalized().orthogonal() * random.randf_range(-1.8, 1.8)
	for i in 7:
		var t := float(i) / 6.0
		points.append(from.lerp(to, t) + bend * sin(t * PI) + _jitter(random, wobble * 0.4))
	return points


static func _jitter(random: RandomNumberGenerator, amount: float) -> Vector2:
	return Vector2(random.randf_range(-amount, amount), random.randf_range(-amount, amount))
