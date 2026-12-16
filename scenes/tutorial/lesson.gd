class_name Lesson
extends RefCounted

# As três mesas do tutorial, já montadas. Cada uma se resolve jogando, e o teste confere que todas têm saída.
const CARDS := "res://data/cards/%s.tres"
# mine e theirs: [carta, gaveta, em defesa]. life: a vida que resta na sua mão e na dele (3 por dedo).
const TABLES := [
	# Fechar a mão do rival: sobra dano no Husk, e o caminho fica livre.
	{"mine": [["wick", 0, false]], "hand": ["moth"], "candles": 1, "life": [15, 3], "theirs": [["husk", 1, false]]},
	# Sobreviver a dois ataques: só o Mope de costas segura os dois, e falta uma vela para ele.
	{"mine": [], "hand": ["mope", "husk"], "candles": 1, "life": [1, 15], "theirs": [["bellow", 0, false], ["fang", 2, false]]},
	# Vencer no turno: o Rust abre a defesa, e o Loom acerta a mão.
	{"mine": [["loom", 0, false]], "hand": ["rust", "husk"], "candles": 1, "life": [15, 4], "theirs": [["moth", 1, true]]},
]


static func card(id: String) -> CardData:
	return load(CARDS % id)


# Deixa o duelo no começo do desafio `index`, como se nada tivesse acontecido.
static func deal(battle: BattleManager, index: int) -> void:
	var table: Dictionary = TABLES[index]
	battle.board = Board.new()
	battle.terrain = null
	battle.traps = [null, null]
	battle.late_returns.clear()
	battle.decks = [Deck.new(_pile()), Deck.new(_pile())]
	battle.used = [[], []]
	battle.claimed.clear()
	battle.life = table["life"].duplicate()
	battle.hands = [table["hand"].map(card), []]
	battle.essence = [table["candles"], 0]
	battle.active = BattleManager.PLAYER
	battle.phase = BattleManager.Phase.PRINCIPAL
	battle.pending_draw = 0
	battle.winner = -1
	for side in 2:
		for entry: Array in table["mine" if side == BattleManager.PLAYER else "theirs"]:
			var creature := Creature.new(card(entry[0]))
			creature.can_attack = true
			creature.position = Creature.Position.DEFESA if entry[2] else Creature.Position.ATAQUE
			battle.board.place(side, entry[1], creature)


static func _pile() -> Array:
	var cards: Array = []
	for i in 8:
		cards.append(card("husk" if i % 2 == 0 else "pebble"))
	return cards


# O próximo golpe do rival no segundo desafio: cada carta dele bate uma vez, em quem estiver na frente ou na mão.
static func next_blow(battle: BattleManager) -> Array:
	for lane in Board.LANES:
		var creature := battle.board.get_creature(BattleManager.ENEMY, lane)
		if creature != null and creature.can_strike():
			var targets := battle.attack_targets(lane)
			if not targets.is_empty():
				return [lane, targets[0]]
	return []


# 1 = resolvido, -1 = não deu, 0 = ainda jogando. `passed`: o turno foi encerrado.
static func verdict(battle: BattleManager, index: int, passed: bool) -> int:
	if index == 1:
		if battle.winner == BattleManager.ENEMY:
			return -1
		return 1 if passed else 0
	if battle.winner == BattleManager.PLAYER:
		return 1
	var stuck: bool = battle.phase == BattleManager.Phase.BATALHA and range(Board.LANES).all(func(lane: int) -> bool: return battle.attack_targets(lane).is_empty())
	return -1 if passed or stuck else 0
