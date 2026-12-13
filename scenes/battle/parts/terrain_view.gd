class_name TerrainView
extends RefCounted

# O terreno em jogo: cor da mesa, efeitos de cada terreno e a sala do tesouro.
# Recebe o duelo e usa o estado dele (b); as funções vieram do battle.gd sem mudar a lógica.

const GUARD_RADIUS := 150.0 # quão perto da sala da Nobre um terreno seu consegue chegar
const TERRAIN_TINTS := {
	&"fogueira": [Color("1f0a03"), Color("7a3410"), Color("f0a04a")],
	&"jardim": [Color("0b1207"), Color("3a4a1e"), Color("a9b866")],
	&"porao": [Color("0b0c0e"), Color("34373c"), Color("8d929a")],
	&"goteira": [Color("061014"), Color("1d3c46"), Color("6f9ca6")],
	&"tesouro": [Color("140903"), Color("6a4310"), Color("f2c65a")],
}
const TINT_STRENGTH := 0.65 # a cor do rival ainda aparece por baixo
const TINT_SECONDS := 1.6
const TINT_PARAMS := ["shadow_color", "mid_color", "high_color"]
var _tinted := &"" # terreno cuja cor a mesa está usando
var _table_tones: Array = [] # as cores da mesa sem terreno

var b: BattleScene


func _init(battle_scene: BattleScene) -> void:
	b = battle_scene


# A Goteira pingou: um respingo grande em cada monte.
func _on_drip(amount: int) -> void:
	for side in 2:
		var pile := Vector2(b.PILE_X, b.PILE_Y[side])
		b._river.splash(pile, 1.9)
		b.effect_player._float_text(pile, Idioma.t("-%d goteira") % amount, Color("7fb4d9"))
	b._sfx.play(&"apagar")


# O Jardim curou: brotam flores em volta da carta.
func _on_bloom(side: int, lane: int, amount: int) -> void:
	b._garden.bloom(b._lane_center(side, lane), b.CARD_SIZE / 2)
	b.effect_player._float_text(b._lane_center(side, lane), "+%d" % amount, Color("a8d671"))
	b._sfx.play(&"florescer")


# Na água as cartas da mesa balançam, cada uma no seu tempo.
func _bob_cards() -> void:
	var time := Time.get_ticks_msec() / 1000.0
	for card: CardSprite in b._table_cards.get_children():
		var phase := card.position.x * 0.05 + card.position.y * 0.03
		card.look = Vector2(sin(time * 1.7 + phase), cos(time * 1.3 + phase)) * 0.13 * b._river.amount


# O terreno em jogo muda a mesa.
func _show_terrain_mood() -> void:
	if b._vault_pending:
		return
	var water := b.battle.terrain != null and b.battle.terrain.id == &"goteira"
	var fire := b.battle.terrain != null and b.battle.terrain.id == &"fogueira"
	if water and not b._river.flooded:
		b._sfx.play(&"agua")
	if fire and not b._hearth.burning:
		b._sfx.play(&"fogo")
	var garden := b.battle.terrain != null and b.battle.terrain.id == &"jardim"
	if garden and not b._garden.growing:
		b._sfx.play(&"jardim")
	b._garden.growing = garden
	var cellar := b.battle.terrain != null and b.battle.terrain.id == &"porao"
	if cellar and not b._cellar.closing:
		b._sfx.play(&"porao")
	b._cellar.closing = cellar
	var treasure := b.battle.terrain != null and b.battle.terrain.id == &"tesouro"
	if treasure and not b._treasury.opened:
		b._sfx.play(&"balanca")
	b._treasury.opened = treasure
	b._river.flooded = water
	b._hearth.burning = fire
	_tint_table()


# A cor da mesa acompanha o terreno, mudando aos poucos.
func _tint_table() -> void:
	var id: StringName = b.battle.terrain.id if b.battle.terrain != null else &""
	if id == _tinted:
		return
	_tinted = id
	var grade: ShaderMaterial = b._table.material
	if _table_tones.is_empty():
		for param: String in TINT_PARAMS:
			_table_tones.append(grade.get_shader_parameter(param))
	var tween := b.create_tween().set_parallel()
	for i in TINT_PARAMS.size():
		var goal: Color = _table_tones[i]
		if TERRAIN_TINTS.has(id):
			goal = goal.lerp(TERRAIN_TINTS[id][i], TINT_STRENGTH)
		tween.tween_property(grade, "shader_parameter/" + TINT_PARAMS[i], goal, TINT_SECONDS)


