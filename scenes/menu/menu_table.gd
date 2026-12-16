class_name MenuTable
extends MapTable

# A mesa do menu principal: a mesma do mapa, com uma folha só, três velas, o baralho e o livro em volta.
const HALF := MenuSheet.SIZE / UNIT / 2
const MENU_CANDLES := [[-2.5, -3.0, 3.3, 0.4], [2.6, -3.2, 2.9, 2.1], [-3.4, 1.4, 2.4, 4.0]]
const BOOK := preload("res://art/livro/livro.glb")
const BOOK_SCALE := 0.66
const CARD := Vector2(2.4, 3.36)
const PACK := 8 # cartas no monte
const DIM := 0.5 # as velas ficam mais perto da folha que no mapa

var book: Node3D # sai da mesa quando o jogador o abre (CardBook)


func _init(sheet: SubViewport) -> void:
	super(sheet, HALF, MENU_CANDLES, Vector3(0.0, 18.9, 9.6), Vector3(0.0, 0.0, 0.3))
	camera.fov = 41.0
	_build_book(Vector3(HALF.x + 1.3, 0.05, 2.6), -0.2)
	_build_pack(Vector3(-HALF.x - 2.5, 0.05, 5.0), 0.3)


# O livro e o baralho não mudam com a qualidade; só a luz.
func fit_quality() -> void:
	super()
	_power *= DIM
	for light: OmniLight3D in _lights:
		light.light_color = light.light_color.lerp(Color.WHITE, 0.3)


func _build_book(spot: Vector3, turn: float) -> void:
	book = BOOK.instantiate() as Node3D
	book.transform = Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * BOOK_SCALE), spot)
	(book.find_child("PaginasEsq", true, false) as Node3D).visible = false # fechado, só o bloco da direita existe
	add_child(book)
	_build_blot(spot + Basis(Vector3.UP, turn) * Vector3(2.75, 0.0, 0.0) * BOOK_SCALE, Vector2(7.4, 8.6) * BOOK_SCALE, turn)


func _build_pack(spot: Vector3, turn: float) -> void:
	var view := SubViewport.new()
	view.size = Vector2i(CardFace.SIZE * 1.5)
	view.size_2d_override = Vector2i(CardFace.SIZE)
	view.size_2d_override_stretch = true
	view.transparent_bg = true
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	view.add_child(CardFace.new())
	add_child(view)
	var look := StandardMaterial3D.new()
	look.albedo_texture = view.get_texture()
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	look.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	look.roughness = 0.95
	look.metallic_specular = 0.15
	var plane := PlaneMesh.new()
	plane.size = CARD
	_build_blot(spot, CARD * 1.35, turn)
	for i in PACK:
		var card := MeshInstance3D.new()
		card.mesh = plane
		card.material_override = look
		card.position = spot + Vector3(sin(i * 3.0) * 0.04, 0.05 * (i + 1), cos(i * 2.0) * 0.04)
		card.rotation.y = turn + 0.04 * sin(i * 5.0)
		add_child(card)


# Sombra macia embaixo de um objeto retangular.
func _build_blot(spot: Vector3, area: Vector2, turn: float) -> void:
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.set_color(0, Color(0, 0, 0, 0.9))
	fade.gradient.set_color(1, Color(0, 0, 0, 0))
	fade.gradient.set_offset(0, 0.6)
	fade.fill = GradientTexture2D.FILL_SQUARE
	fade.fill_from = Vector2(0.5, 0.5)
	fade.fill_to = Vector2(1.0, 0.5)
	var material := StandardMaterial3D.new()
	material.albedo_texture = fade
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var blot := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = area
	blot.mesh = plane
	blot.material_override = material
	blot.position = Vector3(spot.x, 0.02, spot.z) + Vector3(0.08, 0.0, 0.12)
	blot.rotation.y = turn
	add_child(blot)
