class_name EffectPlayer
extends RefCounted

# As animações das habilidades e dos ataques: efeitos, magias, armadilhas, fios do Elo, golpes e estilhaços.
# Recebe o duelo e usa o estado dele (b); as funções vieram do battle.gd sem mudar a lógica.

const HIT_STOP := 0.11 # a pausa no instante do impacto
var _threads: Array = [] # os fios vermelhos do Elo

var b: BattleScene


func _init(battle_scene: BattleScene) -> void:
	b = battle_scene


# Anima, uma de cada vez, o que as habilidades fizeram. Chamado antes de redesenhar a mesa,
# para a carta atingida ainda estar lá. `handled`: cartas cuja queda quem chamou anima.
# `only`: anima só as que saíram desta carta.
func _play_effects(handled: Array = [], only := Vector2i(-1, -1)) -> void:
	var i := 0
	while i < b._effects.size():
		if only.x >= 0 and b._effects[i]["from"] != only:
			i += 1
			continue
		await _play_effect(b._effects.pop_at(i), handled)


func _play_effect(event: Dictionary, handled: Array) -> void:
	var from: Vector2i = event["from"]
	var to: Vector2i = event["to"]
	var amount: int = event["amount"]
	var start := b._lane_center(from.x, from.y)
	var goal := Vector2(b.PILE_X, b.PILE_Y[to.x]) if to.y < 0 else b._lane_center(to.x, to.y)
	var source: CardSprite = b._table_nodes.get(from)
	if is_instance_valid(source):
		b._pulse(source)
	match event["kind"]:
		&"elo":
			await _break_bond(from, to)
		&"cofre":
			b._voice.hush()
			b._react(&"cofre")
			await b.terrain_view._place_vault()
		&"ouro":
			var statue: CardSprite = b._table_nodes.get(to)
			if is_instance_valid(statue):
				statue.set_gold(0.0)
			b._voice.hush()
			b._react(&"ouro")
			await b._send(b.TERRAIN_POS, goal, event["kind"])
			b._sfx.play(&"nitida", 0.0)
			_float_text(goal, "virou ouro!", Color("ffd35a"))
			if is_instance_valid(statue):
				statue.turn_to_gold(1.1)
			await b.get_tree().create_timer(1.3, false).timeout
		&"estrondo", &"emboscada", &"tiro", &"armadilha":
			if event["kind"] == &"tiro":
				b._react(&"tiro")
				start = await b.rival_hand._draw_gun(goal)
			elif event["kind"] == &"armadilha":
				start = await _spring_trap(from.x)
			else:
				_float_text(start, Idioma.t("%s!" % event["kind"]), Color("ffd35a"))
				b._sfx.play(&"ataque", 0.1)
			await b._send(start, goal, event["kind"])
			_float_text(goal, "-%d" % amount, Color("ff6b5a"))
			b._sfx.play(&"derrubar" if event["killed"] else &"golpe")
			_shake(8.0 if event["killed"] else 4.0)
			var victim: CardSprite = b._table_nodes.get(to)
			if is_instance_valid(victim):
				_paper_scraps(goal)
				if not handled.has(to):
					if event["killed"]:
						b._table_nodes.erase(to)
						_crumble(victim, goal)
						victim.tear_open(false)
					else:
						victim.tear_open(true)
						_knock_back(victim, (goal - start).normalized(), false)
			await b.get_tree().create_timer(0.7 if event["killed"] else 0.45, false).timeout
			if event["kind"] == &"tiro":
				await b.rival_hand._holster_gun()
		&"susto", &"garoa":
			_float_text(start, Idioma.t("%s!" % event["kind"]), Color("9fd0f0"))
			b._sfx.play(&"ataque", 0.1)
			await b._send(start, goal, event["kind"])
			_float_text(goal, Idioma.t("-%d memória(s)") % amount, Color("9fd0f0"))
			b._sfx.play(&"apagar")
			# A lembrança sai do monte e queima no ar.
			var lost := b._make_card(b, null, goal)
			lost.z_index = 2
			lost.create_tween().tween_property(lost, "position", lost.position + Vector2(-46, -34), 0.35)
			lost.burn_away(0.8)
			await b.get_tree().create_timer(0.45, false).timeout
		&"cura":
			await b._send(start, goal, event["kind"])
			_float_text(goal, "+%d" % amount, Color("a8d671"))
			b._sfx.play(&"florescer")
			await b.get_tree().create_timer(0.3, false).timeout
		&"compra":
			_float_text(start, Idioma.t("+%d carta") % amount, Color("f3e3bd"))
			b._sfx.play(&"comprar")
			await b.get_tree().create_timer(0.45, false).timeout


