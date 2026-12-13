class_name DeckView
extends Control

# O baralho aberto sobre o mapa. As pedras ficam embaixo: arrastar uma até uma lembrança a crava nela.
signal closed

const COLUMNS := 8
const CARD_SCALE := 0.33
const ZOOM := 0.58
const GRID_TOP := 118.0
const STEP := Vector2(116, 152)
const GEM_Y := 648.0
const GEM_SIZE := 54.0

var _faces: CardFaces
var _sfx: Sfx
var _cards := Control.new()
var _stones := Control.new()
var _views: Array = [] # {view, index, center}
var _hovered := -1
var _hint := ""


func _init(faces: CardFaces, sfx: Sfx) -> void:
	_faces = faces
	_sfx = sfx
	size = Vector2(1280, 720)
	z_index = 8
	mouse_filter = Control.MOUSE_FILTER_STOP
	modulate.a = 0.0


func _ready() -> void:
	_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stones.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cards)
	add_child(_stones)
	var close := PaperButton.new("Fechar", UiStyle.PAPER, UiStyle.INK, 22)
	close.position = Vector2(1060, 622)
	close.size = Vector2(180, 52)
	close.pressed.connect(func() -> void:
		_sfx.play(&"carimbo")
		closed.emit())
	add_child(close)
	_deal()
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)


# Lembranças primeiro, terrenos depois, Husks no fim.
func _deal() -> void:
	for child in _cards.get_children() + _stones.get_children():
		child.queue_free()
	_views.clear()
	_hovered = -1
	var order: Array = range(RunState.deck.size())
	var rank := func(i: int) -> int:
		var card: CardData = RunState.deck[i]
		return 2 if card.is_gap else (1 if card.is_special() else 0)
	order.sort_custom(func(a: int, b: int) -> bool:
		return rank.call(a) < rank.call(b) if rank.call(a) != rank.call(b) else a < b)
	var rows := ceili(order.size() / float(COLUMNS))
	var step_y := minf(STEP.y, 456.0 / maxi(rows, 1))
	for n in order.size():
		var card: CardData = RunState.deck[order[n]]
		var in_row := mini(order.size() - n / COLUMNS * COLUMNS, COLUMNS)
		var center := Vector2(640 + (n % COLUMNS - (in_row - 1) / 2.0) * STEP.x, GRID_TOP + 72 + n / COLUMNS * step_y)
		var view := CardSprite.new(_faces.texture(card))
		view.scale = Vector2.ONE * CARD_SCALE
		view.position = center - CardFace.SIZE / 2
		view.set_gem(card.gem)
		_cards.add_child(view)
		_views.append({"view": view, "index": order[n], "center": center})
	for i in RunState.gems.size():
		var kind := StringName(RunState.gems[i])
		var stone := Gem.new(kind, GEM_SIZE)
		stone.place(_home(i))
		stone.make_movable()
		stone.dragged.connect(_aim.bind(stone))
		stone.moved.connect(_drop.bind(stone, i))
		stone.mouse_entered.connect(func() -> void:
			_hint = RunState.GEM_TEXTS[kind]
			queue_redraw())
		_stones.add_child(stone)
	_hint = ""
	queue_redraw()


func _home(i: int) -> Vector2:
	return Vector2(110 + i * 80, GEM_Y)


func _card_at(at: Vector2) -> int:
	var half := CardFace.SIZE * CARD_SCALE / 2
	for n in _views.size():
		var offset: Vector2 = (at - _views[n]["center"]).abs()
		if offset.x <= half.x and offset.y <= half.y:
			return n
	return -1


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hover(_card_at(event.position))


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()


# A carta sob o mouse cresce para dar para ler.
func _hover(n: int) -> void:
	if n == _hovered:
		return
	if _hovered >= 0 and _hovered < _views.size():
		_settle(_hovered, CARD_SCALE, 0)
	_hovered = n
	if n >= 0:
		_settle(n, ZOOM, 1)
		_sfx.play(&"passar", 0.15)


func _settle(n: int, size_scale: float, depth: int) -> void:
	var view: CardSprite = _views[n]["view"]
	view.z_index = depth
	view.lift = float(depth)
	var center: Vector2 = _views[n]["center"]
	if depth > 0:
		center.y = clampf(center.y, CardFace.SIZE.y * ZOOM / 2 + 8, 712 - CardFace.SIZE.y * ZOOM / 2)
	var grow := view.create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	grow.tween_property(view, "scale", Vector2.ONE * size_scale, 0.1)
	grow.tween_property(view, "position", center - CardFace.SIZE / 2, 0.1)


# Com a pedra na mão, só as cartas que a aceitam ficam acesas.
func _aim(stone: Gem) -> void:
	var over := _card_at(stone.center())
	_hover(-1)
	for n in _views.size():
		var fits := RunState.can_set_gem(RunState.deck[_views[n]["index"]])
		var view: CardSprite = _views[n]["view"]
		view.modulate = Color(0.38, 0.35, 0.32) if not fits else (Color(1.35, 1.22, 1.0) if n == over else Color.WHITE)
		view.scale = Vector2.ONE * CARD_SCALE * (1.14 if fits and n == over else 1.0)
	_hint = RunState.GEM_TEXTS[stone.kind]
	queue_redraw()


func _drop(stone: Gem, i: int) -> void:
	var over := _card_at(stone.center())
	for n in _views.size():
		_views[n]["view"].modulate = Color.WHITE
		_views[n]["view"].scale = Vector2.ONE * CARD_SCALE
	if over >= 0 and RunState.set_gem(_views[over]["index"], stone.kind):
		var index: int = _views[over]["index"]
		_sfx.play(&"nitida", 0.0)
		_deal()
		for entry in _views:
			if entry["index"] == index:
				var view: CardSprite = entry["view"]
				view.z_index = 1
				view.modulate = Color(2.2, 2.0, 1.7)
				view.scale = Vector2.ONE * ZOOM
				var land := view.create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				land.tween_property(view, "scale", Vector2.ONE * CARD_SCALE, 0.7)
				land.tween_property(view, "modulate", Color.WHITE, 0.7)
				land.chain().tween_callback(func() -> void: view.z_index = 0)
		return
	if over >= 0:
		_sfx.play(&"negado", 0.0)
	create_tween().tween_property(stone, "position", _home(i) - stone.size / 2, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.01, 0.0, 0.9))
	var heading := UiStyle.title_font(0.7)
	draw_string(heading, Vector2(0, 62), Idioma.t("Seu baralho"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 40, UiStyle.CHALK)
	var text := Idioma.t("Sem pedras por enquanto. A Nobre dá uma a quem a vence.")
	if not RunState.gems.is_empty():
		text = Idioma.t(_hint) if not _hint.is_empty() else Idioma.t("Arraste uma pedra até uma lembrança. É para sempre.")
	var font := UiStyle.text_font()
	draw_string(font, Vector2(0, 96), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, Idioma.fit(font, text, 900, 21), Color(UiStyle.CHALK, 0.8))
