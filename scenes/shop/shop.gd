extends Control

# A loja do mercador: duas mãos, uma balança e fragmentos de vidro.
# O que se quer comprar vai num prato; os fragmentos, no outro. A troca vale quando fica justa.
const MAP_SCENE := "res://scenes/map/map.tscn"
const BACKGROUND := preload("res://art/fundo/mesa.png")
const HAND := preload("res://art/loja/mao_mercador.png")
const SHARDS := preload("res://art/loja/fragmentos.png")
const PART := "res://art/loja/balanca_%s.png"
const META := "res://art/loja/balanca.json"

const SCALE_AT := Vector2(640, 300) # onde o eixo da balança fica na tela
const SCALE_SIZE := 0.75
const MAX_TILT := 0.2
const TILT_PER_UNIT := 0.05
const HAND_SCALE := 0.36
const HAND_TINT := Color(0.98, 0.84, 0.7)
const HAND_TIP := Vector2(520, 1685) # ponta do dedo médio na imagem da mão
const HAND_REST := [Vector2(330, 215), Vector2(950, 215)]
const SHELF := [Vector2(116, 150), Vector2(116, 320), Vector2(116, 490)]
const TRAY := Vector2(1140, 468)
const TRAY_RADIUS := 84.0
const CARD_SCALE := 0.3
const PAN_CARD_SCALE := 0.34 # dentro do prato, que já está reduzido
const SHARD_SCALE := 0.26
const MAX_ON_PAN := 12
const PAN_ZONE := Vector2(112, 76)

var _meta := {}
var _faces := CardFaces.new()
var _sfx := Sfx.new()
var _scale_root := Node2D.new()
var _beam := Node2D.new()
var _pans: Array = [Node2D.new(), Node2D.new()] # esquerdo: o item; direito: os fragmentos
var _pan_items: Array = [Node2D.new(), Node2D.new()]
var _chains: Array = []
var _hands: Array = []
var _hand_goal: Array = [Vector2.ZERO, Vector2.ZERO]
var _hook: Array = [Vector2.ZERO, Vector2.ZERO]
var _pan_from_hook: Array = [Vector2.ZERO, Vector2.ZERO]
var _lug_from_pan: Array = [[], []]
var _chain_length := 100.0
var _angle := 0.0
var _spin := 0.0
var _time := 0.0

var _offers: Array = [] # cada oferta: card, price, sprite, home, sold
var _on_left := -1
var _pan_shards: Array = []
var _held := {} # kind ("card" ou "shard"), node, index, grab
var _balanced := false
var _busy := false
var _message := ""
var _trade: PaperButton
var _leave: PaperButton
var _cover: ColorRect
var _shown: Array = [] # o que _draw mostrou da última vez


func _ready() -> void:
	theme = UiStyle.theme()
	add_child(_faces)
	add_child(_sfx)
	add_child(Mood.backdrop(BACKGROUND, &"loja"))
	var light := TableLight.new(0.4)
	add_child(light)
	Mood.light(light, &"loja") # o fundo fica na penumbra; a balança e as mãos ficam por cima
	light.set_lights([
		{"at": SCALE_AT + Vector2(0, 120), "radius": 560.0, "strength": 0.65},
		{"at": Vector2(150, 320), "radius": 300.0, "strength": 0.5},
		{"at": TRAY, "radius": 260.0, "strength": 0.6},
		{"at": Vector2(640, 670), "radius": 320.0, "strength": 0.45},
	])
	_meta = JSON.parse_string(FileAccess.get_file_as_string(META))
	_build_scale()
	_build_shelf()
	_build_hands()
	_build_buttons()
	_cover = ColorRect.new()
	_cover.color = Color.BLACK
	_cover.size = Vector2(1280, 720)
	_cover.z_index = 20
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cover)
	create_tween().tween_property(_cover, "color:a", 0.0, 0.7)
	_apply_tilt()
	_intro()


func _point(key: String) -> Vector2:
	var pair: Array = _meta[key]
	return Vector2(pair[0], pair[1])