# A magia sobe até o meio da mesa, age e queima; as cartas compradas saem do monte para a mão.
func _play_cast(spell: CardData, at: Vector2, hand_before: int) -> void:
	var player := BattleManager.PLAYER
	b._busy = true
	b._end_button.disabled = true
	var drawn: int = b.battle.hands[player].size() - (hand_before - 1)
	var coming: Array = []
	for i in maxi(drawn, 0):
		var fresh: CardSprite = b._hand.get_child(b._hand.get_child_count() - 1 - i)
		fresh.visible = false
		coming.append(fresh)
	var pile := Vector2(b.PILE_X, b.PILE_Y[player])
	var middle := Vector2(640, 300)
	var shown := b._make_card(b, spell, at, -1, 0.0, b.HAND_SCALE)
	shown.z_index = 3
	shown.lift = 0.6
	b._sfx.play(&"baixar")
	var rise := b.create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	rise.tween_property(shown, "position", middle - b.FACE_SIZE / 2, 0.35)
	rise.tween_property(shown, "scale", Vector2.ONE * b.CARD_SCALE * 1.5, 0.35)
	await rise.finished
	_float_text(middle + Vector2(0, -110), Idioma.t(spell.title) + "!", Color("ffd35a"))
	if not coming.is_empty():
		# Um fio de luz da carta até o monte, e a carta se desfaz.
		await b._send(middle, pile, &"cura")
		_float_text(pile + Vector2(0, -60), Idioma.t("+%d carta") % coming.size(), Color("f3e3bd"))
	b._sfx.play(&"queimar")
	shown.burn_away(0.9)
	Embers.burst(b, middle, b.FACE_SIZE * b.CARD_SCALE * 1.5, 0.0)
	await b.get_tree().create_timer(0.35, false).timeout
	for card: CardSprite in coming:
		if not is_instance_valid(card):
			continue
		var home := card.position
		var turn := card.rotation
		var size_home := card.scale
		card.visible = true
		card.position = pile - b.FACE_SIZE / 2
		card.scale = Vector2.ONE * b.CARD_SCALE
		card.rotation = b.PILE_TILT[player]
		card.lift = 1.0
		b._sfx.play(&"comprar")
		var flight := card.create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
		flight.tween_property(card, "position", home, 0.32)
		flight.tween_property(card, "scale", size_home, 0.32)
		flight.tween_property(card, "rotation", turn, 0.32)
		await b.get_tree().create_timer(0.22, false).timeout
	await b.get_tree().create_timer(0.3, false).timeout
	b._busy = false
	b._refresh()


# A armadilha vira, aparece sobre a mesa e dispara. Devolve de onde o golpe parte.
func _spring_trap(side: int) -> Vector2:
	var home := Vector2(b.PILE_X, b.PILE_Y[side]) + b.ARM_AT
	var hidden: CardSprite = b._armed_cards[side]
	if is_instance_valid(hidden):
		hidden.visible = false
	var shown := b._make_card(b, b.battle.sprung, home, -1, b.ARM_TILT[side], b.CARD_SCALE * 0.9)
	shown.z_index = 3
	shown.lift = 0.6
	b._sfx.play(&"baixar")
	var rise := b.create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var middle := Vector2(520, 300)
	rise.tween_property(shown, "position", middle - b.FACE_SIZE / 2, 0.35)
	rise.tween_property(shown, "scale", Vector2.ONE * b.CARD_SCALE * 1.5, 0.35)
	rise.tween_property(shown, "rotation", 0.0, 0.35)
	await rise.finished
	_float_text(middle + Vector2(0, -110), Idioma.t(b.battle.sprung.title) + "!", Color("ffd35a"))
	await b.get_tree().create_timer(0.35, false).timeout
	shown.burn_away(0.9)
	Embers.burst(b, middle, b.FACE_SIZE * b.CARD_SCALE * 1.5, 0.0)
	return middle


