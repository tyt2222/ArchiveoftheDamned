extends SceneTree

# Mede o equilíbrio: a IA joga dos dois lados muitas vezes.
# Rodar: godot --headless --path magnum_opus -s res://tests/sim_balance.gd
# Com "-- cartas", mede também cada carta somada ao baralho inicial; com "-- reliquias [ids]", só as relíquias; com "-- niveis", cada nível de dificuldade.
const GAMES := 600
const TURN_LIMIT := 200
const Run := preload("res://scripts/run/run_state.gd")
# [rival, lembranças que o jogador já recuperou quando o enfrenta, meta de vitória]
const STAGES := [["menino", 0, 80], ["gatuno", 1, 70], ["faminto", 2, 60], ["desenterrado", 3, 55], ["nobre", 4, 45], ["marionetista", 3, 50]]


var _relics: Array = []
var _level := 1


func _init() -> void:
	if "reliquias" in OS.get_cmdline_user_args():
		_measure_relics()
		quit()
		return
	if "niveis" in OS.get_cmdline_user_args():
		_measure_levels()
		quit()
		return
	print("rival          cartas  vitórias  meta   turnos")
	# Com nomes de rivais depois de "--", mede só esses.
	var only := Array(OS.get_cmdline_user_args()).filter(func(arg: String) -> bool: return arg != "cartas")
	for stage in STAGES:
		if not only.is_empty() and not only.has(stage[0]):
			continue
		var result := _measure(stage[0], stage[1], [])
		print("%-14s %6d %8d%% %4d%% %8.1f" % [stage[0], stage[1], result[0], stage[2], result[1]])
	if "cartas" in OS.get_cmdline_user_args():
		print("\ncarta        2 cópias no baralho inicial: média contra os 5 rivais")
		print("(nenhuma)    %d%%" % _average([]))
		for id in _creatures():
			print("%-12s %d%%" % [id, _average([id, id])])
	quit()


# Quanto cada relíquia soma às vitórias, na média dos rivais. As que só mexem em fragmentos ou no que se vê ficam em 0.
func _measure_relics() -> void:
	var base := _progress()
	print("(nenhuma) %.1f%%" % base)
	for id: StringName in Relics.ALL:
		if OS.get_cmdline_user_args().size() > 1 and not OS.get_cmdline_user_args().has(String(id)):
			continue
		_relics = [id]
		print("%-22s nível %d  %+.1f" % [id, Relics.tier(id), _progress() - base])


# Vitórias por rival em cada nível. Os rivais com nome contam como combate difícil e a Nobre como o último.
func _measure_levels() -> void:
	var stages: Array = [["generico", 1, 0]] + STAGES
	print("nível  " + "  ".join(stages.map(func(stage: Array) -> String: return "%-12s" % stage[0])))
	for level in range(1, Difficulty.COUNT + 1):
		_level = level
		print("%5d  " % level + "  ".join(stages.map(func(stage: Array) -> String: return "%-12s" % ("%d%%" % _measure(stage[0], stage[1], [])[0]))))


func _rival_cards(enemy: EnemyData, rival: String) -> Array:
	var run := Run.new()
	var cards := enemy.cards
	if (_level >= Difficulty.STRANGERS and enemy.generic) or (_level >= Difficulty.HARD and not enemy.generic and rival != "nobre"):
		cards = run.half_tougher(cards)
	run.free()
	return cards


func _progress() -> float:
	var total := 0.0
	for stage in STAGES:
		total += _measure(stage[0], stage[1], [])[0]
	return total / STAGES.size()


func _average(extra: Array) -> int:
	var total := 0
	for stage in STAGES:
		total += _measure(stage[0], 0, extra)[0]
	return total / STAGES.size()


# [% de vitórias do jogador, turnos por duelo]
func _measure(rival: String, rewards: int, extra: Array) -> Array:
	var enemy: EnemyData = load("res://data/enemies/%s.tres" % rival)
	var cards := _rival_cards(enemy, rival)
	var wins := 0
	var turns := 0
	for game in GAMES:
		seed(game * 7919 + 13)
		var battle := BattleManager.new()
		battle.face(enemy)
		battle.relics = _relics
		if _level >= Difficulty.FINGERS and rival == "nobre":
			battle.resist[BattleManager.ENEMY] += 1
		battle.start(_player_deck(rewards, extra), cards)
		for turn in TURN_LIMIT:
			if battle.is_over():
				break
			turns += 1
			EnemyAI.play_turn(battle)
			var move := EnemyAI.next_attack(battle)
			while not move.is_empty():
				battle.attack(move[0], move[1])
				move = EnemyAI.next_attack(battle)
			battle.end_turn()
		if battle.winner == BattleManager.PLAYER:
			wins += 1
	return [roundi(100.0 * wins / GAMES), float(turns) / GAMES]


# O baralho inicial; cada recompensa (sorteada) toma o lugar de um Husk.
func _player_deck(rewards: int, extra: Array) -> Array:
	var deck: Array = []
	for id in Run.STARTER:
		for i in Run.STARTER[id]:
			deck.append(load(Run.CARDS_DIR + id + ".tres"))
	if _level >= Difficulty.HUSKS:
		for i in Difficulty.EXTRA_HUSKS:
			deck.append(load(Run.CARDS_DIR + "husk.tres"))
	var added: Array = extra.duplicate()
	for i in rewards:
		var creatures := _creatures()
		added.append(creatures[randi() % creatures.size()])
	for id in added:
		var gap := deck.find_custom(func(card: CardData) -> bool: return card.is_gap)
		deck[gap] = load(Run.CARDS_DIR + id + ".tres")
	return deck


# As recompensas que a simulação sorteia: a IA usa criaturas, magias e armadilhas.
static func _creatures() -> Array:
	return Run.REWARDS.duplicate()
