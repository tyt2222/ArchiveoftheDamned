extends SceneTree

# Rodar: godot --headless --path magnum_opus -s res://tests/test_battle.gd
var _failures := 0


func _init() -> void:
	_test_empty_lane_burns_deck()
	_test_abilities()
	_test_starting_memories()
	_test_evolves_after_two_turns()
	_test_empty_deck_loses()
	_test_attack_report()
	_test_reward_replaces_husk()
	_test_limits()
	_test_map()
	_test_revive()
	_test_shop()
	print("OK" if _failures == 0 else "%d falha(s)" % _failures)
	quit(_failures)


func _card(id: String) -> CardData:
	return load("res://data/cards/%s.tres" % id)


func _new_battle() -> BattleManager:
	var deck: Array = []
	for i in 20:
		deck.append(_card("creak"))
	var battle := BattleManager.new()
	battle.start(deck, deck, false)
	return battle


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FALHOU: " + message)


func _test_empty_lane_burns_deck() -> void:
	var battle := _new_battle()
	var creature := Creature.new(_card("maw"))
	creature.can_attack = true
	battle.board.place(BattleManager.PLAYER, 0, creature)
	var before: int = battle.decks[BattleManager.ENEMY].size()
	battle.end_turn()
	# 3 queimadas pelo ataque e 1 comprada no turno do rival.
	_check(battle.decks[BattleManager.ENEMY].size() == before - 4, "dano em lane vazia")


func _test_abilities() -> void:
	_check(BattleManager.damage_against(_card("maw"), _card("slump")) == 2, "Peso")
	_check(BattleManager.direct_damage(_card("lurk")) == 3, "Vulto")
	var battle := _new_battle()
	battle.essence[BattleManager.PLAYER] = 10
	battle.hands[BattleManager.PLAYER] = [_card("rust"), _card("maw")]
	battle.board.place(BattleManager.ENEMY, 1, Creature.new(_card("husk")))
	battle.play_card(BattleManager.PLAYER, 0, 0)
	_check(battle.will_attack(0), "Embalo")
	battle.play_card(BattleManager.PLAYER, 0, 1)
	_check(battle.board.is_free(BattleManager.ENEMY, 1), "Estrondo")


func _test_starting_memories() -> void:
	var deck: Array = [_card("maw"), _card("slump")]
	for i in 18:
		deck.append(_card("husk"))
	var pile := Deck.new(deck)
	pile.guarantee_memories(4, 2)
	var found := 0
	for i in range(16, 20):
		if not pile.cards[i].is_gap:
			found += 1
	_check(found == 2 and pile.size() == 20, "mão inicial com 2 lembranças")


func _test_evolves_after_two_turns() -> void:
	var battle := _new_battle()
	battle.board.place(BattleManager.PLAYER, 0, Creature.new(_card("slump")))
	for i in 4:
		battle.end_turn()
	var creature := battle.board.get_creature(BattleManager.PLAYER, 0)
	_check(creature.data.id == &"slump_sharp", "evolução após 2 turnos")


func _test_empty_deck_loses() -> void:
	var battle := _new_battle()
	battle.burn(BattleManager.ENEMY, 99)
	_check(battle.winner == BattleManager.PLAYER, "deck vazio perde")


func _test_attack_report() -> void:
	var battle := _new_battle()
	var attacker := Creature.new(_card("maw"))
	attacker.can_attack = true
	battle.board.place(BattleManager.PLAYER, 1, attacker)
	battle.board.place(BattleManager.ENEMY, 1, Creature.new(_card("shriek")))
	var before: int = battle.decks[BattleManager.ENEMY].size()
	battle.begin_combat()
	var report := battle.attack(1)
	_check(report["damage"] == 3 and report["killed"], "relatório do ataque")
	_check(battle.decks[BattleManager.ENEMY].size() == before, "dano que sobra não apaga memórias")
	_check(attacker.data.id == &"maw_sharp", "evolui ao derrubar")


func _test_reward_replaces_husk() -> void:
	var run: Node = load("res://scripts/run/run_state.gd").new()
	run.new_run()
	var husks: int = run.deck.filter(func(card: CardData) -> bool: return card.is_gap).size()
	_check(run.reward_choices().size() == 3, "três recompensas")
	run.enter(run.available()[0])
	run.take_reward(_card("drip"))
	var left: int = run.deck.filter(func(card: CardData) -> bool: return card.is_gap).size()
	_check(run.deck.size() == 20 and left == husks - 1 and run.cleared == run.node, "recompensa troca um Husk e vence a sala")
	run.free()


func _test_limits() -> void:
	var battle := _new_battle()
	var player := BattleManager.PLAYER
	for i in 8:
		battle.end_turn()
	_check(battle.essence[player] == 2, "foco máximo 2")
	_check(battle.hands[player].size() == 5, "mão máxima 5")
	var left: int = battle.decks[player].size()
	battle.draw_cards(player, 1)
	_check(battle.decks[player].size() == left, "mão cheia não tira do baralho")
	_check(battle.discard(player, 0) and battle.essence[player] == 2, "arquivar com foco cheio")
	var manual := BattleManager.new()
	manual.manual_side = player
	var deck: Array = []
	for i in 20:
		deck.append(_card("husk"))
	manual.start(deck, deck, false)
	_check(manual.hands[player].size() == 4 and manual.can_draw(player), "compra manual espera o clique")
	_check(manual.draw_pending(player) and manual.hands[player].size() == 5 and not manual.can_draw(player), "uma compra por turno")


