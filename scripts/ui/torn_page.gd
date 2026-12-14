class_name TornPage
extends RefCounted

# Uma folha de caderno rasgada em pedaços de formatos diferentes, um para cada botão do menu.
# Os cortes não são retos: linhas inclinadas, bordas serrilhadas e, de vez em quando, uma quina arrancada.
# O mesmo rasgo serve aos dois pedaços que o dividem, então as bordas se encaixam.


# Linha irregular de `a` até `b`, com pontas e entalhes.
static func tear(a: Vector2, b: Vector2, key: int, amplitude := 3.4, step := Vector2(4.0, 10.0)) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = key
	var points := PackedVector2Array([a])
	var length := a.distance_to(b)
	var along := (b - a).normalized()
	var side := along.orthogonal()
	var at := 0.0
	while true:
		at += rng.randf_range(step.x, step.y)
		if at >= length - 6.0:
			break
		var jag := rng.randf_range(-amplitude, amplitude)
		if rng.randf() < 0.12:
			jag *= 2.2 # uma ponta mais funda
		points.append(a + along * at + side * jag)
	points.append(b)
	return points


# Um polígono por botão, na ordem das linhas (esquerda para a direita). `counts` diz quantos pedaços tem cada linha;
# `heights`, a altura de cada linha; as coordenadas saem com a folha começando em (0, 0).
# `needs` é a largura mínima de cada pedaço (o texto dele cabe sem encolher); o corte vertical se divide na proporção delas.
static func layout(counts: Array, width: float, heights: Array, seed_value: int, needs := []) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var rows := counts.size()
	var edges: Array = [] # as bordas de cima de cada linha, e a de baixo da última
	var y := 0.0
	for k in rows + 1:
		# As bordas de fora da folha são retas; só os cortes entre as linhas são rasgados, na horizontal.
		if k == 0 or k == rows:
			edges.append(_straight(Vector2(0, y), Vector2(width, y)))
		else:
			edges.append(tear(Vector2(0, y), Vector2(width, y), seed_value * 131 + k))
		if k < rows:
			y += heights[k]
	var result: Array = []
	var piece := 0
	for k in rows:
		var top: PackedVector2Array = edges[k]
		var bottom: PackedVector2Array = edges[k + 1]
		var left := PackedVector2Array([bottom[0], top[0]])
		var right := PackedVector2Array([top[top.size() - 1], bottom[bottom.size() - 1]])
		if counts[k] == 1:
			result.append(_join([top, right, _backwards(bottom), left]))
			piece += 1
			continue
		var share := 0.5
		if needs.size() > piece + 1:
			share = clampf(needs[piece] / (needs[piece] + needs[piece + 1]), 0.3, 0.7)
		piece += 2
		var cut_top := _nearest(top, width * share)
		var cut_bottom := _nearest(bottom, clampf(top[cut_top].x + rng.randf_range(-6.0, 6.0), 60.0, width - 60.0))
		var tear_down := tear(top[cut_top], bottom[cut_bottom], seed_value * 977 + k * 3 + 2, 9.0, Vector2(5.0, 13.0))
		result.append(_join([_slice(top, 0, cut_top), tear_down, _backwards(_slice(bottom, 0, cut_bottom)), left]))
		result.append(_join([_slice(top, cut_top, top.size() - 1), right, _backwards(_slice(bottom, cut_bottom, bottom.size() - 1)),
				_backwards(tear_down)]))
	return result


# Reta com pontos de 8 em 8 pixels, para o corte vertical ter onde pousar.
static func _straight(a: Vector2, b: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	var steps := maxi(int(a.distance_to(b) / 8.0), 1)
	for i in steps + 1:
		points.append(a.lerp(b, float(i) / steps))
	return points


static func _nearest(line: PackedVector2Array, x: float) -> int:
	var best := 1
	for i in range(1, line.size() - 1):
		if absf(line[i].x - x) < absf(line[best].x - x):
			best = i
	return best


static func _slice(line: PackedVector2Array, from: int, to: int) -> PackedVector2Array:
	return line.slice(from, to + 1)


static func _backwards(line: PackedVector2Array) -> PackedVector2Array:
	var copy := line.duplicate()
	copy.reverse()
	return copy


# Cola as linhas numa só, sem repetir o ponto onde uma termina e a outra começa.
static func _join(parts: Array) -> PackedVector2Array:
	var all := PackedVector2Array()
	for part: PackedVector2Array in parts:
		all.append_array(part if all.is_empty() else part.slice(1))
	if all[all.size() - 1].is_equal_approx(all[0]):
		all.remove_at(all.size() - 1)
	return all


# Arranca uma quina: tira do pedaço um triângulo de borda serrilhada.
static func _snip(shape: PackedVector2Array, rng: RandomNumberGenerator, key: int) -> PackedVector2Array:
	var box := Rect2(shape[0], Vector2.ZERO)
	for point in shape:
		box = box.expand(point)
	var corners := [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
	var index := rng.randi() % 4
	var corner: Vector2 = corners[index]
	var toward_x := Vector2(-signf(corner.x - box.get_center().x), 0.0)
	var toward_y := Vector2(0.0, -signf(corner.y - box.get_center().y))
	var reach := rng.randf_range(40.0, 68.0)
	var cut_a := corner + toward_x * reach
	var cut_b := corner + toward_y * reach * rng.randf_range(0.7, 1.0)
	var triangle := PackedVector2Array([corner - (toward_x + toward_y) * 10.0]) # um ponto fora do pedaço
	triangle.append_array(tear(cut_a, cut_b, key))
	var pieces := Geometry2D.clip_polygons(shape, triangle)
	if pieces.is_empty():
		return shape
	var largest: PackedVector2Array = pieces[0]
	for piece: PackedVector2Array in pieces:
		if piece.size() > largest.size():
			largest = piece
	return largest
