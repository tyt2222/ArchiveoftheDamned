class_name RivalHand
extends RefCounted

# A mão do rival: busca, carrega e pousa as cartas, aponta, furta e saca a arma.
# Recebe o duelo e usa o estado dele (b); as funções vieram do battle.gd sem mudar a lógica.

const GRIP := 40.0 # a carta sobra além da ponta dos dedos, para aparecer
const HAND_REACH := 0.3 # quanto ela avança em direção às gavetas
const THEFT_CREEP := 1.3
const THEFT_ESCAPE := 1.7
const THEFT_EXIT := Vector2(110, -130) # foge pelo canto, sem passar atrás do balão de fala
var _theft_wait := 2 # turnos do rival até ele tentar furtar

var b: BattleScene


func _init(battle_scene: BattleScene) -> void:
	b = battle_scene


# Centro da carta que a mão está segurando.
func _held_point() -> Vector2:
	return b._enemy_hand.position + Vector2(0, GRIP).rotated(b._enemy_hand.rotation)


# Onde a ponta dos dedos precisa estar para a carta ficar em `center`.
func _reach_for(center: Vector2) -> Vector2:
	return center - Vector2(0, GRIP).rotated(b.HAND_ANGLE)


func _carry_card() -> void:
	b._carried = b._make_card(b._table_cards, null, _held_point(), -1, b._enemy_hand.rotation)
	b._carried.z_index = 1
	b._carried.lift = 1.0


func point_at(target: Vector2) -> void:
	b._point_target = target


func stop_pointing() -> void:
	b._point_target = Vector2.INF


# Avança só um pouco em direção ao ponto, sem mostrar o fim do braço.
func _lean(target: Vector2) -> Vector2:
	var at := b.ENEMY_REST.lerp(target, HAND_REACH)
	at.y = minf(at.y, HandRig.ARM_LENGTH * b.HAND_ART_SCALE * cos(b.HAND_ANGLE) - 12.0)
	return at


# Para cada carta jogada: a mão busca no topo da tela, traz à mostra e baixa.
func _enemy_reach(before: Array) -> void:
	var after := b._enemy_lanes()
	var side := BattleManager.ENEMY
	# Primeiro o que ele mexeu no que já estava na mesa.
	for lane in Board.LANES:
		if after[lane] == null or before[lane] == null or after[lane][0] != before[lane][0] or after[lane] == before[lane]:
			continue
		b._enemy_target = _reach_for(b._lane_center(side, lane))
		await b._hand_pause(0.45)
		var old := b._look(b._table_nodes[Vector2i(side, lane)])
		b._animate_turn(b._redraw_card(side, lane), old)
		b._sfx.play(&"baixar" if before[lane][1] and not after[lane][1] else &"passar", 0.0)
		await b.get_tree().create_timer(CardSprite.TURN_TIME, false).timeout
		await b.effect_player._play_effects([], Vector2i(side, lane))
		await b._hand_pause(0.2)
	# Depois o que ele jogou, na ordem em que jogou.
	var placed: Array = []
	for move: Dictionary in b.battle.ai_memory.get("moves", []):
		match move["kind"]:
			&"place":
				for lane in Board.LANES:
					if after[lane] != null and after[lane][0] == move["creature"] and not placed.has(lane):
						placed.append(lane)
						await _hand_summons(lane)
			&"cast":
				await _hand_casts(move)
			&"arm":
				await _hand_places(Vector2(b.PILE_X, b.PILE_Y[side]) + b.ARM_AT)
				b._show_armed()
				b._remember(side, null, "armou", [], true)
				await b._hand_pause(1.1 + b._enemy_hand.profile.linger)
			&"terrain":
				await _hand_lays_terrain()
	# E quem chegou à mesa por outro caminho.
	for lane in Board.LANES:
		if after[lane] != null and not placed.has(lane) and (before[lane] == null or after[lane][0] != before[lane][0]):
			await _hand_summons(lane)
	await _hand_lays_terrain()
	await b.effect_player._play_effects()
	b._enemy_target = b.ENEMY_REST
	await b._enemy_draw() # habilidades que compram cartas


