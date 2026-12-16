extends SceneTree

# Mostra, uma de cada vez, as matérias em que as cartas exclusivas dos rivais se transformam, numa carta de verdade.
# Rodar: godot --path magnum_opus -s res://tools/preview_card_fx.gd
# Setas trocam de efeito, espaço repete, Esc sai. Sem mexer, passa sozinho.
const SHOWS := [
	["osso", "Tutano (Osso)", "osso", 1.0], ["sangue", "Sacrifício (Banquete)", "shriek", 2.0],
	["terra", "Terra (Cova)", "loom", 2.0], ["casca", "Casca (Raiz)", "coveiro", 1.0],
	["moeda", "Moeda (Súdito)", "subdito", 1.0], ["veludo", "Cortina (Herdeiro)", "herdeiro", 1.0],
]
const CENTER := Vector2(640, 370)
var _index := 0
var _root: Control
var _title: Label
var _faces: Node
var _card: Control
var _idle := 0.0


func _initialize() -> void:
	_build.call_deferred()


func _build() -> void:
	_root = Control.new()
	root.add_child(_root)
	var back := ColorRect.new()
	back.color = Color(0.2, 0.14, 0.1)
	back.size = Vector2(1280, 720)
	_root.add_child(back)
	_faces = load("res://scenes/card/card_faces.gd").new()
	_root.add_child(_faces)
	_title = _label(14, 30)
	_label(690, 16).text = "setas: trocar    espaço: repetir    esc: sair"
	_show()


func _label(y: float, font_size: int) -> Label:
	var label := Label.new()
	label.position = Vector2(0, y)
	label.size = Vector2(1280, 30)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	_root.add_child(label)
	return label


func make_card(id: String, center: Vector2, size_scale: float) -> Control:
	var card: Control = load("res://scenes/card/card_sprite.gd").new(_faces.texture(load("res://data/cards/%s.tres" % id)))
	_root.add_child(card)
	card.scale = Vector2.ONE * size_scale
	card.position = center - card.size / 2
	return card


static func apply(card: Control, matter: String, value: float) -> void:
	match matter:
		"osso":
			card.set_bone(value)
		"sangue":
			card.set_blood(value)
		"moeda":
			card.set_gold(minf(value * 2.0, 1.0))
			card.set_matter(&"moeda", maxf(value * 2.0 - 1.0, 0.0))
		_:
			card.set_matter(StringName(matter), value)


func _show() -> void:
	_idle = 0.0
	var show: Array = SHOWS[_index]
	_title.text = "%d/%d  %s" % [_index + 1, SHOWS.size(), show[1]]
	if is_instance_valid(_card):
		_card.queue_free()
	var card := make_card(show[2], CENTER, 1.2)
	_card = card
	var tween := card.create_tween()
	tween.tween_interval(0.4)
	tween.tween_method(func(value: float) -> void: apply(card, show[0], value), 0.0, 1.0, 0.9)
	tween.tween_interval(0.8)
	if show[3] > 1.0:
		tween.tween_method(func(value: float) -> void: apply(card, show[0], value), 1.0, 2.0, 1.0)


func _process(delta: float) -> bool:
	_idle += delta
	if _idle > 4.0 and _root != null:
		_index = (_index + 1) % SHOWS.size()
		_show()
	return false


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				quit()
			KEY_RIGHT:
				_index = (_index + 1) % SHOWS.size()
				_show()
			KEY_LEFT:
				_index = (_index + SHOWS.size() - 1) % SHOWS.size()
				_show()
			KEY_SPACE:
				_show()
