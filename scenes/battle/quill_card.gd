class_name QuillCard
extends Control

# A carta que o Quill entrega. Fica na mesa, o jogador a arrasta, e quando ele cai ela rasga.
signal moved(position: Vector2, turn: float)

const CARD_SIZE := Vector2(98, 136)
const REST := Color("cdb184")
const SCENE_SCALE := 2.6 # tamanho da carta no meio da tela, ao rasgar
const TEXTURE_SCALE := 4 # a imagem da carta é maior, para não perder nitidez ao crescer

var _drag := Vector2.INF
var _face := QuillFace.new()


func _init() -> void:
	size = CARD_SIZE
	pivot_offset = CARD_SIZE / 2
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	add_child(_face)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_drag = event.global_position - global_position
			_face.lifted = true
			move_to_front()
		elif _drag != Vector2.INF:
			_drag = Vector2.INF
			_face.lifted = false
			moved.emit(position, rotation)
	elif event is InputEventMouseMotion and _drag != Vector2.INF:
		global_position = (event.global_position - _drag).clamp(Vector2(10, 10), Vector2(1280, 720) - CARD_SIZE - Vector2(10, 10))
		rotation = lerpf(rotation, clampf(event.relative.x * 0.01, -0.25, 0.25), 0.2)


# A cena do rasgo: a carta vai ao meio da tela, cresce, uma fenda abre de cima a baixo
# e as duas metades se afastam e caem.
func tear(sfx: Sfx = null) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var world := get_parent()
	var middle := Vector2(640, 360)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.01, 0.0)
	dim.size = Vector2(1280, 720)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.z_index = 19
	world.add_child(dim)
	var dark := dim.create_tween()
	dark.tween_property(dim, "color:a", 0.72, 0.6)
	z_index = 20
	var fly := create_tween().set_parallel()
	fly.tween_property(self, "position", middle - CARD_SIZE / 2, 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	fly.tween_property(self, "scale", Vector2.ONE * SCENE_SCALE, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	fly.tween_property(self, "rotation", 0.0, 0.8)
	await fly.finished
	await get_tree().create_timer(0.5, false).timeout

	# O desenho da carta vira uma imagem, para as metades terem borda irregular.
	var view := SubViewport.new()
	view.size = Vector2i(CARD_SIZE * TEXTURE_SCALE)
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var picture := QuillFace.new()
	picture.scale = Vector2.ONE * TEXTURE_SCALE
	view.add_child(picture)
	world.add_child(view)
	await get_tree().process_frame
	await get_tree().process_frame

	var random := RandomNumberGenerator.new()
	random.seed = 21
	var rip: Array = []
	var steps := 16
	for i in steps + 1:
		var jag := 0.0 if i == 0 or i == steps else random.randf_range(-9.0, 9.0) + (6.0 if i % 2 == 0 else -6.0)
		rip.append(Vector2(CARD_SIZE.x / 2 + jag, CARD_SIZE.y * i / steps))
	var stage := Node2D.new()
	stage.position = middle
	stage.scale = Vector2.ONE * SCENE_SCALE
	stage.z_index = 21
	world.add_child(stage)
	var halves: Array = []
	for half in 2:
		var piece := Node2D.new()
		stage.add_child(piece)
		var outline := PackedVector2Array()
		if half == 0:
			outline.append(Vector2(0, 0))
			for point in rip:
				outline.append(point)
			outline.append(Vector2(0, CARD_SIZE.y))
		else:
			for point in rip:
				outline.append(point)
			outline.append(Vector2(CARD_SIZE.x, CARD_SIZE.y))
			outline.append(Vector2(CARD_SIZE.x, 0))
		var shape := Polygon2D.new()
		var uv := PackedVector2Array()
		var placed := PackedVector2Array()
		for point in outline:
			uv.append(point * TEXTURE_SCALE)
			placed.append(point - CARD_SIZE / 2)
		shape.polygon = placed
		shape.uv = uv
		shape.texture = view.get_texture()
		piece.add_child(shape)
		# Borda rasgada: fiapo claro de papel e uma sombra fina logo atrás.
		for layer in 2:
			var fibre := Line2D.new()
			fibre.width = 3.2 if layer == 0 else 1.4
			fibre.default_color = Color("f3e8cd") if layer == 0 else Color(0.35, 0.2, 0.1, 0.8)
			fibre.joint_mode = Line2D.LINE_JOINT_ROUND
			for point in rip:
				var shift := Vector2(random.randf_range(-1.6, 1.6) + (2.4 if half == 0 else -2.4) * (1 - layer), random.randf_range(-1.0, 1.0))
				fibre.add_point(point - CARD_SIZE / 2 + shift)
			piece.add_child(fibre)
		halves.append(piece)
	visible = false # a carta de verdade cede lugar às duas metades

	# A fenda abre de cima a baixo, rápido, com o som de papel rasgando.
	if sfx != null:
		sfx.play(&"apagar", 0.0)
	var crack := Line2D.new()
	crack.width = 2.6
	crack.default_color = Color(0.1, 0.05, 0.03)
	stage.add_child(crack)
	var scraps := _scraps(stage)
	var open := create_tween()
	open.tween_method(func(progress: float) -> void:
		var shown := int(progress * steps)
		crack.clear_points()
		for i in shown + 1:
			crack.add_point(rip[i] - CARD_SIZE / 2)
		scraps.position = rip[mini(shown, steps)] - CARD_SIZE / 2, 0.0, 1.0, 0.45)
	scraps.emitting = true
	await open.finished
	crack.queue_free()
	await get_tree().create_timer(0.12, false).timeout

	# As metades se separam: uma cai para cada lado e some.
	var split := create_tween().set_parallel()
	for half in 2:
		var piece: Node2D = halves[half]
		var sign_ := -1.0 if half == 0 else 1.0
		split.tween_property(piece, "position", Vector2(sign_ * 58.0, 46.0 + 14.0 * half), 1.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		split.tween_property(piece, "rotation", sign_ * (0.28 + 0.1 * half), 1.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		split.tween_property(piece, "modulate:a", 0.0, 0.5).set_delay(0.95)
	split.tween_property(dim, "color:a", 0.0, 0.6).set_delay(0.9)
	await split.finished
	stage.queue_free()
	view.queue_free()
	dim.queue_free()
	queue_free()


# Pedacinhos de papel que saltam da fenda enquanto ela abre.
func _scraps(parent: Node) -> CPUParticles2D:
	var bits := CPUParticles2D.new()
	bits.texture = VfxTextures.flake()
	bits.emitting = false
	bits.amount = 26
	bits.lifetime = 1.1
	bits.one_shot = true
	bits.explosiveness = 0.0
	bits.randomness = 0.6
	bits.direction = Vector2.UP
	bits.spread = 180.0
	bits.initial_velocity_min = 16.0
	bits.initial_velocity_max = 46.0
	bits.gravity = Vector2(0, 80)
	bits.angular_velocity_min = -300.0
	bits.angular_velocity_max = 300.0
	bits.scale_amount_min = 0.12
	bits.scale_amount_max = 0.3
	bits.color = Color("e8dcbc")
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	bits.color_ramp = fade
	parent.add_child(bits)
	return bits


# O desenho da carta, em um nó à parte para as duas metades poderem copiá-lo.
class QuillFace extends Control:
	var lifted := false:
		set(value):
			lifted = value
			queue_redraw()

	func _init() -> void:
		size = QuillCard.CARD_SIZE
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var area := Rect2(Vector2(4, 4), QuillCard.CARD_SIZE - Vector2(8, 8))
		UiStyle.draw_paper(self, area, QuillCard.REST, 42, Vector2(7, 10) if lifted else Vector2(4, 6))
		var inner := area.grow(-8.0)
		draw_rect(inner, Color(UiStyle.INK, 0.5), false, 1.5)
		var font := UiStyle.title_font(0.6)
		draw_string(font, Vector2(inner.position.x, inner.position.y + 20), "QUILL", HORIZONTAL_ALIGNMENT_CENTER, inner.size.x, 17, UiStyle.INK)
		# Uma pena de escrever, inclinada, sobre um selo de cera.
		var middle := Vector2(QuillCard.CARD_SIZE.x / 2, 74)
		draw_circle(middle, 21, UiStyle.WAX)
		draw_arc(middle, 17, 0.0, TAU, 28, Color(1, 1, 1, 0.25), 1.5, true)
		var feather := PackedVector2Array([Vector2(-9, 13), Vector2(-4, -2), Vector2(3, -12), Vector2(10, -13), Vector2(7, -4), Vector2(2, 5), Vector2(-5, 11)])
		for i in feather.size():
			feather[i] += middle
		draw_colored_polygon(feather, Color("e9d9b4"))
		draw_line(middle + Vector2(-10, 15), middle + Vector2(9, -12), Color("e9d9b4"), 1.6, true)
		var low := inner.end.y - 14.0
		draw_line(Vector2(inner.position.x + 14, low), Vector2(inner.end.x - 14, low), Color(UiStyle.INK, 0.55), 1.2, true)
		draw_colored_polygon(PackedVector2Array([Vector2(middle.x, low - 4), Vector2(middle.x + 4, low), Vector2(middle.x, low + 4), Vector2(middle.x - 4, low)]), Color(UiStyle.INK, 0.7))
