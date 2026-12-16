class_name DeckPile
extends Control

# Monte de cartas empilhadas: uma folha por carta, para a altura dizer quantas restam.
const EDGE := Color("1b120c")
const SIDE := [Color("b4935f"), Color("7d603c")] # bordas das folhas
const STEP := Vector2(-0.6, -1.2) # cada folha sobe um pouco
const BASE := Vector2(6, 10) # a de baixo nunca sai do lugar
const MAX_SHEETS := 22

var back: Texture2D
var count := 0:
	set(value):
		count = value
		queue_redraw()
# Há uma compra esperando o clique.
var calling := false:
	set(value):
		calling = value
		queue_redraw()
var note := "":
	set(value):
		note = value
		queue_redraw()
# Posição no monte (0 = fundo) -> pedra: dá para ver onde estão as cartas cravadas.
var gems := {}:
	set(value):
		gems = value
		queue_redraw()
# A folha de cima fica sem desenhar enquanto uma carta nova se forma sobre ela; top_spot e top_turn dizem onde ela está.
var hide_top := false:
	set(value):
		hide_top = value
		queue_redraw()
var top_spot := Vector2.ZERO
var top_turn := 0.0
var _time := 0.0
var _shake := 0.0
var _wait := 0.0
var _jewel: CardSprite # a carta do topo, quando tem pedra
var _stage: TableStage # na mesa 3D as folhas são pedaços 3D, não desenho
var _stack := Node3D.new()
var _built := ""
var _styles := {} # [cor, borda] -> a moldura de uma folha
const SHEET := 1.1 # espessura de uma folha na mesa 3D, em pixels


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	var parent := get_viewport().get_parent() if get_viewport() != null else null
	if parent is TableStage and TableStage.SEATED:
		_stage = parent
		_stage.add_child(_stack)


func _exit_tree() -> void:
	if is_instance_valid(_stack):
		_stack.queue_free()


# Na mesa 3D: uma folha de papel por carta, empilhadas de verdade, com o verso no topo.
func _sync_stack() -> void:
	var sheets := mini(count, MAX_SHEETS)
	var key := "%d|%s|%s" % [sheets, count, gems]
	if key != _built:
		_built = key
		_build_stack(sheets)
	var center := get_global_transform() * (size / 2.0)
	var jolt := sin(_shake * 28.0) * 9.0 * _shake
	_stack.transform = Transform3D(Basis(Vector3.UP, -get_global_transform().get_rotation()), Vector3(center.x - 640.0 + jolt, 0.6, center.y - 360.0))
	_stack.visible = is_visible_in_tree()


func _build_stack(sheets: int) -> void:
	for child in _stack.get_children():
		child.queue_free()
	var random := RandomNumberGenerator.new()
	random.seed = hash(position)
	var marked := {} # folha -> pedra
	for at: int in gems:
		if at < count and sheets > 0:
			marked[at * (sheets - 1) / maxi(count - 1, 1)] = gems[at]
	for i in sheets:
		var loose := 2.2 if i % 4 == 2 else 1.0
		var offset := Vector2(random.randf_range(-2.4, 2.4) * loose, random.randf_range(-0.6, 0.6))
		var turn := random.randf_range(-0.032, 0.032) * loose
		var color: Color = SIDE[i % 2]
		if marked.has(i):
			color = (Gem.KINDS[marked[i]][1] as Color).lightened(0.45)
		var paper := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(size.x, SHEET, size.y)
		paper.mesh = box
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.9
		paper.material_override = material
		paper.position = Vector3(offset.x, SHEET * (i + 0.5), offset.y)
		paper.rotation.y = -turn
		_stack.add_child(paper)
		if i == sheets - 1:
			var top := MeshInstance3D.new()
			var face := QuadMesh.new()
			face.size = size
			top.mesh = face
			top.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
			var cover := StandardMaterial3D.new()
			cover.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			cover.albedo_texture = back
			cover.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
			cover.cull_mode = BaseMaterial3D.CULL_DISABLED
			top.material_override = cover
			top.position = Vector3(offset.x, SHEET * (i + 1.0) + 0.05, offset.y)
			top.rotation.y = -turn
			_stack.add_child(top)


# O verso com o brilho da pedra, por cima da folha do topo.
func _show_jewel(gem: StringName, center: Vector2, turn: float) -> void:
	if _jewel == null:
		_jewel = CardSprite.new(back)
		add_child.call_deferred(_jewel)
		if _stage != null:
			_jewel.mirror_to.call_deferred(_stage)
	_jewel.set_gem(gem)
	_jewel.scale = Vector2.ONE * (size.x / CardFace.SIZE.x)
	_jewel.position = center - CardFace.SIZE / 2
	_jewel.rotation = turn
	_jewel.visible = true
	if _stage != null:
		_jewel.lift = (SHEET * mini(count, MAX_SHEETS) + 2.0) / CardMirror.REACH # por cima da folha do topo


# Onde cada folha cai: o desalinho sorteado em _draw, repetido aqui para a carta que pousa cair exatamente sobre a do topo.
# Devolve [deslocamento do centro da folha em relação ao centro do monte, giro dela].
func top_pose(sheets: int) -> Array:
	var random := RandomNumberGenerator.new()
	random.seed = hash(position)
	var offset := Vector2.ZERO
	var turn := 0.0
	var top := mini(maxi(sheets, 1), MAX_SHEETS)
	for i in top:
		var loose := 2.2 if i % 4 == 2 else 1.0
		offset = Vector2(random.randf_range(-2.4, 2.4) * loose, random.randf_range(-0.6, 0.6))
		turn = random.randf_range(-0.032, 0.032) * loose
	return [BASE + STEP * (top - 1) + offset, turn]


