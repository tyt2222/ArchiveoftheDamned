class_name RivalName
extends RefCounted

# O nome e a regra do rival: borrados até ele agir pela primeira vez, e a gaveta trancada.
# Recebe o duelo e usa o estado dele (b); as funções vieram do battle.gd sem mudar a lógica.

var _smudge: Control # o nome borrado de um rival que ainda não mostrou a que veio

var b: BattleScene


func _init(battle_scene: BattleScene) -> void:
	b = battle_scene


# Quem o jogador ainda não viu agir aparece com o nome borrado e sem a regra.
func _show_rule() -> void:
	b._rule_info.text = b.enemy.rule_text
	b._rule_info.visible = false
	# A regra só se explica a quem já derrotou o rival: um "?" ao lado do nome mostra o texto quando o mouse passa.
	if not b.enemy.rule_text.is_empty() and Achievements.defeated(b.enemy.resource_path):
		var icon := b._add_tag(Vector2(842, 18), Vector2(32, 32), 20)
		icon.text = "?"
		icon.z_index = 7
		icon.mouse_filter = Control.MOUSE_FILTER_STOP
		icon.mouse_default_cursor_shape = Control.CURSOR_HELP
		icon.mouse_entered.connect(func() -> void: b._rule_info.visible = true)
		icon.mouse_exited.connect(func() -> void: b._rule_info.visible = false)
	if RunState.knows(b.enemy):
		_mark_locked()
		return
	_smudge = Control.new()
	_smudge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_smudge.size = b._enemy_info.size
	_smudge.draw.connect(_draw_smudge)
	b._enemy_info.add_child(_smudge)


# O nome escrito muitas vezes, cada vez um pouco fora do lugar: tinta que escorreu.
func _draw_smudge() -> void:
	var font := UiStyle.typed_font()
	var base := Vector2(0, _smudge.size.y / 2 + 6)
	for ring in [[4.0, 10], [8.0, 14]]:
		for i in ring[1]:
			var off: Vector2 = Vector2.from_angle(TAU * i / ring[1]) * ring[0] * Vector2(1.0, 0.55)
			_smudge.draw_string(font, base + off, Idioma.t(b.enemy.title), HORIZONTAL_ALIGNMENT_CENTER, _smudge.size.x, 18, Color(UiStyle.INK, 0.07))


func _mark_locked() -> void:
	for i in b._lane_slots.size():
		if b.battle.is_locked(i % Board.LANES):
			b._lane_slots[i].text = "Trancada"
			b._lane_slots[i].queue_redraw()


# O rival usou a habilidade pela primeira vez: o nome fica nítido e a regra aparece.
func _reveal_rival() -> void:
	if b.enemy.generic or RunState.knows(b.enemy):
		return
	RunState.learn(b.enemy)
	b._enemy_info.text = b.enemy.title
	b._enemy_info.add_theme_color_override("font_color", Color(UiStyle.INK, 0.0))
	var reveal := b.create_tween().set_parallel()
	reveal.tween_method(func(alpha: float) -> void: b._enemy_info.add_theme_color_override("font_color", Color(UiStyle.INK, alpha)), 0.0, 1.0, 0.8)
	reveal.tween_property(_smudge, "modulate:a", 0.0, 0.8)
	_mark_locked()
	b._sfx.play(&"nitida", 0.0)


# A gaveta trancada não tem um momento próprio na regra: a mão vai lá e tranca, na primeira vez.
func _show_lock() -> void:
	if b.enemy.rule != &"trancada" or RunState.knows(b.enemy):
		return
	b._enemy_target = b.rival_hand._reach_for(b._lane_center(BattleManager.ENEMY, BattleManager.LOCKED_LANE))
	await b.get_tree().create_timer(0.7, false).timeout
	b._enemy_hand.slap()
	b._sfx.play(&"carimbo")
	b.effect_player._shake(7.0)
	_reveal_rival()
	await b.get_tree().create_timer(0.9, false).timeout
	b._enemy_target = b.ENEMY_REST