func _hand_summons(lane: int) -> void:
	var side := BattleManager.ENEMY
	await _hand_places(b._lane_center(side, lane))
	var card := b._redraw_card(side, lane)
	card.flip_in()
	_settle_card(card)
	var creature := b.battle.board.get_creature(side, lane)
	b._remember(side, creature.data, "baixou virada" if creature.face_down else "baixou", [], creature.face_down)
	if not b._effects.is_empty():
		await b.get_tree().create_timer(0.35, false).timeout
		await b.effect_player._play_effects([], Vector2i(side, lane))
	await b._hand_pause(0.5 + b._enemy_hand.profile.linger)


func _hand_lays_terrain() -> void:
	if b.battle.terrain == null or b.battle.terrain == b._shown_terrain:
		return
	await _hand_places(b.TERRAIN_POS)
	b._shown_terrain = b.battle.terrain
	b._make_card(b._table_cards, b.battle.terrain, b.TERRAIN_POS, -1, b.TERRAIN_TILT).flip_in()
	b.terrain_view._show_terrain_mood()
	b._remember(BattleManager.ENEMY, b.battle.terrain, "preparou o terreno")
	# As cartas que já estavam na mesa passam a mostrar o ataque com o terreno novo, menos as que um efeito ainda vai mudar.
	for spot: Vector2i in b._table_nodes.keys():
		if b.battle.board.get_creature(spot.x, spot.y) != null and not b._effects.any(func(event: Dictionary) -> bool: return event["to"] == spot):
			b._redraw_card(spot.x, spot.y)
	await b._hand_pause(0.5 + b._enemy_hand.profile.linger)


# A magia do rival: a mão a baixa no centro, e daí em diante é igual à sua. As cartas que ela compra vêm com ela em cena.
func _hand_casts(move: Dictionary) -> void:
	var side := BattleManager.ENEMY
	var spell: CardData = move["card"]
	await _hand_places(SpellShow.MIDDLE)
	b._enemy_target = b.ENEMY_REST
	var show := await b.effect_player._present(spell, side, "usou", SpellShow.MIDDLE, 0.0, b.CARD_SCALE, SpellShow.SPELL_TIME)
	b._remember(side, spell, "usou", b.effect_player._outcome(move["cast"], move["drawn"]))
	await b.effect_player._play_effects([], Vector2i(-1, -1), move["cast"])
	await b._enemy_draw(move["drawn"])
	await show.close()


