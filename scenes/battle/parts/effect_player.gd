class_name EffectPlayer
extends RefCounted

# As animações das habilidades e dos ataques: efeitos, magias, armadilhas, fios do Elo, golpes e estilhaços.
# Recebe o duelo e usa o estado dele (b); as funções vieram do battle.gd sem mudar a lógica.

const HIT_STOP := 0.11 # a pausa no instante do impacto
var _threads: Array = [] # os fios vermelhos do Elo
var _returns: Array = [] # cartas que voltam à mão ou ao monte, ou que são furtadas, e o manto de quem evoluiu: só depois de o golpe terminar

var _tributes := {} # gaveta do Súdito que caiu num ataque -> gaveta de quem recebe a moeda

var b: BattleScene


func _init(battle_scene: BattleScene) -> void:
	b = battle_scene


# Anima, uma de cada vez, o que as habilidades fizeram. Chamado antes de redesenhar a mesa,
# para a carta atingida ainda estar lá. `handled`: cartas cuja queda quem chamou anima.
# `only`: anima só as que saíram desta carta. `cast`: só as que esta magia causou.
func _play_effects(handled: Array = [], only := Vector2i(-1, -1), cast := 0) -> void:
	var i := 0
	while i < b._effects.size():
		var by: int = b._effects[i]["cast"]
		if (only.x >= 0 and (b._effects[i]["from"] != only or by > 0)) or (cast > 0 and by != cast):
			i += 1
			continue
		if b._effects[i]["kind"] == &"fx_retorno" or b._effects[i]["kind"] == &"fx_furto" or b._effects[i]["kind"] == &"fx_manto":
			_returns.append(b._effects.pop_at(i))
			continue
		await _play_effect(b._effects.pop_at(i), handled)
	if handled.is_empty():
		await _play_returns()


