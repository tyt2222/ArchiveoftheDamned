class_name CardSprite
extends TextureRect

# Uma carta na tela: inclina conforme se move, como um objeto 3D.
const SHADER := preload("res://scenes/card/card.gdshader")
const MAX_TILT := 0.6
const SPEED_TILT := 0.0007
const TURN_TIME := 0.45
const MATTERS := {&"terra": 1, &"casca": 2, &"moeda": 3, &"veludo": 4}

# Inclinação desejada quando parada (por exemplo, olhando para o mouse).
var look := Vector2.ZERO
# Altura sobre a mesa, de 0 (pousada) a 1 (segurada no ar).
var lift := 0.0

# A sombra é a própria carta de novo, escura, com o mesmo material: segue o formato exato (queima, rasgo, osso, sangue...).
var _shadow := Control.new()
var _shades: Array[TextureRect] = []
var _height := 0.0

var _tilt := Vector2.ZERO
var _spin := Vector2.ZERO
var _last := Vector2.INF
var _material := ShaderMaterial.new()
var _mirror: CardMirror # na mesa 3D, quem desenha a carta é o espelho


func _init(face: Texture2D, foil := 0.0) -> void:
	texture = face
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = CardFace.SIZE
	pivot_offset = CardFace.SIZE / 2
	_material.shader = SHADER
	_material.set_shader_parameter("foil", foil)
	material = _material
	_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shadow.show_behind_parent = true
	add_child(_shadow)
	# Duas camadas, a de fora um pouco maior e mais fraca, para a borda ficar suave.
	for layer in [[1.0, 0.30], [1.07, 0.13]]:
		var shade := TextureRect.new()
		shade.texture = face
		shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shade.size = CardFace.SIZE
		shade.pivot_offset = CardFace.SIZE / 2
		shade.scale = Vector2.ONE * layer[0]
		shade.material = _material
		shade.self_modulate = Color(0, 0, 0, layer[1])
		_shadow.add_child(shade)
		_shades.append(shade)


# Mola: a carta fica para trás ao ser arrastada e balança ao parar.
func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	delta = minf(delta, 1.0 / 30.0)
	_height = lerpf(_height, lift, 1.0 - exp(-delta * 14.0))
	var drop := Vector2(5, 7).lerp(Vector2(24, 34), _height)
	_shadow.position = drop.rotated(-rotation) / scale.x
	for shade in _shades:
		if shade.texture != texture:
			shade.texture = texture
	var velocity := Vector2.ZERO if _last == Vector2.INF else (position - _last) / delta
	_last = position
	var target := look + Vector2(-velocity.y, velocity.x) * SPEED_TILT
	target = target.clamp(Vector2.ONE * -MAX_TILT, Vector2.ONE * MAX_TILT)
	_spin += ((target - _tilt) * 160.0 - _spin * 14.0) * delta
	_tilt += _spin * delta
	if _mirror != null:
		_mirror.sync(_tilt, _height)
		return
	_material.set_shader_parameter("tilt_x", _tilt.x)
	_material.set_shader_parameter("tilt_y", _tilt.y)


# Na mesa 3D a carta deixa de ser desenhada aqui e passa a existir no mundo da mesa, mas continua sendo esta que se move.
func mirror_to(stage: TableStage) -> void:
	if _mirror != null:
		return
	_mirror = CardMirror.new(self, stage)
	add_child(_mirror)
	self_modulate = Color(1.0, 1.0, 1.0, 0.0) # a sombra (filha) continua desenhada na mesa
	_material.set_shader_parameter("tilt_x", 0.0)
	_material.set_shader_parameter("tilt_y", 0.0)


# Sem a luz do cursor e das velas, sem a espessura do maço e sem o brilho: igual à folha de um monte desenhado chapado.
func flatten() -> void:
	_material.set_shader_parameter("relief", 0.0)
	_material.set_shader_parameter("thickness", 0.0)
	_material.set_shader_parameter("foil", 0.0)


# Vira a carta de lado para a frente, como se acabasse de ser baixada.
func flip_in() -> void:
	_tilt = Vector2(0.0, 1.45)


# A carta se levanta, gira até a nova posição e, se a face muda, vira no meio do caminho.
func turn_to(face: Texture2D, angle: float, size_scale: float, seconds := TURN_TIME) -> void:
	var old_face := texture
	var old_angle := rotation
	var old_scale := scale.x
	var step := func(t: float) -> void:
		var eased := smoothstep(0.0, 1.0, t)
		var hop := 1.0 + sin(t * PI) * 0.22
		var width := 1.0
		if face != old_face:
			width = absf(cos(eased * PI)) # de perfil no meio da virada
			if eased >= 0.5:
				texture = face
		rotation = lerp_angle(old_angle, angle, eased)
		var grown := lerpf(old_scale, size_scale, eased) * hop
		scale = Vector2(grown * width, grown)
		lift = sin(t * PI)
	create_tween().tween_method(step, 0.0, 1.0, seconds)