func _piece(name: String) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = load(PART % name)
	sprite.centered = false
	return sprite


# ---- montagem ----


func _build_scale() -> void:
	_scale_root.position = SCALE_AT
	_scale_root.scale = Vector2.ONE * SCALE_SIZE
	_scale_root.modulate = Color(0.78, 0.68, 0.58) # latão envelhecido
	add_child(_scale_root)
	var axis := _point("eixo")
	var corner := func(name: String) -> Vector2:
		var pair: Array = _meta["pecas"][name]["canto"]
		return Vector2(pair[0], pair[1])
	var base := _piece("base")
	base.position = corner.call("base") - axis
	_scale_root.add_child(base)
	_chain_length = _point("corrente_base").y - _point("corrente_topo").y
	for i in 6:
		var chain := Sprite2D.new()
		chain.texture = load(PART % "corrente")
		chain.z_index = 1
		_scale_root.add_child(chain)
		_chains.append(chain)
	for side in 2:
		var key := "esq" if side == 0 else "dir"
		var center := _point("prato_" + key)
		var pan: Node2D = _pans[side]
		pan.z_index = 2
		var dish := _piece("prato_" + key)
		dish.position = corner.call("prato_" + key) - center
		pan.add_child(dish)
		var items: Node2D = _pan_items[side]
		items.z_index = 1
		pan.add_child(items)
		_scale_root.add_child(pan)
		_hook[side] = _point("gancho_" + key) - axis
		_pan_from_hook[side] = center - _point("gancho_" + key)
		var lugs: Array = []
		for pair: Array in _meta["argolas_" + key]:
			lugs.append(Vector2(pair[0], pair[1]) - center)
		_lug_from_pan[side] = lugs
	_beam.z_index = 4
	var arm := _piece("braco")
	arm.position = corner.call("braco") - axis
	_beam.add_child(arm)
	_scale_root.add_child(_beam)


func _build_shelf() -> void:
	var stock := RunState.shop_offers()
	for i in stock.size():
		var offer: Dictionary = stock[i]
		var sprite := CardSprite.new(_faces.texture(offer["card"]), 0.3)
		sprite.scale = Vector2.ONE * CARD_SCALE
		sprite.z_index = 3
		sprite.position = SHELF[i] - CardFace.SIZE / 2
		add_child(sprite)
		offer["sprite"] = sprite
		offer["home"] = SHELF[i]
		offer["sold"] = false
		_offers.append(offer)
		if not RunState.has_gap():
			sprite.modulate = Color(0.45, 0.45, 0.45)


func _build_hands() -> void:
	for side in 2:
		var hand := Sprite2D.new()
		hand.texture = HAND
		hand.centered = false
		hand.offset = -HAND_TIP
		hand.scale = Vector2(HAND_SCALE * (1.0 if side == 0 else -1.0), HAND_SCALE)
		hand.z_index = 6
		hand.modulate = HAND_TINT # a pele pega a luz de vela da mesa, como a balança
		var shade := Sprite2D.new() # a sombra que a mão joga na madeira
		shade.texture = HAND
		shade.centered = false
		shade.offset = -HAND_TIP
		shade.modulate = Color(0.06, 0.03, 0.01, 0.45)
		shade.position = Vector2(12.0 * (1.0 if side == 0 else -1.0), 26.0) / HAND_SCALE
		shade.show_behind_parent = true
		hand.add_child(shade)
		hand.position = HAND_REST[side] + Vector2(0, -330)
		add_child(hand)
		_hands.append(hand)
		_hand_goal[side] = hand.position


func _build_buttons() -> void:
	_trade = PaperButton.new("Fechar troca", Color("c08a3c"), UiStyle.INK, 22)
	_trade.position = Vector2(1030, 584)
	_trade.custom_minimum_size = Vector2(236, 50)
	_trade.disabled = true
	_trade.pressed.connect(_complete_trade)
	add_child(_trade)
	_leave = PaperButton.new("Sair da loja", UiStyle.PAPER, UiStyle.INK, 19)
	_leave.position = Vector2(1030, 650)
	_leave.custom_minimum_size = Vector2(236, 44)
	_leave.pressed.connect(_leave_shop)
	add_child(_leave)