# A mão busca uma carta no topo da tela e baixa em `center`, cada rival do seu jeito.
func _hand_places(center: Vector2) -> void:
	var manner: StringName = b._enemy_hand.profile.style
	b._enemy_target = b.HAND_TOP
	await b._hand_pause(0.3 if manner == &"mercenaria" else 0.55)
	b._enemy_hand.gripping = true
	b._sfx.play(&"pegar")
	_carry_card()
	match manner:
		&"menino": # finge duas vezes que vai baixar, volta atrás, e só então baixa
			for i in 2:
				b._enemy_target = _reach_for(center) + Vector2(randf_range(-40.0, 40.0), -70.0)
				await b._hand_pause(0.3)
				b._enemy_target = _reach_for(center) + Vector2(0.0, -25.0)
				await b._hand_pause(0.15)
		&"gatuno": # rente à mesa, sem parar: nem dá para ver
			b._enemy_target = _reach_for(center) + Vector2(-4, -18)
			await b._hand_pause(0.3)
		&"mercenaria": # linha reta e seca
			b._enemy_target = _reach_for(center) + Vector2(0, -12)
			await b._hand_pause(0.18)
		&"nobre": # ergue a carta, mostra, e só então a deixa pousar
			b._enemy_target = _reach_for(center) + Vector2(-10, -95)
			await b._hand_pause(0.7)
			b._carried.create_tween().tween_property(b._carried, "scale", Vector2.ONE * b.CARD_SCALE * 1.18, 0.4)
			await b._hand_pause(0.45)
			b._carried.create_tween().tween_property(b._carried, "scale", Vector2.ONE * b.CARD_SCALE, 0.25)
		&"desenterrado": # desce em dois trancos
			b._enemy_target = _reach_for(center) + Vector2(-18, -70)
			await b._hand_pause(0.5)
			b._enemy_target = _reach_for(center) + Vector2(-6, -28)
			await b._hand_pause(0.5)
		&"faminto": # arranca para o alto, ávido, e cai com tudo
			b._enemy_target = _reach_for(center) + Vector2(-10, -105)
			await b._hand_pause(0.25)
		_:
			# Para um instante acima do lugar e desce de uma vez.
			b._enemy_target = _reach_for(center) + Vector2(-10, -55)
			await b._hand_pause(0.5)
	b._enemy_target = _reach_for(center)
	await b._hand_pause(0.1 if manner == &"mercenaria" else 0.2)
	b._enemy_hand.slap()
	b.effect_player._shake(3.0 * b._enemy_hand.profile.slap_force * (2.2 if manner == &"faminto" else 1.0))
	b._enemy_hand.gripping = false
	b._carried.queue_free()
	b._carried = null
	b._rival_hand = maxi(b._rival_hand - 1, 0) # só cai quando a carta bate na mesa
	match manner:
		&"mercenaria":
			b._sfx.play(&"mesa", 0.04)
		&"desenterrado":
			b._sfx.play(&"baixar")
			b._sfx.play(&"caco", 0.2)
		&"faminto":
			b._sfx.play(&"baixar")
			b._sfx.play(&"golpe", 0.15)
		_:
			b._sfx.play(&"baixar")