# A carta arquivada pega fogo onde foi solta.
func _burn(card: CardData, at: Vector2, to := b.DISCARD_POS, tilt := b.DISCARD_TILT, card_scale := b.HAND_SCALE) -> CardSprite:
	var ghost := b._make_card(b, card, at, -1, tilt, card_scale)
	ghost.z_index = 2
	ghost.lift = 0.4
	b.create_tween().tween_property(ghost, "position", to - b.FACE_SIZE / 2, 0.2)
	ghost.burn_away(1.1)

	Embers.burst(b, to, b.FACE_SIZE * card_scale, tilt)
	return ghost


# Um fio vermelho, um pouco frouxo, entre cada carta com Elo e a que ela protege.
func _draw_threads() -> void:
	for thread: Line2D in _threads:
		thread.queue_free()
	_threads.clear()
	for side in 2:
		for lane in Board.LANES:
			var keeper := b.battle.board.get_creature(side, lane)
			if keeper == null or keeper.face_down or keeper.bond == null:
				continue
			for other in Board.LANES:
				if b.battle.board.get_creature(side, other) == keeper.bond:
					_threads.append(_thread(b._lane_center(side, lane), b._lane_center(side, other)))


func _thread(from: Vector2, to: Vector2) -> Line2D:
	var thread := Line2D.new()
	var start := from + Vector2(0, b.CARD_SIZE.y * 0.36)
	var end := to + Vector2(0, b.CARD_SIZE.y * 0.36)
	for i in 21:
		var t := i / 20.0
		thread.add_point(start.lerp(end, t) + Vector2(0, sin(t * PI) * 26.0))
	thread.width = 3.0
	thread.default_color = Color("c8323c")
	thread.antialiased = true
	thread.z_index = 1
	for point in [start, end]:
		var knot := Polygon2D.new()
		var ring := PackedVector2Array()
		for i in 10:
			ring.append(point + Vector2.from_angle(i * TAU / 10) * 4.5)
		knot.polygon = ring
		knot.color = Color("e0555a")
		thread.add_child(knot)
	b.add_child(thread)
	return thread


# O fio puxa: quem tem o Elo se desfaz e a outra fica.
func _break_bond(from: Vector2i, to: Vector2i) -> void:
	var start := b._lane_center(from.x, from.y)
	var goal := b._lane_center(to.x, to.y)
	var thread := _thread(start, goal)
	var pull := thread.create_tween()
	pull.tween_property(thread, "width", 9.0, 0.25)
	pull.tween_property(thread, "modulate:a", 0.0, 0.5)
	pull.tween_callback(thread.queue_free)
	b._sfx.play(&"apagar", 0.0)
	_float_text(goal, "no lugar dela!", Color("ff8a8f"))
	await b.get_tree().create_timer(0.3, false).timeout
	var keeper: CardSprite = b._table_nodes.get(from)
	if is_instance_valid(keeper):
		b._table_nodes.erase(from)
		_crumble(keeper, start)
		b._sfx.play(&"derrubar")
	var saved: CardSprite = b._table_nodes.get(to)
	if is_instance_valid(saved):
		saved.modulate = Color(1.8, 1.2, 1.2)
		saved.create_tween().tween_property(saved, "modulate", Color.WHITE, 0.6)
	await b.get_tree().create_timer(0.8, false).timeout