func _intro() -> void:
	await get_tree().create_timer(0.8, false).timeout
	for side in 2:
		_hand_goal[side] = HAND_REST[side]
		await get_tree().create_timer(0.25, false).timeout
	_message = "Ponha algo na balança."


# ---- a cada quadro ----


func _process(delta: float) -> void:
	delta = minf(delta, 1.0 / 30.0)
	_time += delta
	var target := clampf((_right_weight() - _left_weight()) * TILT_PER_UNIT, -MAX_TILT, MAX_TILT)
	_spin += ((target - _angle) * 70.0 - _spin * 6.0) * delta
	_angle += _spin * delta
	_apply_tilt()
	for side in 2:
		var hand: Sprite2D = _hands[side]
		var idle := Vector2(sin(_time * 0.9 + side * 2.0) * 4.0, sin(_time * 1.3 + side) * 3.0)
		hand.position = hand.position.lerp(_hand_goal[side] + idle, 1.0 - exp(-delta * 7.0))
		hand.rotation = sin(_time * 0.7 + side * 1.7) * 0.015
	_check_balance()
	# Etiquetas, bandeja e recado só são refeitos quando algum deles muda.
	var now := [_message, _tray_available(), _on_left, _offers.map(func(offer: Dictionary) -> bool: return offer["sold"]), Settings.text_scale]
	if now != _shown:
		_shown = now
		queue_redraw()


func _left_weight() -> int:
	return int(_offers[_on_left]["price"]) if _on_left >= 0 else 0


func _right_weight() -> int:
	return _pan_shards.size()


func _apply_tilt() -> void:
	_beam.rotation = _angle
	for side in 2:
		var hook: Vector2 = (_hook[side] as Vector2).rotated(_angle)
		var pan_at: Vector2 = hook + _pan_from_hook[side]
		(_pans[side] as Node2D).position = pan_at
		for k in 3:
			var lug: Vector2 = pan_at + _lug_from_pan[side][k]
			var chain: Sprite2D = _chains[side * 3 + k]
			var span := lug - hook
			chain.position = (hook + lug) / 2.0
			chain.rotation = atan2(-span.x, span.y)
			chain.scale = Vector2(1.0, span.length() / _chain_length)


func _check_balance() -> void:
	var now := _held.is_empty() and not _busy and _on_left >= 0 and _left_weight() == _right_weight()
	if now and not _balanced:
		_sfx.play(&"nitida", 0.0)
		_tap_table()
	_balanced = now
	_trade.disabled = not now or not RunState.has_gap()
	if _busy:
		return
	if _on_left < 0:
		_message = "Ponha algo na balança."
	elif _left_weight() > _right_weight():
		_message = Idioma.t("Faltam %d.") % (_left_weight() - _right_weight())
	elif _left_weight() < _right_weight():
		_message = Idioma.t("Sobram %d.") % (_right_weight() - _left_weight())
	else:
		_message = "Justo."


# As duas mãos batem na mesa de leve: a balança ficou justa.
func _tap_table() -> void:
	for side in 2:
		var rest: Vector2 = HAND_REST[side]
		_hand_goal[side] = rest + Vector2(0, 16)
	await get_tree().create_timer(0.16, false).timeout
	_sfx.play(&"mesa", 0.05)
	for side in 2:
		_hand_goal[side] = HAND_REST[side]


# ---- arrastar ----


func _tray_available() -> int:
	return RunState.fragments - _pan_shards.size() - (1 if _held.get("kind", "") == "shard" else 0)


func _card_center(sprite: CardSprite) -> Vector2:
	return sprite.get_global_transform() * sprite.pivot_offset