func _play_effect(event: Dictionary, handled: Array) -> void:
	var from: Vector2i = event["from"]
	var to: Vector2i = event["to"]
	var amount: int = event["amount"]
	var start := b._lane_center(from.x, from.y)
	var goal := b._life_spot(to.x) if to.y < 0 else b._lane_center(to.x, to.y)
	var source: CardSprite = b._table_nodes.get(from)
	if is_instance_valid(source):
		b._pulse(source)
	if String(event["kind"]).begins_with("fx_"):
		await _card_fx(event, start, goal, handled)
		return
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
				if statue.has_meta("front"): # estava virada: mostra quem é antes de virar ouro
					statue.turn_to(statue.get_meta("front"), statue.rotation, statue.scale.x)
			if from.x == BattleManager.ENEMY:
				b._voice.hush()
				b._react(&"ouro")
			# A Estátua age sozinha: o brilho sai da própria magia. Só o ouro da sala sai do terreno.
			var origin := b.TERRAIN_POS
			if from.y == BattleManager.FROM_SPELL:
				origin = SpellShow.ACT_AT
			await b._send(origin, goal, event["kind"])
			b._sfx.play(&"nitida", 0.0)
			_float_text(goal, "virou ouro!", Color("ffd35a"))
			if is_instance_valid(statue):
				statue.turn_to_gold(1.1)
			await b.get_tree().create_timer(1.3, false).timeout
		&"quebra":
			# A estátua antiga se parte para a sala dourar outra: o brilho do ouro bate nela, ela treme e estoura em lascas.
			var broken: CardSprite = b._table_nodes.get(to)
			var origin := SpellShow.ACT_AT if from.y == BattleManager.FROM_SPELL else b.TERRAIN_POS
			await b._send(origin, goal, &"ouro")
			if is_instance_valid(broken) and not handled.has(to):
				var still := broken.position
				var quake := b.create_tween()
				for step in 6:
					quake.tween_property(broken, "position", still + Vector2(randf_range(-5, 5), randf_range(-3, 3)), 0.05)
				quake.tween_property(broken, "position", still, 0.05)
				await quake.finished
				b._table_nodes.erase(to)
				_gold_shards(goal)
				_crumble(broken, goal)
			_float_text(goal, Idioma.t("quebrou!"), Color("ffd35a"))
			b._sfx.play(&"derrubar")
			_shake(7.0)
			await b.get_tree().create_timer(0.7, false).timeout
		&"prende":
			# A mão vai até a carta, pinça o ponto e deixa o fio cair dali.
			b._voice.hush()
			b.card_strings.hold(to.y)
			await b.rival_hand._hand_travel(b.rival_hand._reach_for(goal) + Vector2(0.0, -26.0), 0.7)
			b._enemy_hand.gripping = true
			b._sfx.play(&"pegar")
			await b.get_tree().create_timer(0.35, false).timeout
			b.card_strings.release(to.y)
			b._sfx.play(&"nitida", 0.0)
			_float_text(goal, "preso!", Color("f3e3bd"))
			await b.get_tree().create_timer(0.55, false).timeout
			b._enemy_hand.gripping = false
			b._enemy_target = b.ENEMY_REST
			await b.get_tree().create_timer(0.35, false).timeout
		&"leva":
			# O fio puxa a carta para o lado dele, e ela fica dele para sempre.
			b.card_strings.hold_spot(to)
			b._voice.hush()
			b._sfx.play(&"pegar")
			if is_instance_valid(source):
				source.z_index = 3
				source.lift = 1.0
				var pull := b.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
				pull.tween_property(source, "position", goal - b.FACE_SIZE / 2, 0.9)
				pull.tween_property(source, "rotation", b.SCATTER[to.x][to.y][1] * 1.2, 0.9)
				await pull.finished
			b._sfx.play(&"nitida", 0.0)
			_float_text(goal, "é dele agora!", Color("ffd35a"))
			await b.get_tree().create_timer(0.6, false).timeout
			b.card_strings.release_spot(to)
			b._refresh()
		&"estrondo", &"emboscada", &"armadilha", &"fio", &"birra":
			var trap: SpellShow = null
			if event["kind"] == &"armadilha":
				trap = await _spring_trap(from.x)
				start = SpellShow.ACT_AT
			else:
				if event["kind"] == &"birra":
					start = b._life_spot(from.x)
					b._enemy_hand.slap()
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
						var coin := _fall(victim, goal, to)
						if coin != null:
							await coin.finished
					else:
						victim.tear_open(true)
						_knock_back(victim, (goal - start).normalized(), false)
			await b.get_tree().create_timer(0.7 if event["killed"] else 0.45, false).timeout
			if trap != null:
				await trap.close()
		&"susto", &"garoa":
			# O Osso já mostra o osso endurecendo; só o que o rival perdeu precisa de texto.
			var marrow: bool = event.get("card") != null and event["card"].effects.any(func(effect: Effect) -> bool: return effect is EffectMarrow)
			if not marrow:
				_float_text(start, Idioma.t("%s!" % event["kind"]), Color("9fd0f0"))
			b._sfx.play(&"ataque", 0.1)
			await b._send(start, goal, event["kind"])
			b.life_hands.show() # só agora a mão sente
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


# A habilidade de uma carta exclusiva: quem age é a própria carta, que se move ou vira outra matéria.
func _card_fx(event: Dictionary, start: Vector2, goal: Vector2, handled: Array) -> void:
	var kind := StringName(String(event["kind"]).trim_prefix("fx_"))
	var card: CardSprite = b._table_nodes.get(event["to"])
	if kind == &"revelar":
		await _turn_up(event["to"])
		return
	elif kind == &"terra":
		var trap := await _spring_trap(1 - event["to"].x)
		b._sfx.play(&"caco", 0.2)
		_shake(3.0)
		if is_instance_valid(card):
			await card.change_matter(&"terra", 0.0, 1.0, 0.7).finished
		await trap.close()
		return
	elif kind == &"solta":
		b._sfx.play(&"caco", 0.2)
		if is_instance_valid(card):
			await card.change_matter(&"terra", 1.0, 2.0, 0.8).finished
		return
	elif kind == &"raiz":
		await _grow_bark(event, card, goal)
		return
	elif kind == &"tributo":
		# Derrubado num ataque, ele vira moeda junto com o golpe (ver _fall).
		if handled.has(event["from"]):
			_tributes[event["from"]] = event["to"]
		else:
			await _toss_coin(b._make_card(b, event.get("card"), start, -1, 0.0, b.CARD_SCALE), event["to"]).finished
		return
	b._sfx.play(&"nitida", 0.0)
	if kind == &"giro":
		_float_text(start, "roda!", Color("ffd35a"))
		await _spin_over(event, start)
		return
	elif kind == &"osso":
		return
	elif kind == &"banquete":
		await _blood_over(event, start)
		return
	await CardFx.play(b, start, kind, b.CARD_SCALE)