# O golpe da carta na gaveta `lane` contra `target` (gaveta rival ou o monte).
func _animate_attack(lane: int, target: int) -> void:
	var side := b.battle.active
	var other := 1 - side
	var direct := target == BattleManager.DIRECT
	var card: CardSprite = b._table_nodes[Vector2i(side, lane)]
	var home := card.position
	var rest: float = card.get_meta("rest", card.rotation)
	if card.has_meta("turning"):
		(card.get_meta("turning") as Tween).kill()
	var from := b._lane_center(side, lane)
	var goal := Vector2(b.PILE_X, b.PILE_Y[other]) if direct else b._lane_center(other, target)
	var along := (goal - from).normalized()
	var victim: CardSprite = null if direct else b._table_nodes.get(Vector2i(other, target))
	var defender: Creature = null if direct else b.battle.board.get_creature(other, target)
	var defender_card: CardData = null if direct else defender.data
	card.move_to_front()
	card.lift = 0.8
	# Quem tem uma armadilha armada escolhe se ela dispara neste ataque.
	if side == BattleManager.ENEMY and b.battle.traps[BattleManager.PLAYER] != null:
		var answer := await b._ask_action(b.battle.traps[BattleManager.PLAYER].title, [["ativar", "Ativar"], ["deixar", "Deixar passar"]],
				Vector2(170, b.PILE_Y[BattleManager.PLAYER] + 70)) # à esquerda, sem cobrir quem ataca
		b.battle.hold_trap = answer != "ativar"
	# Carta virada se revela antes de apanhar.
	if defender != null and defender.face_down:
		victim.set_meta("card", defender.data)
		victim.turn_to(b._face_of(defender.data, defender.hp), victim.rotation, victim.scale.x)
		b._sfx.play(&"baixar")
		await b.get_tree().create_timer(0.7, false).timeout
	var finishing := b._ends_duel(lane, target)
	if finishing:
		b._slow_down(goal)

	# Antes de bater, a carta recua e toma impulso.
	var windup := b.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	windup.tween_property(card, "position", home - along * 26.0, 0.17)
	windup.tween_property(card, "scale", Vector2.ONE * b.CARD_SCALE * 1.14, 0.17)
	if direct: # vira de frente para o monte que vai atingir
		windup.tween_property(card, "rotation", b._pile_angle(side, lane), 0.17)
	await windup.finished

	b._sfx.play(&"ataque", 0.1)
	var lunge := b.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	lunge.tween_property(card, "position", home.lerp(goal - b.FACE_SIZE / 2, 0.65), 0.1)
	lunge.tween_property(card, "scale", Vector2.ONE * b.CARD_SCALE, 0.1)
	await lunge.finished

	var report := b.battle.attack(lane, target)
	# A emboscada pode derrubar quem atacou antes de o golpe chegar.
	var stopped: bool = (report["flipped"] and report["attacker_killed"] and report["damage"] == 0) or report["negated"]
	# Quem atacou e quem apanhou caem junto com o golpe, mais abaixo.
	await _play_effects([Vector2i(side, lane), Vector2i(other, target)])
	if not stopped:
		b._hearth.flare(goal)
		if b._hearth.burning:
			b._sfx.play(&"labareda")
		b._cellar.jolt(goal)
		if b._cellar.closing:
			b._sfx.play(&"abrigo")
		var text := "-%d" % report["damage"]
		if direct:
			text += Idioma.t(" memória(s)")
		_float_text(goal, text, Color("ff6b5a"))
		b._sfx.play(&"derrubar" if report["killed"] else &"golpe")
		if direct:
			b._sfx.play(&"apagar")
		if report["counter"] > 0:
			_float_text(from, "-%d" % report["counter"], Color("ff6b5a"))
		if report["overflow"] > 0:
			_float_text(Vector2(b.PILE_X, b.PILE_Y[other]), Idioma.t("-%d memória(s)") % report["overflow"], Color("ff6b5a"))
			b._sfx.play(&"apagar")
		if victim:
			_paper_scraps(goal)
			if not report["killed"]:
				victim.tear_open(true)
	if report["killed"] and victim:
		b._table_nodes.erase(Vector2i(other, target))
		_crumble(victim, goal)
		victim.tear_open(false)
	if victim and not stopped:
		_knock_back(victim, along, report["killed"])
	if (side == BattleManager.ENEMY and report["killed"]) or (side == BattleManager.PLAYER and report["attacker_killed"]):
		b._react(&"perdeu")
	_shake(9.0 if report["killed"] or direct or report["attacker_killed"] else 4.0)
	await b.get_tree().create_timer(HIT_STOP, false).timeout
	if finishing:
		# Segura o instante em tempo real antes de o jogo voltar ao normal.
		await b.get_tree().create_timer(0.9, false, false, true).timeout
		b._normal_speed()

	if report["attacker_killed"]:
		b._table_nodes.erase(Vector2i(side, lane))
		_crumble(card, card.position + b.FACE_SIZE / 2)
		card.tear_open(false)
		b._sfx.play(&"derrubar")
		await b.get_tree().create_timer(0.3, false).timeout
	else:
		if report["counter"] > 0:
			card.tear_open(true)
		var back := b.create_tween()
		back.tween_property(card, "position", home, 0.18)
		back.parallel().tween_property(card, "rotation", rest, 0.18)
		card.lift = 0.0
		await back.finished
	await b.get_tree().create_timer(0.25, false).timeout
	b._refresh()


