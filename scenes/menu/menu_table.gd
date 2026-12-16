class_name MenuTable
extends MapTable

# A mesa do menu principal: a mesma do mapa, com uma folha só, três velas, o baralho e o livro em volta.
# Ela tem mais um canto, à direita, para onde a câmera desliza: a loja (AshShop).
const HALF := MenuSheet.SIZE / UNIT / 2
const MENU_CANDLES := [[-2.5, -3.0, 3.3, 0.4], [2.6, -3.2, 2.9, 2.1], [-3.4, 1.4, 2.4, 4.0]]
const BOOK := preload("res://art/livro/livro.glb")
const BOOK_SCALE := 0.66
const CARD := Vector2(2.4, 3.36)
const PACK := 8 # cartas no monte
const PACK_SPOT := Vector3(-HALF.x - 2.5, 0.05, 5.0)
const PACK_TURN := 0.3
const SEAT := Vector3(0.0, 18.9, 9.6) # a câmera, e para onde ela olha
const AT := Vector3(0.0, 0.0, 0.3)
const CORNER := 30.0 # distância do meio da mesa até cada canto
# As velas de cada canto, a partir do meio dele: x, z, altura e giro. Só ficam acesas enquanto a câmera está lá.
const CORNER_CANDLES := {
	1: [[-11.2, 1.6, 3.8, 0.7], [11.8, 2.6, 3.2, 2.6], [0.0, -9.4, 3.0, 4.4]],
}
const DIM := 0.5 # as velas ficam mais perto da folha que no mapa

var _slip := MeshInstance3D.new()
var _book_blot: Node3D # a sombra do livro
var book: Node3D # sai da mesa quando o jogador o abre (CardBook)
var _corners := {} # lado -> as velas daquele canto


func _init(sheet: SubViewport) -> void:
	super(sheet, HALF, MENU_CANDLES, SEAT, AT)
	camera.fov = 41.0
	_build_book(Vector3(HALF.x + 1.3, 0.05, 2.6), -0.2)
	_build_pack(PACK_SPOT, PACK_TURN)
	_candles = _candles.duplicate()
	for way: int in CORNER_CANDLES:
		_build_corner(way)


func _build_corner(way: int) -> void:
	var before := get_child_count()
	for candle: Array in CORNER_CANDLES[way]:
		_candles.append(candle)
		_build_candle(Vector3(way * CORNER + candle[0], 0, candle[1]), candle[2], candle[3])
	_corners[way] = get_children().slice(before)
	light_corner(way, false)


func light_corner(way: int, on: bool) -> void:
	for node: Node3D in _corners.get(way, []):
		node.visible = on


# A câmera desliza até um canto (-1 à esquerda, 1 à direita) ou de volta para a folha (0).
func visit(way: int) -> void:
	if _corners.has(way):
		light_corner(way, true)
	var slide := create_tween()
	slide.tween_property(self, "side", way * CORNER, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await slide.finished
	for other: int in _corners:
		if other != way:
			light_corner(other, false)


# A carta de cima do monte.
static func pack_top() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PACK_TURN), PACK_SPOT + Vector3(0, 0.05 * (PACK + 1), 0))


# O retângulo da tela que cobre uma peça deitada de meia-medida `half`.
func screen_box(spot: Transform3D, half: Vector2) -> Rect2:
	var box := Rect2(point_to_screen(spot * Vector3(-half.x, 0, -half.y)), Vector2.ZERO)
	for corner: Vector2 in [Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		box = box.expand(point_to_screen(spot * Vector3(half.x * corner.x, 0, half.y * corner.y)))
	return box


func book_box() -> Rect2:
	return screen_box(book.transform * Transform3D(Basis(), Vector3(2.75, 0, 0)), Vector2(2.9, 3.9))


# Quem ainda não jogou o tutorial não tem livro.
func show_book(on: bool) -> void:
	book.visible = on
	_book_blot.visible = on


# O livro cai na mesa: alguém acabou de deixá-lo ali.
func drop_book() -> void:
	show_book(true)
	var home := book.transform
	book.position += Vector3(1.5, 5.0, 1.0)
	book.rotation.y += 0.5
	var fall := create_tween()
	fall.tween_property(book, "transform", home, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await fall.finished


# Uma ponta de papel para fora do livro: há algo novo escrito nele.
func mark_book(news: bool) -> void:
	_slip.visible = news


# Apontado, o livro sai um pouco da mesa.
func lift_book(up: bool) -> void:
	create_tween().tween_property(book, "position:y", 0.45 if up else 0.05, 0.15).set_trans(Tween.TRANS_SINE)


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
	var paper := BoxMesh.new()
	paper.size = Vector3(1.5, 0.015, 0.95)
	var look := StandardMaterial3D.new()
	look.albedo_color = Color(0.93, 0.85, 0.66)
	look.roughness = 0.95
	paper.material = look
	_slip.mesh = paper
	_slip.transform = Transform3D(Basis.from_euler(Vector3(0.0, 0.16, -0.06)), Vector3(5.45, 0.52, -1.5))
	_slip.visible = false
	book.add_child(_slip)
	_book_blot = blot(spot + Basis(Vector3.UP, turn) * Vector3(2.75, 0.0, 0.0) * BOOK_SCALE, Vector2(7.4, 8.6) * BOOK_SCALE, turn)
	add_child(_book_blot)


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
	add_child(blot(spot, CARD * 1.35, turn))
	for i in PACK:
		var card := MeshInstance3D.new()
		card.mesh = plane
		card.material_override = look
		card.position = spot + Vector3(sin(i * 3.0) * 0.04, 0.05 * (i + 1), cos(i * 2.0) * 0.04)
		card.rotation.y = turn + 0.04 * sin(i * 5.0)
		add_child(card)


# Sombra macia embaixo de um objeto retangular.
static func blot(spot: Vector3, area: Vector2, turn: float) -> MeshInstance3D:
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
	var stain := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = area
	stain.mesh = plane
	stain.material_override = material
	stain.position = Vector3(spot.x, 0.02, spot.z) + Vector3(0.08, 0.0, 0.12)
	stain.rotation.y = turn
	return stain
