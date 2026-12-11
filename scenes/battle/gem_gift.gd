class_name GemGift
extends Control

# O fim do duelo contra a Nobre: ela pousa as duas mãos na mesa, solta duas pedras
# e o jogador fica com uma. A outra ela leva embora.
signal finished(gem: StringName)

const SIZE := 78.0 # diâmetro das pedras oferecidas
const GEM_SPOTS := [Vector2(512, 468), Vector2(768, 468)]
const HAND_SPOTS := [Vector2(500, 390), Vector2(780, 390)] # ponta dos dedos de cada mão
const LIFTED := Vector2(0, -105) # recua para as pedras aparecerem
const AWAY := Vector2(0, -520) # fora da tela
const ANGLES := [-0.24, 0.24]
const GRIP := Vector2(0, 16) # as pontas dos dedos passam um pouco da pedra que arrastam
const BRING_TIME := 4.1 # do começo do arrasto até a mão descansar

var _hands: Array # [a mão direita dela, à esquerda da tela; a esquerda, à direita]
var _sfx: Sfx
var _gems: Array = []
var _names: Array = []
var _picked := -1
var _ready_to_pick := false
var _under := -1 # pedra sob o mouse


func _init(right: HandRig, left: HandRig, sfx: Sfx, offer: Array) -> void:
	_hands = [right, left]
	_sfx = sfx
	size = Vector2(1280, 720)
	z_index = 2 # acima das mãos
	for i in 2:
		var gem := Gem.new(offer[i], SIZE)
		gem.visible = false
		gem.z_index = -2 # sempre por baixo das mãos
		add_child(gem)
		_gems.append(gem)


func _ready() -> void:
	_run()


func _run() -> void:
	# Ela recolhe as mãos para buscar o presente.
	var gone := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for i in 2:
		gone.tween_property(_hands[i], "position", HAND_SPOTS[i] + AWAY, 0.8)
		gone.tween_property(_hands[i], "rotation", ANGLES[i], 0.8)
	await gone.finished
	await get_tree().create_timer(0.25, false).timeout
	# Volta trazendo as pedras, uma mão um pouco depois da outra.
	for i in 2:
		_bring_gem(i, i * 0.35)
	await get_tree().create_timer(BRING_TIME + 0.35, false).timeout
	for i in 2:
		var label := Label.new()
		label.text = Gem.title(_gems[i].kind)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font", UiStyle.title_font(0.7))
		label.add_theme_font_size_override("font_size", 26)
		label.add_theme_color_override("font_color", Color("f3e3bd"))
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 8)
		label.size = Vector2(220, 34)
		label.position = GEM_SPOTS[i] + Vector2(-110, 58)
		add_child(label)
		_names.append(label)
	var hint := Label.new()
	hint.text = "Escolha uma pedra"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_override("font", UiStyle.title_font(0.7))
	hint.add_theme_font_size_override("font_size", 30)
	hint.add_theme_color_override("font_color", Color("ffd35a"))
	hint.add_theme_color_override("font_outline_color", Color.BLACK)
	hint.add_theme_constant_override("outline_size", 8)
	hint.size = Vector2(400, 40)
	hint.position = Vector2(440, 590)
	add_child(hint)
	_names.append(hint)
	_ready_to_pick = true


# O mesmo gesto de quando ela leva, ao contrário: arrasta pelo veludo, ajeita, solta e se afasta.
func _bring_gem(i: int, delay: float) -> void:
	await get_tree().create_timer(delay, false).timeout
	var hand: HandRig = _hands[i]
	var gem: Gem = _gems[i]
	var grip: Vector2 = GEM_SPOTS[i] + GRIP
	var start: Vector2 = HAND_SPOTS[i] + AWAY
	var offset := -GRIP - gem.size / 2
	var follow := func(at: Vector2) -> void:
		hand.position = at
		gem.position = at + offset
	hand.height = 0.35
	hand.gripping = true
	follow.call(start)
	gem.rotation = randf_range(-0.3, 0.3)
	gem.visible = true
	_sfx.play(&"recolher")
	var drag := create_tween().set_trans(Tween.TRANS_SINE)
	drag.tween_method(follow, start, grip + Vector2(0, -34), 1.5).set_ease(Tween.EASE_OUT)
	drag.tween_interval(0.2)
	drag.tween_method(follow, grip + Vector2(0, -34), grip, 0.45).set_ease(Tween.EASE_IN_OUT)
	await drag.finished
	_sfx.play(&"caco", 0.12)
	await get_tree().create_timer(0.35, false).timeout
	hand.gripping = false
	await get_tree().create_timer(0.2, false).timeout
	# Os dedos se erguem de cima da pedra antes de a mão recuar.
	var lift := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	lift.tween_property(hand, "position", grip + Vector2(0, -14), 0.35)
	lift.tween_property(hand, "height", 2.2, 0.35)
	await lift.finished
	var back := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	back.tween_property(hand, "position", HAND_SPOTS[i] + LIFTED, 0.75)
	back.tween_property(hand, "height", 1.0, 0.75)


