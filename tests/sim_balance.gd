extends SceneTree

# Mede o equilíbrio: a IA joga dos dois lados muitas vezes.
# Rodar: godot --headless --path magnum_opus -s res://tests/sim_balance.gd
# Com "-- cartas", mede também cada carta somada ao baralho inicial.
const GAMES := 600
const TURN_LIMIT := 200
const Run := preload("res://scripts/run/run_state.gd")
# [rival, lembranças que o jogador já recuperou quando o enfrenta, meta de vitória]
const STAGES := [["menino", 0, 80], ["gatuno", 1, 70], ["faminto", 2, 60], ["desenterrado", 3, 55], ["nobre", 4, 45]]


func _init() -> void:
	print("rival          cartas  vitórias  meta   turnos")
	for stage in STAGES:
		var result := _measure(stage[0], stage[1], [])
		print("%-14s %6d %8d%% %4d%% %8.1f" % [stage[0], stage[1], result[0], stage[2], result[1]])
	if "cartas" in OS.get_cmdline_user_args():
		print("\ncarta        2 cópias no baralho inicial: média contra os 5 rivais")
		print("(nenhuma)    %d%%" % _average([]))
		for id in Run.REWARDS:
			print("%-12s %d%%" % [id, _average([id, id])])
	quit()


func _average(extra: Array) -> int:
	var total := 0
	for stage in STAGES:
		total += _measure(stage[0], 0, extra)[0]
	return total / STAGES.size()


# [% de vitórias do jogador, turnos por duelo]
func _measure(rival: String, rewards: int, extra: Array) -> Array:
	var enemy: EnemyData = load("res://data/enemies/%s.tres" % rival)
	var wins := 0
	var turns := 0
	for game in GAMES:
		seed(game * 7919 + 13)
		var battle := BattleManager.new()
		battle.rule = enemy.rule
		battle.vault = enemy.vault
		battle.start(_player_deck(rewards, extra), enemy.cards)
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
	var added: Array = extra.duplicate()
	for i in rewards:
		added.append(Run.REWARDS[randi() % Run.REWARDS.size()])
	for id in added:
		var gap := deck.find_custom(func(card: CardData) -> bool: return card.is_gap)
		deck[gap] = load(Run.CARDS_DIR + id + ".tres")
	return deck