# Vector2 compara só o X quando eles diferem, então o retângulo é conferido eixo a eixo.
func _over_card(sprite: CardSprite, at: Vector2) -> bool:
	var offset := (at - _card_center(sprite)).abs()
	var half := _card_half(sprite)
	return offset.x < half.x and offset.y < half.y


func _card_half(sprite: CardSprite) -> Vector2:
	return CardFace.SIZE / 2.0 * sprite.get_global_transform().get_scale()


func _on_pan(side: int, at: Vector2) -> bool:
	var center := (_pans[side] as Node2D).global_position
	return absf(at.x - center.x) < PAN_ZONE.x and absf(at.y - center.y) < PAN_ZONE.y


func _input(event: InputEvent) -> void:
	if _busy:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and _held.is_empty():
			_pick(event.position)
		elif not event.pressed and not _held.is_empty():
			_drop(event.position)
	elif event is InputEventMouseMotion and not _held.is_empty():
		_drag(event.position)


func _pick(at: Vector2) -> void:
	for i in range(_pan_shards.size() - 1, -1, -1):
		var shard: Sprite2D = _pan_shards[i]
		if shard.global_position.distance_to(at) < 26.0:
			_pan_shards.remove_at(i)
			_grab_shard(shard, at)
			_layout_shards()
			return
	if _on_left >= 0:
		var onto: CardSprite = _offers[_on_left]["sprite"]
		if _over_card(onto, at):
			_grab_card(_on_left, at)
			return
	for i in _offers.size():
		var offer: Dictionary = _offers[i]
		if offer["sold"] or i == _on_left or not RunState.has_gap():
			continue
		var sprite: CardSprite = offer["sprite"]
		if _over_card(sprite, at):
			_grab_card(i, at)
			return
	if _tray_available() > 0 and at.distance_to(TRAY) < TRAY_RADIUS:
		var shard := _new_shard(randi() % 4)
		shard.global_position = at
		add_child(shard)
		_grab_shard(shard, at)


# Um caco de vidro com um halo quente por baixo, para aparecer sobre o latão.
func _new_shard(index: int) -> Sprite2D:
	var shard := Sprite2D.new()
	shard.texture = _frame(index)
	shard.scale = Vector2.ONE * SHARD_SCALE
	var glow := Sprite2D.new()
	glow.texture = VfxTextures.ember()
	glow.modulate = Color(1.0, 0.62, 0.22, 0.55)
	glow.scale = Vector2.ONE * 5.5
	glow.show_behind_parent = true
	shard.add_child(glow)
	return shard


func _frame(index: int) -> AtlasTexture:
	var frame := AtlasTexture.new()
	frame.atlas = SHARDS
	frame.region = Rect2(index * 256, 0, 256, 256)
	return frame


func _grab_card(index: int, at: Vector2) -> void:
	var sprite: CardSprite = _offers[index]["sprite"]
	sprite.reparent(self, true)
	sprite.scale = Vector2.ONE * CARD_SCALE
	if index == _on_left:
		_on_left = -1
	sprite.z_index = 10
	sprite.position = at - CardFace.SIZE / 2.0
	_held = {"kind": "card", "node": sprite, "index": index}
	_sfx.play(&"pegar", 0.1)


func _grab_shard(shard: Sprite2D, at: Vector2) -> void:
	var global_scale := shard.get_global_transform().get_scale()
	shard.reparent(self, true)
	shard.scale = global_scale
	shard.z_index = 10
	shard.global_position = at
	_held = {"kind": "shard", "node": shard, "index": -1}
	_sfx.play(&"pegar", 0.1)


func _drag(at: Vector2) -> void:
	if _held["kind"] == "card":
		(_held["node"] as CardSprite).position = at - CardFace.SIZE / 2.0
	else:
		(_held["node"] as Sprite2D).global_position = at