# A Nobre traz a Sala do Tesouro à mostra, ergue sobre o lugar e bate na mesa.
func _place_vault() -> void:
	b._enemy_target = b.HAND_TOP
	await b._hand_pause(0.7)
	b._enemy_hand.gripping = true
	b._sfx.play(&"pegar")
	b._carried = b._make_card(b._table_cards, b.battle.vault, b.rival_hand._held_point(), -1, b._enemy_hand.rotation)
	b._carried.z_index = 1
	b._carried.lift = 1.0
	b._enemy_target = b.rival_hand._reach_for(b.TERRAIN_POS) + Vector2(-30, -90)
	await b._hand_pause(0.8)
	# Cresce um instante, no alto, antes de descer de uma vez.
	b._carried.create_tween().tween_property(b._carried, "scale", Vector2.ONE * b.CARD_SCALE * 1.35, 0.35)
	b._sfx.play(&"nitida", 0.0)
	await b._hand_pause(0.6)
	b._carried.create_tween().tween_property(b._carried, "scale", Vector2.ONE * b.CARD_SCALE, 0.15)
	b._enemy_target = b.rival_hand._reach_for(b.TERRAIN_POS)
	await b._hand_pause(0.22)
	b._enemy_hand.slap()
	b._enemy_hand.gripping = false
	b._carried.queue_free()
	b._carried = null
	b._vault_pending = false
	b._sfx.play(&"tapa")
	b.effect_player._shake(12.0)
	b._refresh_table()
	await b.get_tree().create_timer(1.2, false).timeout
	b._enemy_target = b.ENEMY_REST


# Um terreno seu chegando perto da sala dela.
func _near_vault(at: Vector2) -> bool:
	return b.battle.terrain_locked() and not b._vault_pending and at.distance_to(b.TERRAIN_POS) < GUARD_RADIUS \
			and b.battle.hands[BattleManager.PLAYER][b._dragged.get_meta("hand_index")].is_terrain


# Ela não espera você soltar: dá um tapa na carta, que volta para a sua mão.
func _guard_vault(at: Vector2) -> void:
	var card := b._dragged
	b._dragged = null
	b._busy = true
	b.card_preview._clear_forecast()
	b._candles.preview_cost = -1
	b._highlight_targets(-1)
	b._voice.hush()
	b._react(&"recusa")
	var depth := b._enemy_hand.z_index
	b._enemy_hand.z_index = 6 # por cima da carta na sua mão
	b._enemy_target = b.rival_hand._reach_for(at)
	await b.get_tree().create_timer(0.48, false).timeout
	b._enemy_hand.slap()
	b._sfx.play(&"tapa")
	b.effect_player._shake(11.0)
	b.effect_player._float_text(at - Vector2(0, 80), "a Nobre não deixa", Color("ffd35a"))
	card.lift = 0.0
	var back := card.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	back.tween_property(card, "position", Vector2(640, b.HAND_Y) - b.FACE_SIZE / 2, 0.45)
	back.tween_property(card, "rotation", TAU, 0.45)
	await b.get_tree().create_timer(0.6, false).timeout
	b._enemy_target = b.ENEMY_REST
	b._enemy_hand.z_index = depth
	b._busy = false
	b._refresh()


# O jogador tentou trocar o terreno: a mão da Nobre corre até lá e dá um tapa.
func _refuse_terrain() -> void:
	b._voice.hush()
	b._react(&"recusa")
	b._sfx.play(&"negado", 0.0)
	b._enemy_target = b.rival_hand._reach_for(b.TERRAIN_POS)
	await b.get_tree().create_timer(0.5, false).timeout
	b._enemy_hand.slap()
	b._sfx.play(&"tapa")
	b.effect_player._shake(10.0)
	b.effect_player._float_text(b.TERRAIN_POS - Vector2(0, 60), "a Nobre não deixa", Color("ffd35a"))
	await b.get_tree().create_timer(0.55, false).timeout
	if b._enemy_target != b.ENEMY_REST and not b._busy:
		b._enemy_target = b.ENEMY_REST