# Onde está a carta de cima, na mesa.
func top_center() -> Vector2:
	return position + size / 2 + (BASE + STEP * maxi(mini(count, MAX_SHEETS) - 1, 0)).rotated(rotation)


# Recusa o clique balançando.
func refuse() -> void:
	_shake = 1.0


func _process(delta: float) -> void:
	if _stage != null:
		_sync_stack()
	if not calling and _shake <= 0.0:
		return
	_time += delta
	_shake = maxf(_shake - delta * 2.5, 0.0)
	# Só chamando, o brilho pulsa devagar: refazer a pilha toda a cada quadro não muda o que se vê.
	_wait -= delta
	if _shake <= 0.0 and _wait > 0.0:
		return
	_wait = 1.0 / 24.0
	queue_redraw()


func _card(rect: Rect2, color: Color, border := 2) -> void:
	var key := [color, border]
	if not _styles.has(key):
		var style := StyleBoxFlat.new()
		style.bg_color = color
		style.border_color = EDGE
		style.set_border_width_all(border)
		style.set_corner_radius_all(9)
		_styles[key] = style
	draw_style_box(_styles[key], rect)


func _draw() -> void:
	var sheets := 0 if _stage != null else mini(count, MAX_SHEETS) # na mesa 3D as folhas não são desenhadas aqui
	var random := RandomNumberGenerator.new()
	random.seed = hash(position)
	var jolt := Vector2(sin(_shake * 28.0) * 9.0 * _shake, 0)
	var marked := {} # folha -> pedra
	for at: int in gems:
		if at < count and sheets > 0:
			marked[at * (sheets - 1) / maxi(count - 1, 1)] = gems[at]
	var top: StringName = marked.get(sheets - 1, &"")
	if _jewel != null:
		_jewel.visible = top != &""
	var beat := 0.5 + 0.5 * sin(_time * 5.0)
	if sheets > 0:
		# A sombra cresce junto com a pilha.
		var height := float(sheets - 1) / (MAX_SHEETS - 1)
		var cast := StyleBoxFlat.new()
		cast.bg_color = Color(0, 0, 0, 0.45)
		cast.set_corner_radius_all(12)
		cast.shadow_color = Color(0, 0, 0, 0.3)
		cast.shadow_size = int(lerpf(2.0, 11.0, height))
		draw_style_box(cast, Rect2(BASE + Vector2(2, 2).lerp(Vector2(8, 8), height), size))
	if calling and sheets > 0:
		# Brilho atrás da pilha, saindo do contorno da folha de baixo e da de cima.
		var halo := StyleBoxFlat.new()
		halo.bg_color = Color(1.0, 0.78, 0.3, 0.0)
		halo.set_corner_radius_all(10)
		halo.shadow_color = Color(1.0, 0.72, 0.22, 0.14 + beat * 0.14)
		halo.shadow_size = int(8 + beat * 5)
		for level in [0, sheets - 1]:
			draw_style_box(halo, Rect2(BASE + STEP * level, size))
	# Folhas quase alinhadas: só a borda de baixo e a lateral denunciam o desalinho.
	for i in sheets:
		var loose := 2.2 if i % 4 == 2 else 1.0 # de vez em quando uma escapa
		var offset := Vector2(random.randf_range(-2.4, 2.4) * loose, random.randf_range(-0.6, 0.6))
		var turn := random.randf_range(-0.032, 0.032) * loose
		draw_set_transform(size / 2 + BASE + STEP * i + offset + jolt, turn)
		if i < sheets - 1:
			var side: Color = SIDE[i % 2]
			if marked.has(i): # a beirada da carta cravada brilha na cor da pedra
				side = (Gem.KINDS[marked[i]][1] as Color).lightened(0.45)
			_card(Rect2(-size / 2, size), side, 1)
		else:
			top_spot = size / 2 + BASE + STEP * i + offset + jolt
			top_turn = turn
			if not hide_top:
				_card(Rect2(-size / 2 - Vector2(2, 2), size + Vector2(4, 4)), EDGE)
				draw_texture_rect(back, Rect2(-size / 2, size), false)
			if top != &"":
				_show_jewel(top, size / 2 + BASE + STEP * i + offset + jolt, turn)
	draw_set_transform(Vector2.ZERO)
	var font := UiStyle.title_font()
	var label := Vector2(0, size.y + 38)
	var total := Idioma.t("%d carta" if count == 1 else "%d cartas") % count
	var total_size := Idioma.fit(font, total, size.x + 30, 21)
	draw_string_outline(font, label, total, HORIZONTAL_ALIGNMENT_CENTER, size.x, total_size, 6, Color("140c07"))
	draw_string(font, label, total, HORIZONTAL_ALIGNMENT_CENTER, size.x, total_size, UiStyle.CHALK)
	if note.is_empty():
		return
	var warn := Color("ffd35a") if calling else Color("ff8a6a")
	var below := label + Vector2(0, 23)
	var said := Idioma.t(note)
	var said_size := Idioma.fit(font, said, size.x + 30, 20)
	draw_string_outline(font, below + Vector2(-15, 0), said, HORIZONTAL_ALIGNMENT_CENTER, size.x + 30, said_size, 6, Color("140c07"))
	draw_string(font, below + Vector2(-15, 0), said, HORIZONTAL_ALIGNMENT_CENTER, size.x + 30, said_size, warn)