# Qual pedra está no ponto, ou -1.
func _gem_at(at: Vector2) -> int:
	for i in 2:
		if at.distance_to(GEM_SPOTS[i]) < SIZE * 0.75:
			return i
	return -1


func _gui_input(event: InputEvent) -> void:
	if not _ready_to_pick:
		return
	if event is InputEventMouseMotion:
		var under := _gem_at(event.position)
		if under == _under:
			return
		_under = under
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if under >= 0 else CURSOR_ARROW
		if under >= 0:
			_sfx.play(&"passar")
		for i in 2:
			var gem: Gem = _gems[i]
			gem.set_glow(1.0 if i == under else 0.0)
			gem.create_tween().tween_property(gem, "scale", Vector2.ONE * (1.18 if i == under else 1.0), 0.15)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var chosen := _gem_at(event.position)
		if chosen >= 0:
			pick(chosen)


func pick(chosen: int) -> void:
	if not _ready_to_pick:
		return
	_ready_to_pick = false
	_picked = chosen
	mouse_default_cursor_shape = CURSOR_ARROW
	for label: Label in _names:
		label.queue_free()
	_sfx.play(&"nitida", 0.0)
	var other := 1 - chosen
	var taker: HandRig = _hands[other]
	var host: HandRig = _hands[chosen]
	var left_gem: Gem = _gems[other]
	left_gem.set_glow(0.0)
	# A mão do lado da escolhida se retira primeiro, para o olhar ficar na outra.
	var retire := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	retire.tween_property(host, "position", HAND_SPOTS[chosen] + AWAY, 1.1)
	await get_tree().create_timer(0.45, false).timeout
	# A outra se ergue, paira sobre a pedra que sobrou...
	var grip: Vector2 = GEM_SPOTS[other] + GRIP
	var hover := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	hover.tween_property(taker, "position", grip + Vector2(0, -14), 0.75)
	hover.tween_property(taker, "height", 2.2, 0.75)
	await hover.finished
	await get_tree().create_timer(0.25, false).timeout
	# ...desce sem pressa por cima dela e fecha os dedos.
	var land := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	land.tween_property(taker, "position", grip, 0.35)
	land.tween_property(taker, "height", 0.35, 0.35)
	await land.finished
	taker.gripping = true
	_sfx.play(&"pegar")
	await get_tree().create_timer(0.55, false).timeout
	# Arrasta a pedra pelo veludo até sumir da mesa: um puxãozinho e depois embora.
	_sfx.play(&"recolher")
	var offset := left_gem.position - taker.position
	var follow := func(at: Vector2) -> void:
		taker.position = at
		left_gem.position = at + offset
	var drag := create_tween().set_trans(Tween.TRANS_SINE)
	drag.tween_method(follow, grip, grip + Vector2(0, -34), 0.45).set_ease(Tween.EASE_OUT)
	drag.tween_interval(0.2)
	drag.tween_method(follow, grip + Vector2(0, -34), HAND_SPOTS[other] + AWAY, 1.5).set_ease(Tween.EASE_IN)
	await drag.finished
	left_gem.visible = false
	finished.emit(_gems[chosen].kind)


# A pedra escolhida, para quem for guardá-la na mesa.
func chosen_gem() -> Gem:
	return _gems[_picked]
