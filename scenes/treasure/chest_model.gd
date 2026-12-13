class_name ChestModel
extends RefCounted

# O baú da sala do tesouro, vindo de um modelo de 69 peças soltas. Aqui as peças são arrumadas:
# o corpo fica fixo e a tampa vira um nó "Tampa" com o pivô na dobradiça, que o jogo gira em torno
# do eixo X. O modelo veio com a tampa aberta, então ela é fechada aqui e o jogo a abre de novo.
const SOURCE := preload("res://art/bau/tripo/bau.glb")
const SCALE := 3.1 # o modelo vem com cerca de um terço do tamanho que a cena usa
const FLOOR_Y := -0.498 # a base do baú no modelo
const CENTER_X := 0.0745 # o centro do corpo, no eixo da profundidade do modelo
const HINGE := Vector3(-0.228, -0.08, 0.0) # eixo da dobradiça no modelo; corre ao longo de Z
const OPEN_ANGLE := 57.0 # graus em que a tampa vem aberta
# A tampa, as cintas de ferro dela e as folhas da dobradiça que ficam do lado dela.
const LID_PARTS := ["tripo_part_1", "tripo_part_10", "tripo_part_11", "tripo_part_23", "tripo_part_24",
		"tripo_part_42", "tripo_part_44", "tripo_part_46", "tripo_part_48"]


static func build() -> Node3D:
	var chest := Node3D.new()
	var parts: Node3D = SOURCE.instantiate()
	# A frente do modelo olha para +X e o comprimento corre em Z; na cena a frente olha para +Z.
	var fit := Basis(Vector3.UP, -PI / 2.0).scaled(Vector3.ONE * SCALE)
	var origin := -(fit * Vector3(CENTER_X, FLOOR_Y, 0.0))
	var body := Node3D.new()
	body.name = "Corpo"
	body.transform = Transform3D(fit, origin)
	chest.add_child(body)
	var lid := Node3D.new()
	lid.name = "Tampa"
	lid.position = fit * HINGE + origin
	chest.add_child(lid)
	var turn := Node3D.new()
	turn.transform = Transform3D(fit, Vector3.ZERO)
	lid.add_child(turn)
	var closing := Node3D.new()
	closing.rotation.z = deg_to_rad(-OPEN_ANGLE)
	turn.add_child(closing)
	for part in parts.get_children():
		parts.remove_child(part)
		part.owner = null
		if LID_PARTS.has(String(part.name)):
			part.position -= HINGE
			closing.add_child(part)
		else:
			body.add_child(part)
	parts.free()
	return chest