func _drop(at: Vector2) -> void:
	var held := _held
	_held = {}
	if held["kind"] == "card":
		var index: int = held["index"]
		if _on_pan(0, at):
			if _on_left >= 0:
				_send_home(_on_left)
			_place_card(index)
		else:
			_send_home(index)
	else:
		var shard: Sprite2D = held["node"]
		if _on_pan(1, at) and _pan_shards.size() < MAX_ON_PAN and _tray_available() >= 0:
			_pan_shards.append(shard)
			shard.reparent(_pan_items[1], true)
			shard.scale = Vector2.ONE * SHARD_SCALE / SCALE_SIZE
			_layout_shards()
			_sfx.play(&"caco", 0.1)
			_sfx.play(&"balanca", 0.1)
		else:
			var back := create_tween().set_parallel()
			back.tween_property(shard, "global_position", TRAY, 0.2)
			back.tween_property(shard, "modulate:a", 0.0, 0.2)
			back.chain().tween_callback(shard.queue_free)


func _send_home(index: int) -> void:
	var sprite: CardSprite = _offers[index]["sprite"]
	sprite.reparent(self, true)
	sprite.z_index = 3
	var back := create_tween().set_parallel()
	back.tween_property(sprite, "position", (_offers[index]["home"] as Vector2) - CardFace.SIZE / 2.0, 0.22).set_trans(Tween.TRANS_SINE)
	back.tween_property(sprite, "scale", Vector2.ONE * CARD_SCALE, 0.22)
	back.tween_property(sprite, "rotation", 0.0, 0.22)
	if _on_left == index:
		_on_left = -1


func _place_card(index: int) -> void:
	var sprite: CardSprite = _offers[index]["sprite"]
	sprite.reparent(_pan_items[0], true)
	sprite.z_index = 1
	_on_left = index
	var settle := create_tween().set_parallel()
	settle.tween_property(sprite, "position", Vector2(0, -34) - CardFace.SIZE / 2.0, 0.18).set_trans(Tween.TRANS_SINE)
	settle.tween_property(sprite, "scale", Vector2.ONE * PAN_CARD_SCALE, 0.18)
	settle.tween_property(sprite, "rotation", -0.05, 0.18)
	_sfx.play(&"baixar", 0.1)
	_sfx.play(&"balanca", 0.1)


# Os fragmentos se espalham no prato, sem se sobrepor demais.
func _layout_shards() -> void:
	for i in _pan_shards.size():
		var shard: Sprite2D = _pan_shards[i]
		var angle := i * 2.39996
		var spread := sqrt((i + 0.5) / MAX_ON_PAN)
		var spot := Vector2(cos(angle) * spread * 84.0, sin(angle) * spread * 28.0 + 4.0)
		create_tween().tween_property(shard, "position", spot, 0.15).set_trans(Tween.TRANS_SINE)
		shard.rotation = sin(i * 1.7) * 0.8


# ---- a troca ----