# A pedra cravada aparece na carta, de frente ou de costas.
func set_gem(gem: StringName) -> void:
	_material.set_shader_parameter("jewel", 0.0 if gem == &"" else 1.0)
	if gem != &"":
		_material.set_shader_parameter("jewel_tone", Gem.KINDS[gem][1])


func set_gold(value: float) -> void:
	_material.set_shader_parameter("gold", value)


func set_blood(value: float) -> void:
	_material.set_shader_parameter("blood", value)
	_shadow.modulate.a = 1.0 - smoothstep(1.0, 1.6, value) # a sombra some junto com o que já escorreu


# A carta vira terra, casca, moeda ou veludo (ver `matter` em card.gdshader).
func set_matter(kind: StringName, value: float, from := 1.0) -> void:
	_material.set_shader_parameter("matter", MATTERS[kind])
	_material.set_shader_parameter("matter_amount", value)
	_material.set_shader_parameter("matter_from", from)


# Leva a matéria de um ponto a outro. Devolve o tween para quem quiser esperar ou encadear.
func change_matter(kind: StringName, start: float, end: float, seconds: float, from := 1.0) -> Tween:
	var tween := create_tween()
	tween.tween_method(func(value: float) -> void: set_matter(kind, value, from), start, end, seconds) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return tween


func set_bone(value: float) -> void:
	_material.set_shader_parameter("bone", value)


# O metal sobe pela carta até cobrir tudo.
func turn_to_gold(seconds: float) -> void:
	set_gold(0.0)
	create_tween().tween_method(set_gold, 0.0, 1.0, seconds).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)


# O golpe rasga a carta. Com `heal`, as metades se juntam de novo e fica só a marca.
func tear_open(heal: bool) -> void:
	_material.set_shader_parameter("tear_seed", randf() * 50.0)
	_material.set_shader_parameter("tear_slant", randf_range(0.35, 0.65) * (1.0 if randf() < 0.5 else -1.0))
	var set_tear := func(value: float) -> void: _material.set_shader_parameter("tear", value)
	var tween := create_tween()
	tween.tween_method(func(value: float) -> void: _material.set_shader_parameter("tear_cut", value), 0.0, 1.2, 0.08)
	tween.parallel().tween_method(set_tear, 0.0, 1.0, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if heal:
		tween.tween_interval(0.18)
		tween.tween_method(set_tear, 1.0, 0.0, 0.2).set_ease(Tween.EASE_IN)


# A lembrança que fica mais nítida entra em foco. `done` é quanto do caminho já passou.
func focus_in(done: float, seconds: float) -> void:
	var left := 1.0 - done
	_material.set_shader_parameter("blur", left)
	modulate = Color.WHITE.lerp(Color(1.7, 1.55, 1.2), left)
	var tween := create_tween().set_parallel()
	tween.tween_method(func(value: float) -> void: _material.set_shader_parameter("blur", value), left, 0.0, seconds * left)
	tween.tween_property(self, "modulate", Color.WHITE, seconds * left)


# A tinta se desfaz até a carta ficar em branco. Devolve o tween para quem quiser encadear o fogo.
func forget_ink(seconds: float) -> Tween:
	var tween := create_tween()
	tween.tween_method(func(value: float) -> void: _material.set_shader_parameter("forget", value), 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE)
	return tween


# O contrário de queimar: a carta se forma da cinza para o papel inteiro.
func burn_in(seconds: float) -> Tween:
	_material.set_shader_parameter("burn_seed", randf() * 30.0)
	# A queimada começa no alto e desce; ao contrário, a carta se forma de baixo para cima.
	_material.set_shader_parameter("burn_origin", Vector2(0.5, -0.05))
	_material.set_shader_parameter("burn", 1.0)
	_shadow.modulate.a = 0.0 # a sombra só existiria antes da carta; a do monte já está lá
	var tween := create_tween()
	tween.tween_method(func(value: float) -> void: _material.set_shader_parameter("burn", value), 1.0, 0.0, seconds)
	return tween


func burn_away(seconds: float) -> void:
	_material.set_shader_parameter("burn_seed", randf() * 30.0)
	_material.set_shader_parameter("burn_origin", Vector2(randf_range(0.15, 0.85), 1.05))
	var tween := create_tween()
	tween.tween_method(func(value: float) -> void: _material.set_shader_parameter("burn", value), 0.0, 1.0, seconds)
	tween.parallel().tween_property(_shadow, "modulate:a", 0.0, seconds * 0.8)
	tween.tween_callback(queue_free)
