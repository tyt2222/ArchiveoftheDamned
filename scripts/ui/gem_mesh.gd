class_name GemMesh
extends RefCounted

# A pedra de verdade, em 3D: mesa em cima, coroa de facetas desencontradas, uma cinta fina
# e o pavilhão que desce até a ponta. A mesa olha para +Z e o raio da cinta é 1.
const SHADER := preload("res://scenes/battle/vfx/gem_3d.gdshader")

static var _made := {}


static func build(kind: StringName) -> ArrayMesh:
	if _made.has(kind):
		return _made[kind]
	var data: Array = Gem.KINDS[kind]
	var sides: int = clampi(int(data[2]), 6, 16)
	var stretch: Vector2 = data[3]
	var drop: float = data[4]
	var step := TAU / sides
	var ring := func(angle: float, radius: float, z: float) -> Vector3:
		var p := Vector2(cos(angle), sin(angle)) * radius * stretch
		p.x /= 1.0 + drop * maxf(p.y, 0.0) * 1.3 # a gota afina em cima
		return Vector3(p.x, p.y, z)
	var table: Array = []
	var upper: Array = []
	var lower: Array = []
	var star: Array = []
	for i in sides:
		table.append(ring.call((i + 0.5) * step, 0.56, 0.34))
		upper.append(ring.call(i * step, 1.0, 0.07))
		lower.append(ring.call(i * step, 1.0, -0.03))
		star.append(ring.call((i + 0.5) * step, 0.5, -0.5))
	var top := Vector3(0, 0, 0.34)
	var tip := Vector3(0, 0, -0.95)

	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var facet := func(a: Vector3, b: Vector3, c: Vector3) -> void:
		var normal := (b - a).cross(c - a).normalized()
		if normal.dot((a + b + c) / 3.0 - Vector3(0, 0, -0.2)) < 0.0:
			var swap := b
			b = c
			c = swap
			normal = -normal
		for point: Vector3 in [a, b, c]:
			builder.set_normal(normal)
			builder.add_vertex(point)
	for i in sides:
		var j := (i + 1) % sides
		var back := (i + sides - 1) % sides
		facet.call(top, table[i], table[j])
		facet.call(upper[i], upper[j], table[i])
		facet.call(table[back], upper[i], table[i])
		facet.call(upper[i], lower[i], lower[j])
		facet.call(upper[i], lower[j], upper[j])
		facet.call(lower[i], lower[j], star[i])
		facet.call(star[back], lower[i], star[i])
		facet.call(star[i], star[j], tip)
	var mesh := builder.commit()
	_made[kind] = mesh
	return mesh


static func look(kind: StringName) -> ShaderMaterial:
	var data: Array = Gem.KINDS[kind]
	var made := ShaderMaterial.new()
	made.shader = SHADER
	made.set_shader_parameter("tone", data[1])
	made.set_shader_parameter("seed", float(Gem.KINDS.keys().find(kind)) * 0.37)
	return made