# A carta atingida é empurrada; se sobreviver, volta balançando.
func _knock_back(card: CardSprite, along: Vector2, killed: bool) -> void:
	var home := card.position
	var turn := card.rotation
	var push := card.create_tween()
	push.tween_property(card, "position", home + along * (38.0 if killed else 26.0), 0.07).set_ease(Tween.EASE_OUT)
	push.parallel().tween_property(card, "rotation", turn + randf_range(0.1, 0.22) * (1.0 if randf() < 0.5 else -1.0), 0.07)
	if killed:
		return
	push.tween_property(card, "position", home, 0.32).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	push.parallel().tween_property(card, "rotation", turn, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _shake(strength: float) -> void:
	b._treasury.jolt(strength)
	if not Settings.shake:
		return
	var tween := b.create_tween()
	for offset in [Vector2(0.6, 1.0), Vector2(-0.8, -0.5), Vector2(0.5, -0.3), Vector2(-0.2, 0.2), Vector2.ZERO]:
		tween.tween_property(b, "position", offset * strength, 0.035)


# A carta derrubada queima no lugar e solta cinzas.
func _crumble(card: CardSprite, at: Vector2) -> void:
	card.reparent(b) # sai da mesa antes de ela ser redesenhada
	card.z_index = 2
	card.burn_away(1.0)

	var ashes := Ashes.new(b.CARD_SIZE / 2)
	ashes.position = at
	b.add_child(ashes)


# Lascas de papel que saltam da carta no golpe.
func _paper_scraps(at: Vector2) -> void:
	var bits := CPUParticles2D.new()
	bits.texture = VfxTextures.flake()
	bits.position = at
	bits.z_index = 3
	bits.amount = 18
	bits.lifetime = 0.6
	bits.one_shot = true
	bits.explosiveness = 0.95
	bits.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	bits.emission_rect_extents = Vector2(8, b.CARD_SIZE.y * 0.35)
	bits.direction = Vector2.UP
	bits.spread = 180.0
	bits.initial_velocity_min = 50.0
	bits.initial_velocity_max = 170.0
	bits.gravity = Vector2(0, 340)
	bits.angular_velocity_min = -500.0
	bits.angular_velocity_max = 500.0
	bits.scale_amount_min = 0.25
	bits.scale_amount_max = 0.6
	var fade := Gradient.new()
	fade.set_color(0, Color("f3e8cd"))
	fade.set_color(1, Color(0.8, 0.68, 0.48, 0.0))
	bits.color_ramp = fade
	b.add_child(bits)
	bits.emitting = true
	bits.finished.connect(bits.queue_free)


func _float_text(at: Vector2, text: String, color: Color) -> void:
	var label := b._add_label(b, at - Vector2(120, 20), 240)
	label.text = text
	label.add_theme_font_override("font", UiStyle.title_font(0.6))
	label.add_theme_font_size_override("font_size", 38)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	label.z_index = 3
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", label.position.y - 50, 0.8)
	tween.tween_callback(label.queue_free)