# A carta recém-baixada se ajeita conforme a mão que a largou: quica, desliza, fica torta ou assenta quieta.
func _settle_card(card: CardSprite) -> void:
	var manner: StringName = b._enemy_hand.profile.style
	var kick := Vector2.ZERO
	match manner:
		&"menino": # cai de mau jeito e quica
			kick = Vector2(randf_range(-0.55, 0.55), randf_range(-0.55, 0.55))
		&"faminto": # arrasta para si e balança
			kick = Vector2(0.35, randf_range(-0.3, 0.3))
			var home := card.position
			card.position = home + Vector2(0.0, -14.0)
			b.create_tween().tween_property(card, "position", home, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		&"desenterrado": # raspa na mesa e assenta torta
			kick = Vector2(0.0, 0.25)
			var home := card.position
			var turn := card.rotation
			card.position = home + Vector2(randf_range(-22.0, 22.0), 0.0)
			card.rotation = turn + randf_range(-0.12, 0.12)
			var scrape := b.create_tween().set_parallel()
			scrape.tween_property(card, "position", home, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			scrape.tween_property(card, "rotation", turn + randf_range(-0.05, 0.05), 0.5)
		&"gatuno":
			kick = Vector2(0.08, 0.0)
		_: # Nobre e Mercenária: a carta assenta sem balançar
			return
	card.look = kick
	b.create_tween().tween_property(card, "look", Vector2.ZERO, 0.55).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


# De tempos em tempos, o rival que tem esse costume tenta levar uma carta sua da mesa.
func _try_theft() -> void:
	if not b.enemy.steals or b.battle.is_over():
		return
	_theft_wait -= 1
	if _theft_wait > 0:
		return
	var lanes: Array = []
	for lane in Board.LANES:
		var creature := b.battle.board.get_creature(BattleManager.PLAYER, lane)
		if creature != null and not creature.data.is_gap:
			lanes.append(lane)
	if lanes.is_empty():
		return # nada que valha o risco: tenta no próximo turno
	_theft_wait = randi_range(2, 3)
	await _steal_from(lanes.pick_random())


func _steal_from(lane: int) -> void:
	var spot := Vector2i(BattleManager.PLAYER, lane)
	var card: CardSprite = b._table_nodes[spot]
	var center := b._lane_center(BattleManager.PLAYER, lane)
	b._slapped = false
	b._stealing = true
	b._react(&"furto")
	var hint := b._add_label(b, center + Vector2(-140, b.CARD_SIZE.y / 2 + 8), 280)
	hint.text = "clique na mão para dar um tapa!"
	hint.add_theme_color_override("font_color", Color("ffd35a"))
	hint.add_theme_color_override("font_outline_color", Color.BLACK)
	hint.add_theme_constant_override("outline_size", 7)
	hint.z_index = 3
	# Vai se arrastando, sem pressa, para não chamar atenção.
	await _hand_travel(_reach_for(center), THEFT_CREEP)
	if not b._slapped:
		b._enemy_hand.gripping = true
		b._sfx.play(&"pegar")
		card.reparent(b._table_cards)
		card.lift = 1.0
		b._carried = card
		await _hand_travel(THEFT_EXIT, THEFT_ESCAPE)
	hint.queue_free()
	b._stealing = false
	b._enemy_hand.gripping = false
	var took := b._carried != null
	b._carried = null
	b._enemy_target = b.ENEMY_REST
	if b._slapped:
		b._enemy_hand.slap()
		b._sfx.play(&"tapa")
		b.effect_player._shake(11.0)
		b._voice.hush()
		b._react(&"pego")
		if took: # a carta cai de volta no lugar
			var back := card.create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			back.tween_property(card, "position", center - b.FACE_SIZE / 2, 0.35)
			back.tween_property(card, "rotation", b.SCATTER[BattleManager.PLAYER][lane][1] * 1.2, 0.35)
			card.lift = 0.0
	else:
		var stolen := b.battle.steal(lane)
		b._table_nodes.erase(spot)
		card.queue_free()
		b._voice.hush()
		b._react(&"levou")
		b.effect_player._float_text(center, Idioma.t("%s foi furtado") % Idioma.t(stolen.title), Color("ff6b5a"))
		b._sfx.play(&"apagar")
	await b.get_tree().create_timer(0.8, false).timeout
	b._refresh()


# Leva a mão até `goal` em `seconds`; para no instante em que ela apanha.
func _hand_travel(goal: Vector2, seconds: float) -> void:
	var start := b._enemy_target
	var done := 0.0
	while done < 1.0 and not b._slapped:
		await b.get_tree().process_frame
		if not b.get_tree().paused:
			done = minf(done + b.get_process_delta_time() / seconds, 1.0)
			b._enemy_target = start.lerp(goal, smoothstep(0.0, 1.0, done))


# A mão sai da tela, volta com a arma (a troca de imagem acontece fora da vista) e atira.
# Devolve a boca do cano, de onde o tiro parte.
func _draw_gun(goal: Vector2) -> Vector2:
	b._enemy_target = b.HAND_TOP
	await b.get_tree().create_timer(0.7, false).timeout
	b._enemy_hand.z_index = 7 # por cima do balão de fala
	b._point_target = goal
	await b.get_tree().create_timer(0.8, false).timeout
	var profile := b._enemy_hand.profile
	var muzzle := b._enemy_hand.to_global(profile.point_tip - profile.tip)
	var aim := Vector2.DOWN.rotated(b._enemy_hand.rotation)
	b._sfx.play(&"tiro", 0.04)
	b.effect_player._shake(9.0)
	_muzzle_flash(muzzle, aim)
	b._hand_velocity -= aim * 520.0 # o coice
	return muzzle


# Guarda a arma: a mão sai com ela e só volta ao lugar depois de trocada, fora da tela.
func _holster_gun() -> void:
	await b.get_tree().create_timer(0.35, false).timeout
	b._point_target = Vector2.INF
	b._gun_leaving = true
	b._enemy_target = b.HAND_TOP
	await b.get_tree().create_timer(0.8, false).timeout
	b._gun_leaving = false
	b._enemy_hand.z_index = 1
	b._enemy_target = b.ENEMY_REST


# Clarão, faíscas, fumaça e a cápsula vazia que cai na mesa.
func _muzzle_flash(at: Vector2, aim: Vector2) -> void:
	var glow := Polygon2D.new()
	var star := PackedVector2Array()
	for i in 16:
		star.append(Vector2(0, 1).rotated(TAU * i / 16.0) * (34.0 if i % 2 == 0 else 11.0))
	glow.polygon = star
	glow.position = at + aim * 8.0
	glow.rotation = aim.angle() - PI / 2.0
	glow.scale = Vector2(0.7, 1.5)
	glow.color = Color(1.0, 0.86, 0.5)
	glow.z_index = 4
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = add
	var core := Polygon2D.new()
	core.polygon = star
	core.scale = Vector2.ONE * 0.5
	core.color = Color(1.0, 1.0, 0.92)
	glow.add_child(core)
	b.add_child(glow)
	var flare := b.create_tween().set_parallel()
	flare.tween_property(glow, "scale", Vector2(1.5, 3.2), 0.09).set_ease(Tween.EASE_OUT)
	flare.tween_property(glow, "modulate:a", 0.0, 0.13)
	flare.chain().tween_callback(glow.queue_free)
	var flash := ColorRect.new()
	flash.size = Vector2(1280, 720)
	flash.color = Color(1.0, 0.7, 0.35, 0.16)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.material = add
	flash.z_index = 4
	b.add_child(flash)
	b.create_tween().tween_property(flash, "color:a", 0.0, 0.14).finished.connect(flash.queue_free)
	var sparks := CPUParticles2D.new()
	sparks.position = at
	sparks.z_index = 4
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.amount = 14
	sparks.lifetime = 0.35
	sparks.direction = aim
	sparks.spread = 28.0
	sparks.initial_velocity_min = 260.0
	sparks.initial_velocity_max = 620.0
	sparks.damping_min = 300.0
	sparks.damping_max = 500.0
	sparks.scale_amount_min = 1.5
	sparks.scale_amount_max = 3.0
	sparks.color = Color(1.0, 0.8, 0.4)
	sparks.material = add
	b.add_child(sparks)
	sparks.emitting = true
	var smoke := CPUParticles2D.new()
	smoke.position = at
	smoke.z_index = 3
	smoke.one_shot = true
	smoke.explosiveness = 0.7
	smoke.amount = 9
	smoke.lifetime = 1.6
	smoke.direction = aim
	smoke.spread = 40.0
	smoke.gravity = Vector2(0, -14)
	smoke.initial_velocity_min = 20.0
	smoke.initial_velocity_max = 70.0
	smoke.damping_min = 30.0
	smoke.damping_max = 50.0
	smoke.scale_amount_min = 9.0
	smoke.scale_amount_max = 17.0
	smoke.color = Color(0.7, 0.68, 0.64, 0.3)
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.9))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	smoke.color_ramp = fade
	b.add_child(smoke)
	smoke.emitting = true
	for dust in [sparks, smoke]:
		b.get_tree().create_timer(2.2, false).timeout.connect(dust.queue_free)
	# A cápsula vazia pula para o lado e rola na mesa.
	var casing := Polygon2D.new()
	casing.polygon = PackedVector2Array([Vector2(-1.5, -4.5), Vector2(1.5, -4.5), Vector2(1.5, 4.5), Vector2(-1.5, 4.5)])
	casing.color = Color("b8903f")
	casing.position = at - aim * 90.0
	casing.z_index = 2
	b.add_child(casing)
	var fall := b.create_tween().set_parallel()
	var side := Vector2(aim.y, -aim.x) * 1.0
	fall.tween_property(casing, "position", casing.position + side * 70.0 + Vector2(0, 40), 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fall.tween_property(casing, "rotation", 7.0, 0.5)
	fall.chain().tween_property(casing, "modulate:a", 0.0, 1.2).set_delay(1.0)
	fall.chain().tween_callback(casing.queue_free)