# Banquete: a carta sacrificada vira sangue, de cima para baixo, e escorre até se dissolver.
func _blood_over(event: Dictionary, start: Vector2) -> void:
	var whole: CardSprite = b._table_nodes.get(event["from"])
	if is_instance_valid(whole): # na vez do rival ela ainda está desenhada na mesa
		b._table_nodes.erase(event["from"])
		whole.queue_free()
	var ghost := b._make_card(b, event.get("card"), start, -1, 0.0, b.CARD_SCALE)
	ghost.z_index = 2 # abaixo da magia que está em cena
	b._sfx.play(&"apagar", 0.0)
	var melt := ghost.create_tween()
	melt.tween_method(ghost.set_blood, 0.0, 1.0, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	melt.tween_interval(0.2)
	melt.tween_method(ghost.set_blood, 1.0, 2.0, 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await melt.finished
	ghost.queue_free()
	# Um Súdito sacrificado já virou sangue: não volta para virar moeda.
	b._effects = b._effects.filter(func(next: Dictionary) -> bool: return next["kind"] != &"fx_tributo" or next["from"] != event["from"])


# Gazua: a carta de costas se levanta e vira de verdade. Várias viram em onda, uma logo atrás da outra.
func _turn_up(spot: Vector2i) -> void:
	var old: CardSprite = b._table_nodes.get(spot)
	if not is_instance_valid(old) or b.battle.board.get_creature(spot.x, spot.y) == null or old.texture != b._face_of(null):
		return # já caiu, ou a mão do rival já a virou
	var before := b._look(old)
	b._animate_turn(b._redraw_card(spot.x, spot.y), before)
	b._sfx.play(&"baixar")
	var more: bool = not b._effects.is_empty() and b._effects[0]["kind"] == &"fx_revelar"
	await b.get_tree().create_timer(0.16 if more else CardSprite.TURN_TIME + 0.1, false).timeout


# Raízes: a vizinha ferida ganha casca e musgo a partir do lado da Raiz, se cura e volta a ser papel.
func _grow_bark(event: Dictionary, card: CardSprite, goal: Vector2) -> void:
	var side := 1.0 if event["from"].y < event["to"].y else -1.0
	_float_text(goal, "+%d" % event["amount"], Color("a8d671"))
	b._sfx.play(&"florescer")
	if not is_instance_valid(card):
		return
	var grow := card.change_matter(&"casca", 0.0, 1.0, 0.6, side)
	grow.tween_interval(0.35)
	grow.tween_method(func(value: float) -> void: card.set_matter(&"casca", value, side), 1.0, 0.0, 0.5) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# As duas vizinhas crescem juntas.
	if not b._effects.is_empty() and b._effects[0]["kind"] == &"fx_raiz":
		await b.get_tree().create_timer(0.12, false).timeout
	else:
		await grow.finished


# Tributo: a carta vira ouro, os cantos somem até sobrar uma moeda só, e ela voa girando até a aliada mais forte,
# que a recebe e fica com os números novos.
func _toss_coin(card: CardSprite, to: Vector2i) -> Tween:
	if card.get_parent() != b:
		card.reparent(b) # sai da mesa antes de ela ser redesenhada
	card.z_index = 5
	b._sfx.play(&"nitida", 0.0)
	var goal := b._lane_center(to.x, to.y) - b.FACE_SIZE / 2
	var start := {}
	var toss := card.create_tween()
	toss.tween_method(card.set_gold, 0.0, 1.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	toss.tween_method(func(value: float) -> void: card.set_matter(&"moeda", value), 0.0, 1.0, 0.35) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	toss.tween_callback(func() -> void:
		start["at"] = card.position
		start["turn"] = card.rotation
		start["size"] = card.scale.x
		card.lift = 1.0
		b._sfx.play(&"pegar"))
	toss.tween_method(func(value: float) -> void:
		var s := smoothstep(0.0, 1.0, value)
		card.position = (start["at"] as Vector2).lerp(goal, s) + Vector2(0.0, -110.0 * sin(s * PI))
		card.rotation = lerpf(start["turn"], 0.0, s)
		var size_now: float = start["size"] * (lerpf(1.0, 0.75, s) + sin(s * PI) * 0.35)
		# Cara ou coroa: gira no próprio eixo, como moeda jogada para o alto.
		card.scale = Vector2(size_now, size_now * maxf(absf(cos(s * TAU * 2.0)), 0.06)), 0.0, 1.0, 0.85)
	toss.tween_callback(func() -> void:
		card.lift = 0.0
		b._sfx.play(&"carimbo")
		if b.battle.board.get_creature(to.x, to.y) != null:
			b._pulse(b._redraw_card(to.x, to.y)))
	# A moeda afunda na carta que a recebeu.
	toss.tween_property(card, "scale", Vector2.ONE * b.CARD_SCALE * 0.3, 0.25).set_ease(Tween.EASE_IN)
	toss.parallel().tween_property(card, "modulate:a", 0.0, 0.25)
	toss.tween_callback(card.queue_free)
	return toss


# Para quem vai a moeda do Súdito que caiu em `spot`, ou (-1, -1). Tira o aviso da fila, para a moeda não sair de novo.
func _take_tribute(spot: Vector2i) -> Vector2i:
	var to: Vector2i = _tributes.get(spot, Vector2i(-1, -1))
	_tributes.erase(spot)
	for event: Dictionary in b._effects:
		if event["kind"] == &"fx_tributo" and event["from"] == spot:
			to = event["to"]
	b._effects = b._effects.filter(func(event: Dictionary) -> bool: return event["kind"] != &"fx_tributo" or event["from"] != spot)
	return to


# A carta derrubada em `spot`: queima e se rasga, ou vira a moeda do tributo. Só a moeda devolve um tween, para esperar por ela.
func _fall(sprite: CardSprite, at: Vector2, spot: Vector2i) -> Tween:
	var heir := _take_tribute(spot)
	if heir.x >= 0:
		return _toss_coin(sprite, heir)
	_crumble(sprite, at)
	sprite.tear_open(false)
	return null


# Herdeiro: a cortina de veludo desce sobre ele, e quando sobe quem está ali é o Soberano.
func _raise_curtain(spot: Vector2i) -> void:
	b._evolved.erase(spot)
	var card: CardSprite = b._table_nodes.get(spot)
	var creature := b.battle.board.get_creature(spot.x, spot.y)
	if not is_instance_valid(card) or creature == null:
		return
	b._sfx.play(&"passar")
	var robe := card.change_matter(&"veludo", 0.0, 1.0, 0.8)
	robe.tween_callback(func() -> void: card.texture = b._face_of(creature.shown(), creature.hp))
	robe.tween_interval(0.35)
	robe.tween_callback(func() -> void: b._sfx.play(&"nitida", 0.0))
	robe.tween_method(func(value: float) -> void: card.set_matter(&"veludo", value), 1.0, 0.0, 0.8) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await robe.finished


# Furto: a carta levada sai da mão da vítima, gira até o lado do monte do ladrão e entra por baixo dele.
# A sua vai de frente, para você ver qual foi; a do rival, de costas.
func _steal_away(event: Dictionary) -> void:
	var thief: int = event["from"].x
	var mine: bool = thief == BattleManager.ENEMY
	var back: Texture2D = b._face_of(null)
	var pile: DeckPile = b._pile_counts[thief]
	var real: int = b.battle.decks[thief].size() + (b._held_draws if mine else 0)
	pile.count = maxi(real - 1, 0)
	var start := Vector2(640.0, 620.0 if mine else -40.0)
	if mine and b._hand.get_child_count() > b.battle.hands[BattleManager.PLAYER].size():
		# A mão ainda mostra a carta levada: é dali que ela sai.
		for held: CardSprite in b._hand.get_children():
			if held.get_meta("hand_index", -1) == event["amount"]:
				start = held.position + b.FACE_SIZE / 2
		b._refresh_hand()
	var sprite := b._make_card(b, event.get("card") if mine else null, start, -1, 0.0, b.HAND_SCALE if mine else b.CARD_SCALE)
	var face: Texture2D = sprite.texture
	sprite.z_index = 5
	sprite.lift = 1.0
	b._sfx.play(&"pegar")
	var from_pos := sprite.position
	var home := pile.position + pile.size / 2 - b.FACE_SIZE / 2
	var beside := home + Vector2(-120.0, 0.0)
	var from_scale := sprite.scale.x
	var flight := sprite.create_tween()
	flight.tween_method(func(value: float) -> void:
		var s := smoothstep(0.0, 1.0, value)
		sprite.position = from_pos.lerp(beside, s) + Vector2(0.0, (-90.0 if mine else 90.0) * sin(s * PI))
		# Meia volta: chega ao monte de costas. A do rival já sai assim.
		var width := cos(s * PI) if mine else 1.0
		sprite.texture = face if width >= 0.0 else back
		var grown := lerpf(from_scale, b.CARD_SCALE, s) + sin(s * PI) * 0.05
		sprite.scale = Vector2(grown * maxf(absf(width), 0.05), grown)
		sprite.rotation = lerpf(0.0, pile.rotation, s) + sin(s * TAU) * 0.2, 0.0, 1.0, 0.8)
	flight.tween_callback(func() -> void:
		sprite.lift = 0.0
		sprite.z_index = 0
		b.move_child(sprite, pile.get_index()) # por baixo do monte
		b._sfx.play(&"passar"))
	flight.tween_property(sprite, "position", home, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	flight.tween_callback(func() -> void:
		pile.count = real
		b._sfx.play(&"baixar"))
	flight.tween_interval(0.15)
	flight.tween_callback(sprite.queue_free)
	await flight.finished


# O Pião rodopia até a gaveta nova: a mesma carta gira em cima da mesa e pousa lá, sem aparecer do nada.
func _spin_over(event: Dictionary, start: Vector2) -> void:
	var spot: Vector2i = event["from"]
	var dest: Vector2i = event["to"]
	var sprite: CardSprite = b._table_nodes.get(spot)
	if not is_instance_valid(sprite) or dest == spot:
		await CardFx.play(b, start, &"giro", b.CARD_SCALE)
		return
	b._table_nodes.erase(spot)
	b._table_nodes[dest] = sprite
	CardFx.play(b, start, &"giro", b.CARD_SCALE)
	b._sfx.play(&"pegar")
	sprite.z_index = 3
	sprite.lift = 1.0
	var from_pos := sprite.position
	var from_turn := sprite.rotation
	var to_pos := b._lane_center(dest.x, dest.y) - b.FACE_SIZE / 2
	var to_turn: float = b.SCATTER[dest.x][dest.y][1]
	var base := sprite.scale
	var step := func(value: float) -> void:
		var s := smoothstep(0.0, 1.0, value)
		sprite.position = from_pos.lerp(to_pos, s)
		sprite.rotation = lerpf(from_turn, to_turn, s) + s * TAU * 2.0
		sprite.scale = base * (1.0 + sin(s * PI) * 0.18)
	var slide := sprite.create_tween()
	slide.tween_method(step, 0.0, 1.0, 0.8)
	await slide.finished
	sprite.rotation = to_turn
	sprite.scale = base
	sprite.lift = 0.0
	sprite.z_index = 0
	b._sfx.play(&"baixar")
	await b.get_tree().create_timer(0.2, false).timeout


# Depois da queda, as cartas que voltam (sem a carta da mesa para voar): uma cópia gira até a mão ou cai no monte.
func _play_returns() -> void:
	while not _returns.is_empty():
		var event: Dictionary = _returns.pop_front()
		if event["kind"] == &"fx_furto":
			await _steal_away(event)
			continue
		if event["kind"] == &"fx_manto":
			await _raise_curtain(event["to"])
			continue
		var spot: Vector2i = event["from"]
		await _fly_back(event, b._lane_center(spot.x, spot.y))


# Sem a carta que caiu na mesa (efeito disparado fora de um ataque): uma cópia dela gira até a mão do dono.
func _fly_back(event: Dictionary, start: Vector2) -> void:
	var spot: Vector2i = event["from"]
	var ghost := b._make_card(b, event.get("card"), start)
	await _spin_card(ghost, spot.x, event["amount"] != 1).finished


# Esta carta, a mesma que estava na mesa, é a que sai voando: gira no ar, mostrando frente e costas, até a mão do dono
# ou até o topo do monte, onde cai de costas, com um baque, e fica.
func _spin_card(sprite: CardSprite, side: int, to_pile: bool) -> Tween:
	var face: Texture2D = sprite.texture
	var back: Texture2D = b._face_of(null)
	var pile: DeckPile = b._pile_counts[side]
	var real: int = b.battle.decks[side].size() + (b._held_draws if side == BattleManager.ENEMY else 0)
	if to_pile:
		pile.count = maxi(real - 1, 0) # o monte já mostra o dano que sobrou; falta só a carta que cai
	sprite.z_index = 5
	sprite.lift = 1.0
	sprite.move_to_front()
	if to_pile:
		sprite.flatten()
	var base := Vector2.ONE * b.CARD_SCALE if to_pile else sprite.scale
	var from_pos := sprite.position
	var from_turn := sprite.rotation
	var landing := Vector2(640.0, 660.0 if side == BattleManager.PLAYER else -30.0)
	var end_turn := 0.0
	if to_pile:
		var pose := pile.top_pose(real)
		landing = pile.position + pile.size / 2 + (pose[0] as Vector2).rotated(pile.rotation)
		end_turn = pile.rotation + pose[1]
	var dest_pos := landing - b.FACE_SIZE / 2
	var arc := Vector2(0.0, -150.0 if side == BattleManager.PLAYER else 150.0)
	var turns := 1.5 if to_pile else 2.0
	var step := func(value: float) -> void:
		var s := smoothstep(0.0, 1.0, value)
		sprite.position = from_pos.lerp(dest_pos, s) + arc * sin(s * PI)
		var width := cos(s * TAU * turns)
		sprite.texture = face if width >= 0.0 else back
		var grown := (1.0 if to_pile else lerpf(1.0, 0.8, s)) + sin(s * PI) * 0.3
		sprite.scale = Vector2(base.x * grown * maxf(absf(width), 0.05), base.y * grown)
		sprite.rotation = lerpf(from_turn, end_turn, s) + sin(s * TAU) * 0.35 * (1.0 - s)
	b._sfx.play(&"pegar")
	var flight := sprite.create_tween()
	flight.tween_method(step, 0.0, 1.0, 1.0)
	if to_pile:
		flight.tween_callback(func() -> void:
			sprite.lift = 0.0
			b._sfx.play(&"baixar")
			_shake(3.0)
			pile.count = real) # a folha de verdade surge por baixo da carta que pousou
		flight.tween_interval(0.35)
	flight.tween_property(sprite, "modulate:a", 0.0, 0.3)
	flight.tween_callback(sprite.queue_free)
	return flight


# O efeito já vai ser cumprido pela própria carta da mesa: tira da fila o voo de cópia daquela gaveta
# e diz para onde ela foi de verdade (1 mão, 2 monte), ou 0 se não voltou.
func _take_return(spot: Vector2i) -> int:
	var where := 0
	for event: Dictionary in _returns:
		if event["kind"] == &"fx_retorno" and event["from"] == spot:
			where = event["amount"]
	_returns = _returns.filter(func(event: Dictionary) -> bool: return event["kind"] != &"fx_retorno" or event["from"] != spot)
	return where


# A sua magia: ela se mostra no centro, e só depois de lida age. As cartas que ela compra saem do monte com ela ainda em cena.
func _play_cast(index: int, choice: int, at: Vector2) -> void:
	var player := BattleManager.PLAYER
	var spell: CardData = b.battle.hands[player][index]
	b._busy = true
	b._refresh()
	b._hand.get_child(index).visible = false
	b._candles.set_focus(b.battle.essence[player] - spell.cost) # as velas pagam ao jogar, não depois da leitura
	var show := await _present(spell, player, "usou", at, 0.0, b.HAND_SCALE, SpellShow.SPELL_TIME)
	var hand_before: int = b.battle.hands[player].size()
	b.battle.cast(player, index, choice)
	b._refresh()
	var drawn: int = b.battle.hands[player].size() - (hand_before - 1)
	var coming: Array = []
	for i in maxi(drawn, 0):
		var fresh: CardSprite = b._hand.get_child(b._hand.get_child_count() - 1 - i)
		fresh.visible = false
		coming.append(fresh)
	b._remember(player, spell, "usou", _outcome(b.battle.casts, drawn))
	await _play_effects([], Vector2i(-1, -1), b.battle.casts)
	var pile := Vector2(b.PILE_X, b.PILE_Y[player])
	if not coming.is_empty():
		# Um fio de luz da carta até o monte.
		await b._send(SpellShow.ACT_AT, pile, &"cura")
		_float_text(pile + Vector2(0, -60), Idioma.t("+%d carta") % coming.size(), Color("f3e3bd"))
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
	await show.close()
	b._busy = false
	b._refresh()


# Põe a carta em cena, espera a leitura e a deixa no alto, pronta para agir. Quem chamou a fecha depois que ela agir.
func _present(card: CardData, side: int, did: String, from: Vector2, turn: float, from_scale: float, seconds: float) -> SpellShow:
	var show := SpellShow.new(b, card, b._who(side, did))
	b.add_child(show)
	b._show = show
	b._sfx.play(&"baixar")
	Sfx.hush(int(seconds * 1000.0) + 1200)
	await show.open(card, from, turn, from_scale)
	await show.hold(seconds)
	await show.step_aside()
	return show


# O que a magia número `cast` fez, em frases para o histórico.
func _outcome(cast: int, drawn: int) -> Array:
	var lines: Array = []
	var turned := 0
	for event: Dictionary in b._effects:
		if event["cast"] != cast:
			continue
		match event["kind"]:
			&"ouro":
				var statue := b.battle.board.get_creature(event["to"].x, event["to"].y)
				if statue != null:
					lines.append(Idioma.t("%s virou ouro") % Idioma.t(statue.shown().title))
			&"fx_banquete":
				lines.append(Idioma.t("Sacrificada: %s") % Idioma.t(event["card"].title))
			&"fx_revelar":
				turned += 1
	if turned > 0:
		lines.append(Idioma.t("Cartas reveladas: %d") % turned)
	if drawn > 0:
		lines.append(Idioma.t("Cartas compradas: %d") % drawn)
	return lines


# A armadilha vira e entra em cena, como uma magia.
func _spring_trap(side: int) -> SpellShow:
	var home := Vector2(b.PILE_X, b.PILE_Y[side]) + b.ARM_AT
	var hidden: CardSprite = b._armed_cards[side]
	if is_instance_valid(hidden):
		hidden.visible = false
	b._remember(side, b.battle.sprung, "disparou")
	return await _present(b.battle.sprung, side, "disparou", home, b.ARM_TILT[side], b.CARD_SCALE * 0.9, SpellShow.TRAP_TIME)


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


# O golpe da carta na gaveta `lane` contra `target` (gaveta rival ou a mão).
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
	var goal := b._life_spot(other) if direct else b._lane_center(other, target)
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
	# O Osso se prepara para o golpe: endurece em osso branco enquanto o atacante toma impulso.
	var hardens := not direct and is_instance_valid(victim) and defender_card.effects.any(func(effect: Effect) -> bool: return effect is EffectMarrow)
	if hardens:
		victim.create_tween().tween_method(victim.set_bone, 0.0, 1.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		b._sfx.play(&"nitida", 0.0)

	# Antes de bater, a carta recua e toma impulso.
	var windup := b.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	windup.tween_property(card, "position", home - along * 26.0, 0.17)
	windup.tween_property(card, "scale", Vector2.ONE * b.CARD_SCALE * 1.14, 0.17)
	if direct: # vira de frente para a mão que vai atingir
		windup.tween_property(card, "rotation", b._pile_angle(side, lane), 0.17)
	await windup.finished
	if hardens:
		await b.get_tree().create_timer(0.55, false).timeout

	b._sfx.play(&"ataque", 0.1)
	var lunge := b.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	lunge.tween_property(card, "position", home.lerp(goal - b.FACE_SIZE / 2, 0.65), 0.1)
	lunge.tween_property(card, "scale", Vector2.ONE * b.CARD_SCALE, 0.1)
	await lunge.finished

	b.life_hands.holding = true
	var report := b.battle.attack(lane, target)
	# A emboscada pode derrubar quem atacou antes de o golpe chegar.
	var stopped: bool = (report["flipped"] and report["attacker_killed"] and report["damage"] == 0) or report["negated"]
	# Quem atacou e quem apanhou caem junto com o golpe, mais abaixo.
	await _play_effects([Vector2i(side, lane), Vector2i(other, target)])
	b.life_hands.holding = false
	b.life_hands.show()
	if not stopped:
		b._hearth.flare(goal)
		if b._hearth.burning:
			b._sfx.play(&"labareda")
		b._cellar.jolt(goal)
		if b._cellar.closing:
			b._sfx.play(&"abrigo")
		if not direct: # o da mão ela mesma mostra
			_float_text(goal, "-%d" % report["damage"], Color("ff6b5a"))
			b._sfx.play(&"derrubar" if report["killed"] else &"golpe")
		if report["counter"] > 0:
			_float_text(from, "-%d" % report["counter"], Color("ff6b5a"))
		if victim:
			_paper_scraps(goal)
			if not report["killed"]:
				victim.tear_open(true)
	var flying: Tween = null # a carta que voa (para a mão, para o monte ou como moeda) em vez de se desfazer
	if report["killed"] and victim:
		b._table_nodes.erase(Vector2i(other, target))
		var went := _take_return(Vector2i(other, target))
		if went > 0:
			flying = _spin_card(victim, other, went == 2)
		else:
			flying = _fall(victim, goal, Vector2i(other, target))
	if victim and not stopped and flying == null:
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
		var came := _take_return(Vector2i(side, lane))
		if came > 0:
			card.lift = 0.0
			await _spin_card(card, side, came == 2).finished
		else:
			var coin := _fall(card, card.position + b.FACE_SIZE / 2, Vector2i(side, lane))
			b._sfx.play(&"derrubar")
			if coin != null:
				await coin.finished
			await b.get_tree().create_timer(0.3, false).timeout
	else:
		if report["counter"] > 0:
			card.tear_open(true)
		var back := b.create_tween()
		back.tween_property(card, "position", home, 0.18)
		back.parallel().tween_property(card, "rotation", rest, 0.18)
		card.lift = 0.0
		await back.finished
	if flying != null and flying.is_running():
		await flying.finished
	await b.get_tree().create_timer(0.25, false).timeout
	await _play_returns()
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


# Lascas de ouro que estouram da estátua quebrada: as lascas de papel, douradas e mais fortes.
func _gold_shards(at: Vector2) -> void:
	_paper_scraps(at)
	var bits: CPUParticles2D = b.get_child(b.get_child_count() - 1)
	bits.amount = 34
	bits.lifetime = 0.9
	bits.initial_velocity_min = 120.0
	bits.initial_velocity_max = 320.0
	var shine := Gradient.new()
	shine.set_color(0, Color("ffe08a"))
	shine.set_color(1, Color(0.85, 0.55, 0.1, 0.0))
	bits.color_ramp = shine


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
