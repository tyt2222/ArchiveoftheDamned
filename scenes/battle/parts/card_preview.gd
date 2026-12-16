class_name CardPreview
extends RefCounted

# A lupa, a previsão da jogada e o bilhete de explicação das cartas.
# Recebe o duelo e usa o estado dele (b); as funções vieram do battle.gd sem mudar a lógica.

const TIP_DELAY := 0.35 # tempo parado sobre a carta até o bilhete aparecer
var _doomed: CardSprite # a carta rival que cairia com a jogada em vista
var _past := {} # a jogada do histórico que está no bilhete, ou {}

var b: BattleScene


func _init(battle_scene: BattleScene) -> void:
	b = battle_scene


# A carta aparece na lupa com o mesmo material que tem na mesa: ouro, pedra, relevo e luz.
func _preview_look(card: CardSprite) -> Material:
	var shine: ShaderMaterial = card.material
	var look: ShaderMaterial = shine.duplicate()
	look.set_shader_parameter("card_size", b._preview.size)
	look.set_shader_parameter("tilt_x", 0.0)
	look.set_shader_parameter("tilt_y", 0.0)
	return look


# A luz da lupa fica no mesmo lugar, em relação à carta ampliada, em que o cursor está sobre a carta da mesa.
func _preview_light(card: CardSprite, at: Vector2) -> Vector3:
	var spot := (at - card.get_transform() * (card.size / 2.0)) / (card.size * card.scale)
	var lit := b._preview.position + b._preview.size / 2.0 + spot.clamp(Vector2(-0.6, -0.6), Vector2(0.6, 0.6)) * b._preview.size
	return Vector3(lit.x, lit.y, 1.0)


# Lupa: a carta da mesa sob o mouse aparece grande à direita. As suas viradas também.
func _show_preview(at: Vector2) -> void:
	b._preview.visible = false
	var mine: CardSprite = b._armed_cards[BattleManager.PLAYER]
	if is_instance_valid(mine) and b._contains(mine, at):
		b._preview.texture = mine.get_meta("front", mine.texture)
		var plain := ShaderMaterial.new()
		plain.shader = CardSprite.SHADER
		plain.set_shader_parameter("card_size", b._preview.size)
		plain.set_shader_parameter("local_light", _preview_light(mine, at))
		b._preview.material = plain
		b._preview.visible = true
		return
	for card: CardSprite in b._table_cards.get_children():
		if b._contains(card, at):
			b._preview.texture = card.get_meta("front", card.texture)
			var seen := _preview_look(card)
			seen.set_shader_parameter("local_light", _preview_light(card, at))
			b._preview.material = seen
			b._preview.visible = true


# Uma jogada do histórico sob o mouse: a carta na lupa e, embaixo, quem a jogou e o que houve.
func _show_past(entry: Dictionary) -> void:
	if entry.is_empty():
		if not _past.is_empty():
			b._tip.visible = false
		_past = {}
		return
	var plain := ShaderMaterial.new()
	plain.shader = CardSprite.SHADER
	plain.set_shader_parameter("card_size", b._preview.size)
	b._preview.texture = entry["face"]
	b._preview.material = plain
	b._preview.visible = true
	if not is_same(_past, entry):
		b._tip.present(entry["title"], entry["lines"])
		b._tip.position = Vector2(950, 428)
	_past = entry


# Enquanto a carta é arrastada sobre uma gaveta livre, conta o que vai acontecer ali.
func _update_forecast(at: Vector2) -> void:
	_clear_forecast()
	var player := BattleManager.PLAYER
	var index: int = b._dragged.get_meta("hand_index")
	var lane := b._target_at(at)
	if lane == b.TERRAIN_TARGET and b._is_allowed(index, lane) and b.battle.can_play_terrain(player, index):
		_present_forecast("Se preparar o terreno", PlayForecast.of_terrain(b.battle, b.battle.hands[player][index])["lines"])
		b._forecast.position = Vector2(950, 250)
		return
	if lane < 0 or lane >= Board.LANES or not b._is_allowed(index, lane) or not b.battle.can_play(player, index, lane):
		return
	var outcome := PlayForecast.of_summon(b.battle, b.battle.hands[player][index], lane)
	_present_forecast("Se jogar aberta", outcome["lines"])
	b._forecast.position = Vector2(950, 250)
	if outcome["kills"]:
		_doom(lane)


func _present_forecast(title: String, forecast: Array) -> void:
	var tones := {PlayForecast.GOOD: Color("2f5a2a"), PlayForecast.NEUTRAL: UiStyle.INK, PlayForecast.BAD: UiStyle.WAX}
	var lines: Array = []
	for line in forecast:
		var sign: String = {PlayForecast.GOOD: "(+) ", PlayForecast.BAD: "(-) "}.get(line[1], "") if Settings.color_signs else ""
		lines.append([sign + Idioma.t(line[0]) if sign != "" else line[0], tones[line[1]]])
	b._forecast.present(title, lines)


# Pinta de vermelho a carta rival que cairia.
func _doom(lane: int) -> void:
	_doomed = b._table_nodes.get(Vector2i(BattleManager.ENEMY, lane))
	if _doomed:
		_doomed.modulate = Color(1.5, 0.55, 0.5)


func _clear_forecast() -> void:
	b._forecast.visible = false
	if is_instance_valid(_doomed):
		_doomed.modulate = Color(1.3, 1.15, 0.9) if b._aiming >= 0 else Color.WHITE
	_doomed = null


# A carta sob o mouse, da mão ou da mesa; depois de um instante aparece a explicação.
func _aim_tip(at: Vector2) -> void:
	var card: CardSprite = null
	if at != Vector2.INF:
		card = b._hovered
		if card == null:
			for other: CardSprite in b._table_cards.get_children():
				if b._contains(other, at):
					card = other
	if card == b._tip_card:
		return
	b._tip_card = card
	b._tip_wait = TIP_DELAY
	b._tip.visible = false


func _show_tip() -> void:
	if not is_instance_valid(b._tip_card) or not b._tip_card.has_meta("card"):
		return
	var data: CardData = b._tip_card.get_meta("card")
	var lines: Array = []
	if b._tip_card.has_meta("gilded"): # a face é a de antes, mas a habilidade não vale mais
		lines.append([EffectGilded.new().explain(), UiStyle.INK])
	else:
		for effect in data.effects:
			lines.append([effect.explain(), UiStyle.INK])
	if data.is_gap:
		lines.append(["Um buraco na memória. Não ataca: serve de escudo ou para arquivar e ganhar foco.", UiStyle.INK])
	if b._tip_card.has_meta("seen"):
		lines.append(["De costas: só você sabe o que é, pelo Sinete do olho.", UiStyle.INK])
	elif b._tip_card.has_meta("front"):
		lines.append(["Virada: o rival não sabe o que é. As habilidades disparam quando ela virar.", UiStyle.INK])
	elif b._tip_card.get_meta("defending", false):
		lines.append(["Em defesa: não causa dano a quem ataca, mas protege a sua mão.", UiStyle.INK])
	if lines.is_empty():
		return
	b._tip.present(data.title, lines)
	if b._tip_card.get_parent() == b._hand:
		var middle := b._tip_card.position.x + b.FACE_SIZE.x / 2
		b._tip.position = Vector2(clampf(middle - b._tip.size.x / 2, 10.0, 1270.0 - b._tip.size.x), 482.0 - b._tip.size.y)
	else:
		b._tip.position = Vector2(950, 428) # embaixo da carta ampliada