func _test_map() -> void:
	for seed_value in 200:
		var nodes := MapGen.generate(seed_value)
		_check(nodes == MapGen.generate(seed_value), "mesma semente, mesmo mapa")
		var boss: Dictionary = nodes[nodes.size() - 1]
		_check(boss["kind"] == MapGen.Kind.BOSS and boss["next"].is_empty(), "o chefe fecha o mapa")
		var reached := {}
		var pending: Array = nodes.filter(func(n: Dictionary) -> bool: return n["row"] == 0).map(func(n: Dictionary) -> int: return n["id"])
		_check(pending.size() >= 1 and pending.size() <= MapGen.PATHS, "salas de entrada")
		var edges := {}
		while not pending.is_empty():
			var id: int = pending.pop_back()
			if reached.has(id):
				continue
			reached[id] = true
			for next in nodes[id]["next"]:
				_check(nodes[next]["row"] == nodes[id]["row"] + 1, "só desce uma fileira")
				edges[Vector3i(nodes[id]["row"], nodes[id]["col"], nodes[next]["col"])] = true
				pending.append(next)
		_check(reached.size() == nodes.size(), "toda sala é alcançável (semente %d)" % seed_value)
		for edge in edges:
			var crossing := Vector3i(edge.x, edge.z, edge.y)
			if edge.y != edge.z and edges.has(crossing):
				_check(false, "ligações em X (semente %d)" % seed_value)
		for node in nodes:
			_check(node["voice"] >= 1 and node["voice"] <= Murmur.DUEL_VOICES, "voz de duelo")
			_check(node["row"] != 0 or node["kind"] == MapGen.Kind.FIGHT, "primeira fileira é combate")


func _test_revive() -> void:
	# Sem a carta, o monte vazio é derrota.
	var plain := _new_battle()
	plain.burn(BattleManager.PLAYER, 99)
	_check(plain.winner == BattleManager.ENEMY, "sem segunda vida, o monte vazio perde")
	# Com a carta, rasga uma vez e o jogo continua com monte novo.
	var saved := _new_battle()
	var pool: Array = []
	for i in 12:
		pool.append(_card("wick"))
	saved.revive_pool = pool
	var tears := [0]
	saved.revived.connect(func(_side: int) -> void: tears[0] += 1)
	saved.burn(BattleManager.PLAYER, 99)
	_check(not saved.is_over(), "a carta rasgada dá mais uma vida")
	_check(tears[0] == 1, "o rasgo avisa a interface")
	_check(saved.decks[BattleManager.PLAYER].size() == BattleManager.REVIVE_AMOUNT, "o monte novo tem %d cartas" % BattleManager.REVIVE_AMOUNT)
	saved.burn(BattleManager.PLAYER, 99)
	_check(saved.winner == BattleManager.ENEMY, "a segunda vida só vale uma vez")
	_check(tears[0] == 1, "a carta não rasga duas vezes")


func _test_shop() -> void:
	for seed_value in 200:
		var nodes := MapGen.generate(seed_value)
		_check(nodes.any(func(n: Dictionary) -> bool: return n["kind"] == MapGen.Kind.SHOP), "todo mapa tem mercador (semente %d)" % seed_value)
		for node in nodes:
			if node["kind"] == MapGen.Kind.SHOP:
				_check(node["row"] >= 1 and node["row"] < MapGen.ROWS, "o mercador fica no meio do caminho")
	var run: Node = load("res://scripts/run/run_state.gd").new()
	run.new_run(5)
	var shop_room: int = run.map.find_custom(func(n: Dictionary) -> bool: return n["kind"] == MapGen.Kind.SHOP)
	_check(shop_room >= 0, "mapa de teste tem mercador")
	run.enter(shop_room)
	var offers: Array = run.shop_offers()
	_check(offers.size() == RunState.SHOP_SLOTS, "o mercador tem %d ofertas" % RunState.SHOP_SLOTS)
	_check(offers.map(func(o: Dictionary) -> StringName: return o["card"].id) == run.shop_offers().map(func(o: Dictionary) -> StringName: return o["card"].id), "as ofertas não mudam ao reabrir")
	for offer in offers:
		_check(offer["price"] >= 1 and offer["price"] <= 5, "preço entre 1 e 5")
	run.fragments = 10
	var first: Dictionary = offers[0]
	var husks_before: int = run.deck.filter(func(c: CardData) -> bool: return c.is_gap).size()
	_check(run.buy(first["card"], first["price"]), "comprar com fragmentos suficientes")
	_check(run.fragments == 10 - first["price"], "a compra gasta os fragmentos")
	_check(run.deck.filter(func(c: CardData) -> bool: return c.is_gap).size() == husks_before - 1, "a lembrança toma o lugar de um Husk")
	_check(run.shop_offers().size() == RunState.SHOP_SLOTS - 1, "o que foi comprado sai da prateleira")
	run.fragments = 0
	_check(not run.buy(offers[1]["card"], offers[1]["price"]), "sem fragmentos não compra")
	run.free()
