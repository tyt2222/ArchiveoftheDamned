extends SceneTree
## Prévia da mão 3D como ela aparece no duelo. Uso: Godot --path magnum_opus -s res://tools/maos/preview_mao_3d.gd -- quill
## Mouse: a mão segue o cursor · botão esquerdo: agarrar · botão direito: apontar · espaço: tapa na mesa
## Tab: troca de mão · Esc: sair

const HANDS := ["quill", "faminto", "nobre", "menino", "desenterrado", "gatuno", "marionetista"]
const ANGLE := -0.42
const SCALE := 0.3
const LAMPS := [
	{"at": Vector2(640, 330), "radius": 640.0, "strength": 0.62},
	{"at": Vector2(640, 660), "radius": 400.0, "strength": 0.34},
	{"at": Vector2(40, 250), "radius": 260.0, "strength": 0.5, "tint": Color(1.0, 0.7, 0.4)},
]

var hand: HandRig3D
var velocity := Vector2.ZERO
var label := Label.new()
var current := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and HANDS.has(args[0]):
		current = HANDS.find(args[0])
	root.size = Vector2i(1280, 720)
	root.window_input.connect(_on_key)
	var table := ColorRect.new()
	table.color = Color(0.14, 0.11, 0.09)
	table.size = Vector2(1280, 720)
	root.add_child(table)
	label.position = Vector2(14, 10)
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	var layer := CanvasLayer.new()
	layer.layer = 10
	layer.add_child(label)
	root.add_child(layer)
	_spawn.call_deferred()


func _spawn() -> void:
	if hand:
		hand.queue_free()
	hand = HandRig3D.new()
	hand.profile = load("res://data/hands/%s.tres" % HANDS[current])
	hand.position = Vector2(300, 300)
	hand.rotation = ANGLE
	hand.scale = Vector2.ONE * SCALE
	root.add_child(hand)


func _process(delta: float) -> bool:
	if hand == null or not is_instance_valid(hand):
		return false
	var step := minf(delta, 1.0 / 30.0)
	var goal := root.get_mouse_position()
	var pointing := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	hand.gripping = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not pointing
	hand.pointing = pointing
	velocity += ((goal - hand.position) * 110.0 - velocity * 16.0) * step
	hand.position += velocity * step
	var rise := clampf(velocity.length() / 900.0, 0.0, 1.0)
	hand.height = lerpf(hand.height, 1.0 + rise * 1.1, 1.0 - exp(-step * 7.0))
	hand.scale = Vector2.ONE * SCALE * (1.0 + (hand.height - 1.0) * 0.06)
	hand.rotation = lerp_angle(hand.rotation, ANGLE - velocity.x * 0.0003, 1.0 - exp(-step * 7.0))
	hand.set_lamps(LAMPS)
	label.text = "Mão: %s (Tab troca)\nmouse: mover · esquerdo: agarrar · direito: apontar · espaço: tapa · Esc: sair" % HANDS[current]
	return false


func _on_key(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE and hand:
			hand.slap()
		elif event.keycode == KEY_TAB:
			current = (current + 1) % HANDS.size()
			_spawn()
		elif event.keycode == KEY_ESCAPE:
			quit()