func _complete_trade() -> void:
	if not _balanced:
		return
	_busy = true
	_trade.disabled = true
	var index := _on_left
	var offer: Dictionary = _offers[index]
	if not RunState.buy(offer["card"], offer["price"]):
		_busy = false
		return
	_sfx.play(&"carimbo")
	_message = "Feito."
	offer["sold"] = true
	_on_left = -1
	var sprite: CardSprite = offer["sprite"]
	# A mão esquerda entrega a lembrança; a direita recolhe os fragmentos.
	_hand_goal[0] = (_pans[0] as Node2D).global_position + Vector2(0, -80)
	_hand_goal[1] = (_pans[1] as Node2D).global_position + Vector2(0, -60)
	await get_tree().create_timer(0.35, false).timeout
	sprite.reparent(self, true)
	sprite.z_index = 10
	var away := create_tween().set_parallel()
	away.tween_property(sprite, "position", Vector2(640, 760) - CardFace.SIZE / 2.0, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	away.tween_property(sprite, "scale", Vector2.ONE * 0.12, 0.7)
	var taken := _pan_shards.duplicate()
	_pan_shards.clear()
	for shard: Sprite2D in taken:
		shard.reparent(self, true)
		var sweep := create_tween().set_parallel()
		sweep.tween_property(shard, "global_position", (_hands[1] as Sprite2D).position + Vector2(0, -40), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		sweep.tween_property(shard, "modulate:a", 0.0, 0.55)
		sweep.chain().tween_callback(shard.queue_free)
	_sfx.play(&"recolher", 0.05)
	await away.finished
	sprite.queue_free()
	for side in 2:
		_hand_goal[side] = HAND_REST[side]
	await get_tree().create_timer(0.5, false).timeout
	_busy = false


func _leave_shop() -> void:
	if _busy:
		return
	_busy = true
	RunState.leave_shop()
	for side in 2:
		_hand_goal[side] = HAND_REST[side] + Vector2(0, -330)
	var fade := create_tween()
	fade.tween_property(_cover, "color:a", 1.0, 0.55)
	await fade.finished
	Transition.to(MAP_SCENE)


# ---- desenho ----


func _draw() -> void:
	for offer: Dictionary in _offers:
		if offer["sold"] or _offers.find(offer) == _on_left:
			continue
		_draw_price(offer["home"] + Vector2(0, 86), offer["price"])
	_draw_tray()
	if not _message.is_empty():
		var strip := Rect2(430, 648, 420, 40)
		UiStyle.draw_paper(self, strip, Color("cdb184"), 7, Vector2(3, 4))
		draw_string(UiStyle.title_font(0.7), Vector2(strip.position.x, strip.end.y - 10), Idioma.t(_message), HORIZONTAL_ALIGNMENT_CENTER, strip.size.x, Idioma.fit(UiStyle.title_font(0.7), Idioma.t(_message), strip.size.x - 16, 24), UiStyle.INK)


func _draw_price(at: Vector2, price: int) -> void:
	var tag := Rect2(at - Vector2(40, 15), Vector2(80, 30))
	UiStyle.draw_paper(self, tag, Color("cdb184"), 3 + price, Vector2(2, 3))
	draw_string(UiStyle.title_font(0.7), at + Vector2(-34, 8), "%d" % price, HORIZONTAL_ALIGNMENT_CENTER, 36, 22, UiStyle.INK)
	draw_texture_rect_region(SHARDS, Rect2(at + Vector2(4, -13), Vector2(26, 26)), Rect2(0, 0, 256, 256))


# Os fragmentos do jogador ficam soltos na mesa, do lado dele.
func _draw_tray() -> void:
	var available := _tray_available()
	for i in mini(available, 12):
		var angle := i * 2.39996 + 0.5
		var spread := sqrt((i + 0.4) / 12.0)
		var spot := TRAY + Vector2(cos(angle) * 78.0, sin(angle) * 52.0) * spread
		draw_set_transform(spot + Vector2(3, 5), sin(i * 2.3) * 0.9)
		draw_texture_rect_region(SHARDS, Rect2(Vector2(-25, -25), Vector2(50, 50)), Rect2((i % 4) * 256, 0, 256, 256), Color(0, 0, 0, 0.5))
		draw_set_transform(spot, sin(i * 2.3) * 0.9)
		draw_texture_rect(VfxTextures.ember(), Rect2(Vector2(-34, -34), Vector2(68, 68)), false, Color(1.0, 0.62, 0.22, 0.32))
		draw_texture_rect_region(SHARDS, Rect2(Vector2(-25, -25), Vector2(50, 50)), Rect2((i % 4) * 256, 0, 256, 256))
	draw_set_transform(Vector2.ZERO)
	var text := "× %d" % maxi(available, 0)
	draw_string_outline(UiStyle.title_font(0.7), TRAY + Vector2(-60, TRAY_RADIUS + 18), text, HORIZONTAL_ALIGNMENT_CENTER, 120, 26, 6, Color("140c07"))
	draw_string(UiStyle.title_font(0.7), TRAY + Vector2(-60, TRAY_RADIUS + 18), text, HORIZONTAL_ALIGNMENT_CENTER, 120, 26, UiStyle.CHALK)
