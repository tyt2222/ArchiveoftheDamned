extends SceneTree

# A IA joga dos dois lados, para achar a resistência dos dedos e comparar com a regra de hoje.
const FingerBattle := preload("res://prototipos/dedos/finger_battle.gd")
const GAMES := 400

var deck: Array = []
var enemy: EnemyData = load("res://data/enemies/gatuno.tres")


func _init() -> void:
	var recipe: Dictionary = load("res://prototipos/dedos/abrir.gd").DECK
	for id in recipe:
		for i in recipe[id]:
			deck.append(load("res://data/cards/%s.tres" % id))
	print("regra                     sua  dele  vitórias  turnos  viradas")
	_measure("hoje (baralho é a vida)", [], 0, false)
	for rule in [["dedos", 0, false], ["dor compra 1", 1, false], ["espaço aberto", 0, true], ["espaço aberto + dor", 1, true]]:
		for pair in [[3, 2], [3, 3], [3, 4], [3, 6]]:
			_measure(rule[0], pair, rule[1], rule[2])
	quit()


func _measure(name: String, pair: Array, pain: int, open_lanes: bool) -> void:
	var wins := 0
	var turns := 0
	var turned := 0 # venceu quem esteve bem atrás (40% da vida inicial ou mais)
	for game in GAMES:
		seed(game * 7919 + 13)
		var battle: BattleManager = BattleManager.new() if pair.is_empty() else FingerBattle.new()
		battle.rule = enemy.rule
		battle.ai_style = enemy.ai
		if not pair.is_empty():
			battle.resist = pair
			battle.swift = true
			battle.pain = pain
			battle.open_lanes = open_lanes
		battle.start(deck, enemy.cards)
		var behind := [false, false]
		for turn in 200:
			if battle.is_over():
				break
			turns += 1
			EnemyAI.play_turn(battle)
			var move := EnemyAI.next_attack(battle)
			while not move.is_empty():
				battle.attack(move[0], move[1])
				move = EnemyAI.next_attack(battle)
			battle.end_turn()
			for side in 2:
				var gap: float = (battle.decks[1 - side].size() - battle.decks[side].size()) / 16.0 if pair.is_empty() \
						else (battle.fingers(1 - side) - battle.fingers(side)) / 5.0
				behind[side] = behind[side] or gap >= 0.4
		if battle.winner == 0:
			wins += 1
		if battle.winner >= 0 and behind[battle.winner]:
			turned += 1
	print("%-24s %4s %5s %8d%% %7.1f %7d%%" % [name, pair[0] if pair else "-", pair[1] if pair else "-", roundi(100.0 * wins / GAMES), float(turns) / GAMES, roundi(100.0 * turned / GAMES)])
