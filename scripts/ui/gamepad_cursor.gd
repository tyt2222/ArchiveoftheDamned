class_name GamepadCursor
extends Node

# Controle: o jogo é todo de mouse (arrastar cartas, mirar, mexer nas velas), então o controle move o cursor e os botões
# viram cliques. O que cada coisa faz:
#   analógico esquerdo: move o cursor (inclinar mais anda mais depressa)   analógico direito: movimento fino e lento
#   A: clique esquerdo (segurar e mover arrasta)   X: clique direito   B: voltar (ui_cancel)   Start: ajustes
#   direcional: anda pelos menus, e o cursor vai junto para o item marcado
# Vive dentro do autoload Settings, que está sempre ativo.
const SPEED := 820.0 # pixels por segundo, na tela de 1280x720, com o analógico todo inclinado
const SLOW := 240.0 # idem, no analógico direito
const SLOWEST := 110.0 # o menor passo de quem mal inclina o analógico
const DEAD := 0.22
const FOLLOW_MS := 500 # tempo, depois de um botão do controle, em que o foco do menu leva o cursor junto
const CLICKS := {JOY_BUTTON_A: MOUSE_BUTTON_LEFT, JOY_BUTTON_X: MOUSE_BUTTON_RIGHT}

var _last_pad := -100000


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# O A agora é clique: se também confirmasse o item marcado, cada clique contaria duas vezes.
	for event in InputMap.action_get_events("ui_accept"):
		if event is InputEventJoypadButton:
			InputMap.action_erase_event("ui_accept", event)
	get_viewport().gui_focus_changed.connect(_follow_focus)


func _process(delta: float) -> void:
	var move := Vector2.ZERO
	for pad in Input.get_connected_joypads():
		move += _push(Input.get_joy_axis(pad, JOY_AXIS_LEFT_X), Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y), SPEED)
		move += _push(Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X), Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y), SLOW)
	if move == Vector2.ZERO:
		return
	var viewport := get_viewport()
	var from := viewport.get_mouse_position()
	var to := from + move * delta
	var area := viewport.get_visible_rect().size
	to = Vector2(clampf(to.x, 0.0, area.x - 1.0), clampf(to.y, 0.0, area.y - 1.0))
	_move_to(to, to - from)


# A velocidade de um analógico inclinado `x`, `y`: parada na folga, devagar no começo e cheia na ponta.
static func _push(x: float, y: float, top: float) -> Vector2:
	var tilt := Vector2(x, y)
	var amount := tilt.length()
	if amount < DEAD:
		return Vector2.ZERO
	var strength := (amount - DEAD) / (1.0 - DEAD)
	return tilt / amount * lerpf(SLOWEST, top, strength * strength)


func _move_to(at: Vector2, relative: Vector2) -> void:
	get_viewport().warp_mouse(at)
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	motion.relative = relative
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else 0
	Input.parse_input_event(motion)


func _input(event: InputEvent) -> void:
	var button := event as InputEventJoypadButton
	if button == null:
		return
	if button.button_index in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
		_last_pad = Time.get_ticks_msec()
	if button.button_index == JOY_BUTTON_START:
		if button.pressed:
			if Settings.is_open():
				Settings.close()
			else:
				Settings.open()
		get_viewport().set_input_as_handled()
		return
	if CLICKS.has(button.button_index):
		click(CLICKS[button.button_index], button.pressed)
		get_viewport().set_input_as_handled()


# Um clique do mouse no ponto onde o cursor está.
func click(index: int, pressed: bool) -> void:
	var at := get_viewport().get_mouse_position()
	var press := InputEventMouseButton.new()
	press.button_index = index as MouseButton
	press.pressed = pressed
	press.position = at
	press.global_position = at
	press.button_mask = (1 << (index - 1)) if pressed else 0
	Input.parse_input_event(press)


# Quem anda pelo menu com o direcional leva o cursor junto, para o A clicar no item marcado. Só vale logo depois do direcional:
# o foco que muda porque o cursor passou por cima não pode puxar o cursor de volta.
func _follow_focus(control: Control) -> void:
	if Time.get_ticks_msec() - _last_pad > FOLLOW_MS or control == null:
		return
	var rect := control.get_global_rect()
	_move_to(rect.get_center(), Vector2.ZERO)
