extends SceneTree

# Rodar: godot --headless --path magnum_opus -s res://tests/test_battle.gd
var _failures := 0


func _init() -> void:
	AshBank.path = "user://teste_cinzas.cfg" # longe do progresso do jogador
	DirAccess.remove_absolute(AshBank.path)
	_test_empty_lane_hits_hand()
	_test_abilities()
	_test_starting_memories()
	_test_evolves_after_two_turns()
	_test_hand_life()
	_test_rage()
	_test_attack_report()
	_test_face_down()
	_test_combat_positions()
	_test_attack_rules()
	_test_terrains()
	_test_vault()
	_test_theft()
	_test_new_abilities()
	_test_reward_replaces_husk()
	_test_limits()
	_test_map()
	_test_bond()
	_test_revive()
	_test_shop()
	_test_rival_rules()
	_test_exclusive_cards()
	_test_ai()
	_test_known_rivals()
	_test_lessons()
	_test_forecast()
	_test_save()
	_test_relics()
	_test_ashes()
	_test_difficulty()
	DirAccess.remove_absolute(AshBank.path)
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


# Cada mesa do tutorial tem saída, e o erro que ela quer mostrar falha mesmo.
func _test_lessons() -> void:
	var me := BattleManager.PLAYER
	var battle := _new_battle()
	battle.manual_side = me
	for order in [[0, 1], [1, 0]]:
		Lesson.deal(battle, 0)
		battle.play_card(me, 0, 1)
		battle.attack(order[0], 1)
		_check(Lesson.verdict(battle, 0, false) == 0, "lição 1: um golpe só não basta")
		battle.attack(order[1], BattleManager.DIRECT)
		_check(Lesson.verdict(battle, 0, false) == 1, "lição 1: os dois golpes fecham a mão")
	for hidden in [true, false]:
		Lesson.deal(battle, 1)
		_check(not battle.can_play(me, 0, 1), "lição 2: falta uma vela")
		battle.discard(me, 1)
		battle.play_card(me, 0, 1, hidden)
		_survive(battle)
		_check(Lesson.verdict(battle, 1, true) == (1 if hidden else -1), "lição 2: só de costas a mão sobrevive")
	Lesson.deal(battle, 1)
	battle.play_card(me, 1, 1, true)
	_survive(battle)
	_check(Lesson.verdict(battle, 1, true) == -1, "lição 2: o Husk sozinho não segura dois golpes")
	for first in [1, 0]:
		Lesson.deal(battle, 2)
		battle.discard(me, 1)
		battle.play_card(me, 0, 1)
		battle.attack(first, 1)
		battle.attack(1 - first, battle.attack_targets(1 - first)[0] if not battle.attack_targets(1 - first).is_empty() else 1)
		_check(Lesson.verdict(battle, 2, false) == (1 if first == 1 else -1), "lição 3: a ordem dos ataques decide")
	Lesson.deal(battle, 2)
	_check(battle.hands[me].size() == 2 and battle.essence[me] == 1 and not battle.is_over(), "lição: a mesa volta ao começo")


func _survive(battle: BattleManager) -> void:
	battle.end_turn()
	while not battle.is_over():
		var blow := Lesson.next_blow(battle)
		if blow.is_empty():
			break
		battle.attack(blow[0], blow[1])
	if not battle.is_over():
		battle.end_turn()


func _test_empty_lane_hits_hand() -> void:
	var battle := _new_battle()
	_put(battle, BattleManager.PLAYER, 0, "maw")
	var before: int = battle.life[BattleManager.ENEMY]
	var report := battle.attack(0, BattleManager.DIRECT)
	_check(report["direct"] and battle.life[BattleManager.ENEMY] == before - 4, "ataque direto fere a mão")


func _test_abilities() -> void:
	_check(BattleManager.damage_against(_card("maw"), _card("slump")) == 3, "Peso")
	_check(BattleManager.direct_damage(_card("lurk")) == 4, "Vulto")
	var battle := _new_battle()
	battle.essence[BattleManager.PLAYER] = 10
	battle.hands[BattleManager.PLAYER] = [_card("rust"), _card("maw")]
	battle.board.place(BattleManager.ENEMY, 1, Creature.new(_card("husk")))
	battle.play_card(BattleManager.PLAYER, 0, 0)
	_check(battle.board.get_creature(BattleManager.PLAYER, 0).can_strike(), "Embalo")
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
	battle.board.place(BattleManager.ENEMY, 0, Creature.new(_card("herdeiro")))
	for i in 4:
		battle.end_turn()
	_check(battle.board.get_creature(BattleManager.PLAYER, 0).data.id == &"slump", "as cartas comuns não evoluem")
	_check(battle.board.get_creature(BattleManager.ENEMY, 0).data.id == &"soberano", "o Herdeiro vira Soberano após 2 turnos")


func _test_hand_life() -> void:
	var me := BattleManager.PLAYER
	var rival := BattleManager.ENEMY
	var battle := _new_battle()
	_check(battle.life == [15, 15] and battle.fingers(rival) == 5, "cinco dedos de 3 por lado")
	battle.wound(rival, 1)
	_check(battle.fingers(rival) == 5, "dedo ferido ainda conta")
	battle.wound(rival, 2)
	_check(battle.fingers(rival) == 4, "3 de dano fecham um dedo")
	battle.wound(rival, 99)
	_check(battle.life[rival] == 0 and battle.winner == me, "com a mão fechada, perde")
	# Fechar um dedo por vontade própria.
	var deal := _new_battle()
	deal.essence[me] = 0
	_check(deal.offer(true) and deal.essence[me] == BattleManager.MAX_ESSENCE and deal.life[me] == 12, "um dedo acende as velas")
	_check(not deal.offer(false), "só um dedo por turno")
	deal.end_turn()
	deal.end_turn()
	var held: int = deal.hands[me].size()
	_check(deal.offer(false) and deal.hands[me].size() == held + 2, "um dedo compra 2 cartas")
	deal.end_turn()
	deal.end_turn()
	deal.life[me] = 3
	_check(not deal.can_offer(), "o último dedo não se oferece")
	# O baralho acaba, e o que saiu de jogo volta.
	var dry := _new_battle()
	dry.decks[me] = Deck.new([])
	dry.hands[me] = [_card("wick"), _card("rust")]
	dry.discard(me, 0)
	_put(dry, me, 0, "moth")
	dry.damage_creature(me, 0, 99)
	dry.draw_cards(me, 1)
	_check(dry.hands[me].size() == 2 and dry.decks[me].size() == 1 and dry.used[me].is_empty(), "sem baralho, as cartas usadas voltam")
	var none := _new_battle()
	none.decks[me] = Deck.new([])
	none.hands[me] = []
	none.end_turn()
	none.end_turn()
	_check(not none.is_over(), "ficar sem cartas não é perder")
	# Quem volta sozinho não volta em dobro.
	var ball := _new_battle()
	_put(ball, rival, 0, "bola")
	ball.damage_creature(rival, 0, 99)
	_check(ball.used[rival].is_empty() and ball.claimed.is_empty(), "a Bola volta uma vez só")


# Com três dedos ou menos, cada rival muda.
func _test_rage() -> void:
	var me := BattleManager.PLAYER
	var rival := BattleManager.ENEMY
	for file in DirAccess.get_files_at("res://data/enemies"):
		var enemy: EnemyData = load("res://data/enemies/" + file)
		_check(enemy.generic or (enemy.rage != &"" and enemy.rage_text != ""), "%s muda com três dedos" % file)
	var cases := {&"ligeiro": 1, &"birra": 1}
	for kind: StringName in cases:
		for angry in [false, true]:
			var battle := _new_battle()
			battle.rage = kind
			battle.life[rival] = 9 if angry else 10
			battle.hands[rival] = []
			var target := _put(battle, me, 0, "loom")
			var hp := target.hp
			battle.end_turn()
			if kind == &"birra":
				_check(hp - target.hp == (1 if angry else 0), "a birra fere uma carta só com três dedos")
			else:
				_check(battle.hands[rival].size() == (2 if angry else 1), "o Gatuno compra mais só com três dedos")
	var hungry := _new_battle()
	hungry.rage = &"fome"
	hungry.life[rival] = 5
	hungry.end_turn()
	_put(hungry, rival, 0, "maw")
	_put(hungry, me, 0, "shriek").position = Creature.Position.DEFESA
	hungry.attack(0, 0)
	_check(hungry.life[rival] == 6, "o Faminto se cura ao destruir")
	var grave := _new_battle()
	grave.rule = &"trancada"
	grave.rage = &"cova"
	_check(not grave.is_open(rival, 2), "a gaveta começa trancada para ele também")
	grave.life[rival] = 9
	_check(grave.is_open(rival, 2) and not grave.is_open(me, 2), "com três dedos, ela abre só para ele")


func _test_attack_report() -> void:
	var battle := _new_battle()
	var attacker := _put(battle, BattleManager.PLAYER, 1, "maw")
	attacker.hp = 5 # aguenta o revide
	var foe := _put(battle, BattleManager.ENEMY, 2, "shriek")
	var hp := foe.hp
	var before: int = battle.life[BattleManager.ENEMY]
	var report := battle.attack(1, 2)
	_check(report["damage"] == 4 and report["killed"], "relatório do ataque em outra gaveta")
	_check(report["overflow"] == 4 - hp and battle.life[BattleManager.ENEMY] == before - (4 - hp), "o dano que passa fere a mão")
	_check(attacker.data.id == &"maw", "derrubar não faz evoluir")


# Coloca uma criatura já pronta para agir.
func _put(battle: BattleManager, side: int, lane: int, id: String) -> Creature:
	var creature := Creature.new(_card(id))
	creature.can_attack = true
	battle.board.place(side, lane, creature)
	return creature


func _hide(creature: Creature) -> Creature:
	creature.face_down = true
	creature.position = Creature.Position.DEFESA
	return creature


func _test_face_down() -> void:
	var player := BattleManager.PLAYER
	var rival := BattleManager.ENEMY
	var battle := _new_battle()
	battle.essence[player] = 10
	battle.hands[player] = [_card("shriek")]
	var before: int = battle.life[rival]
	_check(battle.play_card(player, 0, 0, true), "baixar virada")
	var hidden := battle.board.get_creature(player, 0)
	_check(hidden.face_down and hidden.position == Creature.Position.DEFESA, "virada fica em defesa")
	_check(battle.life[rival] == before, "virada não dispara a habilidade")
	_check(not battle.can_flip(player, 0), "não vira no turno em que entrou")
	battle.end_turn()
	battle.end_turn()
	before = battle.life[rival]
	_check(battle.flip(player, 0), "vira no turno seguinte")
	_check(battle.life[rival] == before - 1, "revelar dispara a habilidade")
	_check(hidden.position == Creature.Position.ATAQUE and not battle.can_change_position(player, 0), "vira em ataque e não muda de novo")

	# Atacar uma carta virada revela antes do golpe, e a Emboscada fere quem atacou.
	var ambush := _new_battle()
	var attacker := _put(ambush, player, 0, "slump")
	var lurk := _hide(_put(ambush, rival, 1, "lurk"))
	lurk.hp = 3 # sobrevive ao golpe
	var hp := attacker.hp
	var report := ambush.attack(0, 1)
	_check(report["flipped"] and not lurk.face_down, "o ataque revela a carta")
	_check(attacker.hp == hp - 1, "Emboscada fere o atacante")
	_check(report["counter"] == 0 and report["overflow"] == 0, "carta revelada defende sem revide")

	# A Emboscada que derruba o atacante cancela o golpe.
	var trap := _new_battle()
	_put(trap, player, 0, "shriek").hp = 1
	var waiting := _hide(_put(trap, rival, 0, "lurk"))
	report = trap.attack(0, 0)
	_check(report["attacker_killed"] and trap.board.is_free(player, 0) and waiting.hp == waiting.data.hp, "atacante cai na emboscada")


func _test_combat_positions() -> void:
	var player := BattleManager.PLAYER
	var rival := BattleManager.ENEMY
	var battle := _new_battle()
	var mine := _put(battle, player, 0, "maw")
	var foe := _put(battle, rival, 0, "slump")
	var mine_hp := mine.hp
	var report := battle.attack(0, 0)
	_check(report["counter"] == foe.data.atk and (report["attacker_killed"] or mine.hp == mine_hp - foe.data.atk), "alvo em ataque revida")

	var guard := _new_battle()
	var striker := _put(guard, player, 0, "maw")
	_put(guard, rival, 0, "shriek").position = Creature.Position.DEFESA
	var before: int = guard.life[rival]
	report = guard.attack(0, 0)
	_check(report["killed"] and report["counter"] == 0 and guard.life[rival] == before, "defesa não revida nem deixa dano passar")
	_check(striker.hp == striker.data.hp, "atacar defesa não fere")


func _test_attack_rules() -> void:
	var player := BattleManager.PLAYER
	var rival := BattleManager.ENEMY
	var battle := _new_battle()
	_put(battle, player, 0, "maw")
	_put(battle, rival, 2, "husk")
	_check(battle.attack_targets(0) == [2], "com carta no campo rival não há ataque direto")
	_check(battle.attack(0, BattleManager.DIRECT).is_empty(), "ataque direto recusado")
	battle.attack(0, 2)
	_check(battle.attack_targets(0).is_empty(), "cada criatura ataca uma vez")
	battle.essence[player] = 10
	_check(not battle.can_play(player, 0, 1), "depois de atacar não se baixa carta")

	var fresh := _new_battle()
	fresh.essence[player] = 10
	fresh.hands[player] = [_card("slump")]
	fresh.play_card(player, 0, 0)
	_check(fresh.attack_targets(0).is_empty(), "quem acabou de entrar não ataca")
	_check(not fresh.can_change_position(player, 0), "nem muda de posição")
	fresh.end_turn()
	fresh.end_turn()
	_check(fresh.change_position(player, 0), "muda no turno seguinte")
	_check(not fresh.change_position(player, 0), "só uma vez por turno")
	_check(fresh.attack_targets(0).is_empty(), "em defesa não ataca")


func _test_terrains() -> void:
	var player := BattleManager.PLAYER
	var rival := BattleManager.ENEMY
	var battle := _new_battle()
	battle.essence[player] = 10
	battle.hands[player] = [_card("fogueira"), _card("porao")]
	_check(not battle.can_play(player, 0, 0), "terreno não vai para gaveta")
	_check(battle.play_terrain(player, 0) and battle.terrain.id == &"fogueira", "baixar terreno")
	_check(battle.hit(_card("maw"), _card("shriek")) == 5, "Fogueira: +1 de ataque")
	_check(battle.direct_hit(_card("maw")) == 5, "Fogueira no ataque direto")
	_check(battle.hit(_card("husk"), _card("shriek")) == 0, "Lacuna segue sem atacar")
	_check(battle.play_terrain(player, 0) and battle.terrain.id == &"porao", "o novo terreno substitui")
	_check(battle.hit(_card("maw"), _card("shriek")) == 3, "Porão: todos sofrem 1 a menos")
	battle.end_turn()
	battle.hands[rival] = [_card("fogueira")]
	battle.essence[rival] = 2
	_check(battle.play_terrain(rival, 0) and battle.terrain.id == &"fogueira", "o rival toma o lugar do seu")

	var garden := _new_battle()
	garden.terrain = _card("jardim")
	var hurt := _put(garden, player, 0, "wick")
	hurt.hp = 1
	garden.end_turn()
	_check(hurt.hp == 1, "Jardim só cura quem começa o turno")
	garden.end_turn()
	_check(hurt.hp == 3, "Jardim cura no começo do turno")

	var leak := _new_battle()
	leak.terrain = _card("goteira")
	leak.hands = [[], []]
	var mine: int = leak.life[player]
	var theirs: int = leak.life[rival]
	for i in 3:
		leak.end_turn()
	_check(leak.life[player] == mine - 1 and leak.life[rival] == theirs - 1, "Goteira fere os dois a cada 3 turnos")

	var smart := _new_battle()
	smart.end_turn()
	smart.hands[rival] = [_card("fogueira")]
	smart.essence[rival] = 2
	EnemyAI.play_turn(smart)
	_check(smart.terrain != null, "a IA usa terreno")


func _test_vault() -> void:
	var battle := _new_battle()
	var player := BattleManager.PLAYER
	var rival := BattleManager.ENEMY
	battle.vault = load("res://data/cards/tesouro.tres")
	_put(battle, player, 1, "maw")
	battle.end_turn()
	_check(battle.terrain == battle.vault, "a sala aparece no primeiro turno dele")
	_check(battle.terrain_locked(), "a sala fica trancada")
	battle.end_turn()
	battle.hands[player][0] = load("res://data/cards/fogueira.tres")
	battle.essence[player] = 2
	_check(not battle.can_play_terrain(player, 0), "o jogador não troca a sala")
	battle.end_turn()
	for i in 4:
		battle.end_turn()
	_check(not battle.board.get_creature(player, 1).gilded, "antes do quinto turno nada vira ouro")
	battle.end_turn()
	var whole := battle.board.get_creature(player, 1)
	var was := whole.data
	var life := whole.hp
	battle.end_turn()
	var statue := battle.board.get_creature(player, 1)
	_check(statue.gilded and statue.data.atk == 0, "a carta vira ouro")
	_check(statue.shown() == was and statue.hp == life, "o ouro mantém a cara e a vida da carta")
	battle.end_turn()
	_check(not statue.can_strike() and not statue.can_change_position(), "o ouro não faz nada")
	battle.damage_creature(player, 1, life)
	_check(battle.board.get_creature(player, 1) == null, "o ouro cai quando a vida acaba")
	_check(not battle.is_over(), "o duelo segue")
	_check(load("res://data/enemies/nobre.tres").vault != null, "a Nobre tem a sala")


func _test_theft() -> void:
	var battle := _new_battle()
	var player := BattleManager.PLAYER
	var rival := BattleManager.ENEMY
	_put(battle, player, 1, "maw")
	var theirs: int = battle.decks[rival].size()
	_check(battle.steal(1).id == &"maw", "o furto leva a carta")
	_check(battle.board.get_creature(player, 1) == null, "a gaveta fica vazia")
	_check(battle.decks[rival].size() == theirs + 1, "a carta vai para o monte dele")
	_check(battle.steal(1) == null, "gaveta vazia não tem o que furtar")
	_check(load("res://data/enemies/gatuno.tres").steals, "o Gatuno furta")


func _test_new_abilities() -> void:
	var player := BattleManager.PLAYER
	var rival := BattleManager.ENEMY
	var battle := _new_battle()
	_put(battle, player, 0, "gnash")
	_put(battle, rival, 0, "shriek").position = Creature.Position.DEFESA
	var before: int = battle.life[rival]
	var report := battle.attack(0, 0)
	_check(report["overflow"] == 2 and battle.life[rival] == before - 2, "Perfurar atravessa a defesa")

	var bye := _new_battle()
	_put(bye, player, 0, "maw")
	_put(bye, rival, 0, "chime").position = Creature.Position.DEFESA
	var held: int = bye.hands[rival].size()
	bye.attack(0, 0)
	_check(bye.hands[rival].size() == held + 1, "Despedida compra ao cair")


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
			_check(node["row"] != 0 or node["kind"] == MapGen.Kind.FIGHT, "primeira fileira é combate")


func _test_bond() -> void:
	var battle := _new_battle()
	var side := battle.active
	var friend := Creature.new(load("res://data/cards/maw.tres"))
	var keeper := Creature.new(load("res://data/cards/tether.tres"))
	battle.board.place(side, 0, friend)
	battle.board.place(side, 1, keeper)
	battle.tie(side)
	_check(keeper.bond == friend, "o Elo se liga à aliada")
	battle.damage_creature(side, 0, 99)
	_check(battle.board.get_creature(side, 0) == friend and friend.hp == 1, "a ligada sobrevive com 1")
	_check(battle.board.get_creature(side, 1) == null, "quem tem o Elo cai no lugar")
	battle.damage_creature(side, 0, 99)
	_check(battle.board.get_creature(side, 0) == null, "o Elo só salva uma vez")


func _test_revive() -> void:
	# Um duelo parado não dura para sempre: o cansaço fere a mão.
	var tired := _new_battle()
	for i in 120:
		if tired.is_over():
			break
		tired.end_turn()
	_check(tired.is_over(), "o cansaço acaba um duelo em que ninguém faz nada")
	# Com a carta do Quill, dois dedos se abrem de novo, uma vez.
	var saved := _new_battle()
	saved.second_life = true
	var tears := [0]
	saved.revived.connect(func(_side: int) -> void: tears[0] += 1)
	saved.wound(BattleManager.PLAYER, 99)
	_check(not saved.is_over() and saved.fingers(BattleManager.PLAYER) == BattleManager.REVIVE_FINGERS, "a carta rasgada abre dois dedos")
	_check(tears[0] == 1, "o rasgo avisa a interface")
	saved.wound(BattleManager.PLAYER, 99)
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


func _test_rival_rules() -> void:
	var locked := _new_battle()
	locked.rule = &"trancada"
	locked.essence[BattleManager.PLAYER] = 2
	_check(not locked.can_play(BattleManager.PLAYER, 0, BattleManager.LOCKED_LANE), "gaveta trancada não recebe carta")
	_check(locked.can_play(BattleManager.PLAYER, 0, 0), "as outras gavetas seguem abertas")

	var thief := _new_battle()
	thief.rule = &"colecionador"
	thief.end_turn()
	_put(thief, BattleManager.ENEMY, 0, "maw")
	_put(thief, BattleManager.PLAYER, 0, "shriek").position = Creature.Position.DEFESA
	var before: int = thief.decks[BattleManager.ENEMY].size()
	thief.attack(0, 0)
	_check(thief.decks[BattleManager.ENEMY].size() == before + 1, "o colecionador guarda o que derruba")

	var tide := _new_battle()
	tide.rule = &"mare"
	var rises := [0]
	tide.tide.connect(func(_amount: int) -> void: rises[0] += 1)
	for i in 6:
		tide.end_turn()
	_check(rises[0] == 1, "a maré sobe a cada 3 turnos do rival")

	var puppeteer := _new_battle()
	puppeteer.rule = &"fios"
	var heavy := _put(puppeteer, BattleManager.PLAYER, 0, "maw")
	var light := _put(puppeteer, BattleManager.PLAYER, 1, "creak")
	for i in 8:
		puppeteer.end_turn()
	_check(heavy.strung == 0 and light.strung < 0, "o fio prende a carta aberta de maior ataque no 4º turno dele")

	var strings := _new_battle()
	strings.rule = &"fios"
	var first := _put(strings, BattleManager.PLAYER, 0, "maw")
	var second := _put(strings, BattleManager.PLAYER, 1, "creak")
	var puppet := _put(strings, BattleManager.PLAYER, 2, "maw")
	puppet.strung = 0
	strings.end_turn()
	_check(strings.board.get_creature(BattleManager.PLAYER, 2) == null and strings.board.get_creature(BattleManager.ENEMY, 2) == puppet and puppet.strung < 0 and puppet.tied,
			"a carta presa passa para o lado dele e fica dele")
	var full := _new_battle()
	full.rule = &"fios"
	for lane in Board.LANES:
		_put(full, BattleManager.ENEMY, lane, "creak")
	var one := _put(full, BattleManager.PLAYER, 0, "maw")
	var other := _put(full, BattleManager.PLAYER, 1, "creak")
	one.strung = 0
	var other_hp := other.hp
	full.end_turn()
	_check(full.board.get_creature(BattleManager.PLAYER, 0) == one and other.hp < other_hp, "sem gaveta livre do lado dele, a carta presa ataca a mais fraca")

	var snare := _new_battle()
	var me := snare.active
	var foe := 1 - me
	snare.hands[me] = [load("res://data/cards/pregos.tres"), load("res://data/cards/rascunho.tres"), load("res://data/cards/pregos.tres")]
	snare.essence[me] = 5
	_check(snare.can_arm(me, 0) and not snare.can_play(me, 0, 0) and not snare.can_cast(me, 0), "armadilha se arma, não vai para gaveta nem se usa como magia")
	_check(snare.arm(me, 0) and snare.traps[me] != null and snare.essence[me] == 4, "armar gasta o foco e guarda a carta")
	_check(not snare.can_arm(me, 1) and not snare.can_arm(me, 0), "só uma armadilha por jogador")
	var before_hand: int = snare.hands[me].size()
	_check(snare.cast(me, 0) and snare.hands[me].size() == before_hand - 1 + 2 and snare.essence[me] == 3, "a magia se usa na hora e compra 2")
	snare.end_turn()
	var attacker := _put(snare, foe, 0, "loom")
	var guarded := _put(snare, me, 0, "wick")
	var report := snare.attack(0, 0)
	_check(report["negated"] and guarded.hp == guarded.data.hp, "a armadilha faz o ataque falhar")
	_check(attacker.hp == attacker.data.hp - 2 and snare.traps[me] == null, "quem atacou leva 2 e a armadilha se gasta")

	var patient := _new_battle()
	var owner := patient.active
	patient.hands[owner] = [load("res://data/cards/pregos.tres")]
	patient.essence[owner] = 2
	patient.arm(owner, 0)
	patient.end_turn()
	_put(patient, 1 - owner, 0, "loom")
	_put(patient, owner, 0, "wick")
	patient.hold_trap = true
	var passed := patient.attack(0, 0)
	_check(not passed["negated"] and patient.traps[owner] != null and passed["damage"] > 0, "deixar passar mantém a armadilha armada")


func _test_forecast() -> void:
	var battle := BattleManager.new()
	battle.start([_card("husk"), _card("husk"), _card("husk"), _card("husk"), _card("husk"), _card("husk")],
			[_card("husk"), _card("husk"), _card("husk"), _card("husk"), _card("husk"), _card("husk")], false)
	var open := PlayForecast.of_summon(battle, _card("rust"), 0)
	_check(open["lines"][0][0] == "Já pode atacar", "Embalo avisa que já ataca")
	_put(battle, BattleManager.PLAYER, 1, "rust")
	_check(PlayForecast.of_attack(battle, 1, BattleManager.DIRECT)["lines"][0][0].contains("3"), "prévia do ataque direto")
	var husk := _put(battle, BattleManager.ENEMY, 0, "husk")
	_check(PlayForecast.of_summon(battle, _card("maw"), 0)["kills"], "avisa que a carta da frente cai")
	_check(PlayForecast.of_attack(battle, 1, 0)["kills"], "prévia do ataque que derruba")
	_check(husk.hp == 1, "a prévia não mexe no duelo")
	_hide(husk)
	var blind := PlayForecast.of_attack(battle, 1, 0)
	_check(not blind["kills"] and blind["lines"].size() == 1, "a prévia não entrega a carta virada")


func _test_known_rivals() -> void:
	var run: Node = load("res://scripts/run/run_state.gd").new()
	var rival: EnemyData = load("res://data/enemies/gatuno.tres")
	run.new_run(1)
	_check(not run.knows(rival), "rival novo é desconhecido")
	run.learn(rival)
	run.new_run(2)
	_check(run.knows(rival), "o que se aprendeu vale na run seguinte")
	run.free()


func _test_exclusive_cards() -> void:
	var player := BattleManager.PLAYER
	var rival := BattleManager.ENEMY
	# Fartura: cresce ao derrubar.
	var battle := _new_battle()
	var eater := _put(battle, player, 0, "fartura")
	eater.hp = 9 # aguenta o revide
	_put(battle, rival, 0, "fang")
	battle.attack(0, 0)
	_check(eater.data.atk == 4, "Fartura ganha 1 de ataque ao derrubar")
	var husked := _new_battle()
	var eater4 := _put(husked, player, 0, "fartura")
	_put(husked, rival, 0, "husk")
	husked.attack(0, 0)
	_check(eater4.data.atk == 4, "Fartura ganha ao derrubar uma Lacuna também")
	var shut := _new_battle()
	var eater2 := _put(shut, player, 0, "fartura")
	_hide(_put(shut, rival, 0, "shriek"))
	shut.attack(0, 0)
	_check(eater2.data.atk == 4, "Fartura ganha ao derrubar carta virada")
	var shut2 := _new_battle()
	var eater3 := _put(shut2, player, 0, "fartura")
	_put(shut2, rival, 0, "shriek").position = Creature.Position.DEFESA
	shut2.attack(0, 0)
	_check(eater3.data.atk == 4, "Fartura ganha ao derrubar carta em defesa")
	# Fartura escala sem limite: cada abate soma de novo.
	for kills in 12:
		battle.life[rival] = 15 # o que sobra dos golpes não pode acabar o duelo
		var prey := _put(battle, rival, 1, "shriek")
		eater.can_attack = true
		eater.attacked = false
		eater.hp = 99
		battle.attack(0, 1)
	_check(eater.data.atk == 4 + 12 and eater.data.fed == 13, "a Fartura escala sem teto")
	# Banquete: o jogador escolhe quem é sacrificado.
	var feast := _new_battle()
	_put(feast, player, 0, "shriek")
	_put(feast, player, 1, "loom")
	feast.hands[player] = [_card("banquete")]
	feast.essence[player] = 2
	_check(feast.cast(player, 0, 1) and feast.board.get_creature(player, 1) == null and feast.board.get_creature(player, 0) != null, "o Banquete sacrifica a carta escolhida")
	# Osso: ao cair, o rival esquece 2.
	battle = _new_battle()
	_put(battle, player, 0, "loom")
	_put(battle, rival, 0, "osso")
	var life_before: int = battle.life[player]
	battle.attack(0, 0)
	_check(battle.board.get_creature(rival, 0) == null and battle.life[player] == life_before - 2, "Osso fere em 2 a mão de quem o derruba")
	# Bola volta ao topo do monte; Caixa-surpresa volta à mão.
	battle = _new_battle()
	_put(battle, player, 0, "loom")
	_put(battle, rival, 0, "bola").hp = 4 # sem dano que sobre para apagar o monte
	battle.attack(0, 0)
	_check(battle.decks[rival].cards.any(func(card: CardData) -> bool: return card.id == &"bola"), "Bola volta ao monte")
	battle = _new_battle()
	_put(battle, player, 0, "loom")
	_hide(_put(battle, rival, 0, "caixa"))
	var hand_before: int = battle.hands[rival].size()
	battle.attack(0, 0)
	_check(battle.hands[rival].size() == hand_before + 1, "Caixa-surpresa volta à mão ao cair")
	# Cova: quem ataca fica enterrado no turno seguinte.
	battle = _new_battle()
	battle.traps[rival] = _card("cova")
	_put(battle, rival, 0, "creak")
	var digger := _put(battle, player, 0, "loom")
	battle.attack(0, 0)
	_check(digger.buried == 1, "Cova enterra quem ataca")
	battle.end_turn()
	battle.end_turn()
	_check(not digger.can_attack, "carta enterrada não ataca no turno seguinte")
	_check(digger.stuck, "a terra fica enquanto ela não pode atacar")
	battle.end_turn()
	battle.end_turn()
	_check(digger.can_attack and not digger.stuck, "a carta se solta depois")
	# Tributo: quando cai, a aliada de maior ataque ganha 1 de ataque e de vida, e leva isso ao evoluir.
	battle = _new_battle()
	_put(battle, player, 0, "maw")
	_put(battle, rival, 0, "subdito")
	var heir := _put(battle, rival, 1, "herdeiro")
	var crown: int = heir.data.atk
	battle.attack(0, 0)
	_check(heir.data.atk == crown + 1 and heir.hp == 5, "o Tributo fortalece a aliada mais forte")
	heir.evolve()
	_check(heir.data.atk == 6 and heir.hp == 7, "quem recebeu o tributo evolui com ele")
	# Estátua: age sobre o adversário de quem a usa e deixa a carta na posição em que estava.
	battle = _new_battle()
	var target := _put(battle, rival, 1, "loom")
	battle.gild_one(player, BattleManager.FROM_SPELL)
	_check(target.gilded and target.position == Creature.Position.ATAQUE and not target.can_strike() and not target.can_change_position(), "a Estátua do jogador doura a carta do rival, parada onde estava")
	# Herdeiro: não evolui mais no turno seguinte, só depois de 2.
	battle = _new_battle()
	battle.hands[player].append(_card("herdeiro"))
	battle.essence[player] = 3
	battle.play_card(player, battle.hands[player].size() - 1, 0)
	battle.end_turn()
	battle.end_turn()
	_check(battle.board.get_creature(player, 0).data.id == &"herdeiro", "Herdeiro não evolui em um turno")
	battle.end_turn()
	battle.end_turn()
	_check(battle.board.get_creature(player, 0).data.id == &"soberano", "Herdeiro evolui em dois turnos")
	# Cetro: aberto na mesa, as cartas do dono batem com +1; virado, não.
	battle = _new_battle()
	var base := battle.hit(_card("subdito"), _card("loom"), rival)
	var scepter := _put(battle, rival, 0, "cetro")
	_check(battle.hit(_card("subdito"), _card("loom"), rival) == base + 1, "Cetro: +1 nas cartas do dono")
	_check(battle.hit(_card("maw"), _card("loom"), player) == battle.hit(_card("maw"), _card("loom"), -1), "Cetro: não ajuda o outro lado")
	scepter.face_down = true
	_check(battle.hit(_card("subdito"), _card("loom"), rival) == base, "Cetro virado não conta")
	# Ouro: com uma estátua já na mesa, a nova quebra a antiga.
	battle = _new_battle()
	var first_gold := _put(battle, player, 0, "slump")
	battle.gild_one(rival, BattleManager.FROM_ROOM)
	var second := _put(battle, player, 1, "maw")
	battle.gild_one(rival, BattleManager.FROM_ROOM)
	_check(first_gold.gilded and battle.board.get_creature(player, 0) == null and second.gilded, "a estátua antiga se quebra e a nova vira ouro")
	# Pião: muda de gaveta uma vez só por começo de turno, mesmo indo para uma gaveta à frente.
	for trial in 40:
		battle = _new_battle()
		var top := _put(battle, rival, 0, "piao")
		battle.end_turn()
		var moved := 0
		for lane in Board.LANES:
			if battle.board.get_creature(rival, lane) == top and lane != 0:
				moved += 1
		_check(moved <= 1 and top.wandered_at == battle.turn_serial, "o Pião roda uma vez por turno")
	# Gazua: vira todas as cartas.
	battle = _new_battle()
	_hide(_put(battle, rival, 0, "creak"))
	_hide(_put(battle, player, 1, "creak"))
	battle.reveal_all()
	_check(not battle.board.get_creature(rival, 0).face_down and not battle.board.get_creature(player, 1).face_down, "Gazua revela as cartas dos dois lados")
	# E não dispara o efeito delas: a Mão-leve revelada assim não furta nada.
	battle = _new_battle()
	_hide(_put(battle, rival, 0, "maoleve"))
	var untouched: int = battle.hands[player].size()
	battle.reveal_all()
	_check(battle.hands[player].size() == untouched and not battle.board.get_creature(rival, 0).face_down, "a Gazua revela sem ativar o efeito")
	# Mão-leve: leva uma carta da mão rival para o fundo do monte dele.
	battle = _new_battle()
	battle.hands[player].append(_card("maoleve"))
	battle.essence[player] = 3
	var foe_hand: int = battle.hands[rival].size()
	var my_deck: int = battle.decks[player].size()
	var taken: Array = []
	battle.acted.connect(func(event: Dictionary) -> void:
		if event["kind"] == &"fx_furto":
			taken.append(event["card"]))
	battle.play_card(player, battle.hands[player].size() - 1, 0)
	_check(taken.size() == 1 and taken[0] == battle.decks[player].cards[0], "a carta anunciada no furto é a que vai para o fundo do monte")
	_check(battle.hands[rival].size() == foe_hand - 1 and battle.decks[player].size() == my_deck + 1, "Mão-leve rouba uma carta da mão")


func _test_ai() -> void:
	var player := BattleManager.PLAYER
	var rival := BattleManager.ENEMY
	# Entre um alvo que ela derruba e um que não, escolhe derrubar.
	var battle := _new_battle()
	battle.end_turn()
	_put(battle, rival, 0, "maw")
	_put(battle, player, 0, "slump_sharp")
	_put(battle, player, 2, "shriek")
	_check(EnemyAI.next_attack(battle) == [0, 2], "a IA ataca o alvo que derruba")

	# Carta virada é desconhecida: o palpite não muda com o que está embaixo.
	var guess := _new_battle()
	guess.end_turn()
	_put(guess, rival, 0, "shriek")
	_hide(_put(guess, player, 1, "husk"))
	var first := EnemyAI.next_attack(guess)
	_hide(_put(guess, player, 1, "slump_sharp"))
	_check(first == [0, 1] and EnemyAI.next_attack(guess) == first, "a IA não espia")

	# Uma carta que morreria aberta entra virada.
	var shy := _new_battle()
	shy.end_turn()
	_put(shy, player, 0, "maw")
	shy.hands[rival] = [_card("wick")]
	shy.essence[rival] = 2
	EnemyAI.play_turn(shy)
	var played: Array = range(3).map(func(lane: int) -> Creature: return shy.board.get_creature(rival, lane)).filter(func(c: Creature) -> bool: return c != null)
	_check(played.size() == 1 and played[0].face_down, "a IA esconde o que morreria")

	# O mapa: os Estranhos ocupam combates comuns, sempre do mesmo jeito para a mesma semente.
	var generics := 0
	var named := 0
	for seed_value in 40:
		var map := MapGen.generate(seed_value)
		_check(map == MapGen.generate(seed_value), "o mapa da semente %d não muda" % seed_value)
		for room: Dictionary in map:
			if room["enemy"] == MapGen.GENERIC_ENEMY:
				generics += 1
				_check(room["kind"] == MapGen.Kind.FIGHT, "o Estranho só aparece em combate comum")
			elif room["kind"] == MapGen.Kind.FIGHT:
				named += 1
	_check(generics > 0 and named > 0 and generics > named, "a maioria dos combates comuns tem um Estranho, e ainda sobram rivais com nome")

	# A IA usa magia e arma armadilha.
	var tricky := _new_battle()
	tricky.end_turn()
	_put(tricky, player, 0, "maw")
	tricky.hands[rival] = [_card("rascunho"), _card("pregos")]
	tricky.essence[rival] = 2
	var hand_before: int = tricky.hands[rival].size()
	EnemyAI.play_turn(tricky)
	_check(tricky.traps[rival] != null and tricky.ai_memory["armed"], "a IA arma a armadilha")
	_check(tricky.ai_memory["casts"].size() == 1 and tricky.hands[rival].size() == hand_before - 2 + 2, "a IA usa a magia e compra")
	var kinds: Array = tricky.ai_memory["moves"].map(func(move: Dictionary) -> StringName: return move["kind"])
	_check(kinds.size() == 2 and kinds.has(&"cast") and kinds.has(&"arm"), "as jogadas da IA ficam guardadas em ordem")
	_check(tricky.ai_memory["moves"][kinds.find(&"cast")]["drawn"] == 2, "a magia da IA sabe quantas cartas comprou")
	# Cada efeito sabe que magia o causou.
	var marked := _new_battle()
	var seen: Array = []
	marked.acted.connect(func(event: Dictionary) -> void: seen.append(event["cast"]))
	_put(marked, rival, 0, "maw")
	marked.hands[player] = [_card("estatua")]
	marked.essence[player] = 2
	marked.cast(player, 0)
	marked.announce(&"cura", Vector2i(0, 0), Vector2i(0, 0), 1)
	_check(seen == [1, 0], "o efeito da magia sai marcado com ela, e os outros não")
	var crowded := _new_battle()
	crowded.end_turn()
	crowded.hands[rival] = [_card("rascunho"), _card("creak"), _card("creak"), _card("creak"), _card("creak")]
	crowded.essence[rival] = 2
	crowded.active = rival
	_check(crowded.cast(rival, 0) and crowded.hands[rival].size() == 6, "comprar por efeito de carta passa do limite da mão")

	# Partidas inteiras entre duas IAs terminam sem travar.
	for seed_value in 20:
		seed(seed_value)
		var game := BattleManager.new()
		var deck: Array = []
		for id in ["lurk", "maw", "rust", "slump", "creak", "drip", "shriek", "wick", "husk", "husk"]:
			deck.append(_card(id))
			deck.append(_card(id))
		game.start(deck, deck)
		for turn in 200:
			if game.is_over():
				break
			EnemyAI.play_turn(game)
			var move := EnemyAI.next_attack(game)
			while not move.is_empty():
				game.attack(move[0], move[1])
				move = EnemyAI.next_attack(game)
			game.end_turn()
		_check(game.is_over(), "o duelo entre IAs acaba (semente %d)" % seed_value)


func _test_save() -> void:
	var path := "user://run_teste.save"
	var run: Node = load("res://scripts/run/run_state.gd").new()
	run.save_path = path
	run.new_run(42)
	run.enter(run.available()[0])
	run.take_reward(_card("drip"))
	run.fragments = 7
	run.quill = true
	run.sold = {3: [&"lurk"]}
	run.save_run()
	var loaded: Node = load("res://scripts/run/run_state.gd").new()
	loaded.save_path = path
	_check(loaded.load_run() and loaded.has_run(), "a run salva carrega")
	_check(loaded.deck == run.deck and loaded.map == run.map, "baralho e mapa voltam iguais")
	_check(loaded.cleared == run.cleared and loaded.fragments == 7 and loaded.quill and loaded.sold == run.sold, "o progresso volta igual")
	_check(loaded.trail == run.trail, "o caminho feito no mapa volta igual")
	# Uma run antiga, sem o caminho: o refeito começa na primeira fileira e chega à sala vencida, uma sala por fileira.
	var last: Dictionary = loaded.map.filter(func(room: Dictionary) -> bool: return room["row"] == 3)[0]
	loaded.trail = []
	loaded.cleared = last["id"]
	loaded._complete_trail()
	var rows: Array = loaded.trail.map(func(id: int) -> int: return loaded.map[id]["row"])
	_check(rows == [0, 1, 2, 3] and loaded.map[loaded.trail[2]]["next"].has(last["id"]), "o caminho de uma run antiga é refeito")
	loaded.finish_run()
	loaded.save_run()
	_check(loaded.has_save() and not loaded.has_run(), "run vencida não aparece em Continuar")
	DirAccess.remove_absolute(path)
	run.free()
	loaded.free()


func _with_relics(relics: Array, cards := ["creak"]) -> BattleManager:
	var deck: Array = []
	for i in 20:
		deck.append(_card(cards[i % cards.size()]))
	var battle := BattleManager.new()
	battle.relics = relics
	battle.start(deck, deck, false)
	return battle


func _test_relics() -> void:
	var me := BattleManager.PLAYER
	var foe := BattleManager.ENEMY
	for id: StringName in Relics.ALL:
		_check(ResourceLoader.exists("res://art/acessorios/%s.glb" % id), "relíquia sem modelo: %s" % id)
	_check(_with_relics([&"anel_ouro"]).essence[me] == 2, "Anel de ouro: duas velas")
	_check(_with_relics([&"atadura_velha"]).life == [20, 15], "Atadura velha: 4 por dedo, só o jogador")

	var battle := _with_relics([&"anel_cobre_martelado"])
	_put(battle, me, 0, "creak")
	var held: int = battle.hands[me].size()
	battle.damage_creature(me, 0, 99)
	_check(battle.hands[me].size() == held + 1 and battle.used[me].is_empty(), "Anel martelado: volta para a mão")
	_put(battle, me, 0, "creak")
	battle.damage_creature(me, 0, 99)
	_check(battle.hands[me].size() == held + 1 and battle.used[me].size() == 1, "Anel martelado: só a primeira")

	battle = _with_relics([&"anel_cobre_torcido", &"fita_laco"], ["rust"])
	battle.essence[me] = 2
	battle.play_card(me, 0, 0)
	var first := battle.board.get_creature(me, 0)
	_check(first.data.atk == _card("rust").atk + 1 and first.hp == _card("rust").hp + 1 and first.origin == _card("rust"), "Anel trançado: +1/+1")
	_check(battle.essence[me] == 1, "Fita com laço: a primeira custa 1 a menos")
	battle.essence[me] = 2
	battle.hands[me].append(_card("rust"))
	battle.play_card(me, battle.hands[me].size() - 1, 1)
	_check(battle.essence[me] == 0, "Fita com laço: só a primeira")

	battle = _with_relics([&"anel_prego"])
	_check(battle.direct_hit(_card("maw"), me) == battle.direct_hit(_card("maw"), foe) + 1, "Prego: direto +1, só o jogador")

	battle = _with_relics([&"anel_ferro"])
	_put(battle, foe, 0, "maw")
	battle.end_turn()
	battle.attack(0, BattleManager.DIRECT)
	_check(battle.life[me] == 15 - _card("maw").atk + 2, "Anel de ferro: primeiro ataque -2")
	_check(battle.direct_hit(_card("maw"), foe) == _card("maw").atk, "Anel de ferro: só o primeiro")

	battle = _with_relics([&"dedal_ferro"])
	battle.wound(me, 3)
	battle.wound(me, 3)
	_check(battle.life[me] == 11, "Dedal de ferro: só o primeiro dano")
	battle = _with_relics([&"dedal_prata"])
	battle.wound(me, 9)
	_check(battle.fingers(me) == 4, "Dedal de prata: um dedo por golpe")
	battle = _with_relics([&"atadura_sangue"])
	held = battle.hands[me].size()
	battle.wound(me, 6)
	_check(battle.hands[me].size() == held + 2, "Atadura com sangue: uma carta por dedo")
	battle = _with_relics([&"fita_no"])
	held = battle.hands[me].size()
	battle.offer(false)
	_check(battle.hands[me].size() == held + 3, "Fita com nó: 3 cartas")
	battle = _with_relics([&"dedal_latao"])
	held = battle.hands[me].size()
	battle.discard(me, 0)
	battle.discard(me, 0)
	_check(battle.hands[me].size() == held - 1, "Dedal de latão: só o primeiro descarte compra")
	battle = _with_relics([&"atadura_limpa"])
	battle.wound(me, 3)
	for i in 4:
		battle.end_turn()
	_check(battle.life[me] == 13, "Atadura limpa: cura no terceiro turno")

	battle = _with_relics([&"corrente_ferro"])
	_check(battle.hit(_card("maw"), _card("creak"), me) == battle.hit(_card("maw"), _card("creak"), foe), "Corrente de ferro: mão aberta não muda")
	battle.wound(me, 6)
	_check(battle.hit(_card("maw"), _card("creak"), me) == battle.hit(_card("maw"), _card("creak"), foe) + 1, "Corrente de ferro: +1")
	battle = _with_relics([&"corrente_cadeado"])
	_check(battle.hit(_card("maw"), _card("creak"), foe, true) == battle.hit(_card("maw"), _card("creak"), foe) - 1, "Cadeado: -1 em defesa")
	battle = _with_relics([&"anel_cobre_velho"])
	var weak := _put(battle, me, 0, "creak")
	weak.hp = 1
	weak.position = Creature.Position.DEFESA
	var killer := _put(battle, foe, 0, "maw")
	battle.end_turn()
	battle.attack(0, 0)
	_check(battle.board.get_creature(me, 0) == null and killer.hp == killer.data.hp - 1, "Anel azinhavrado: quem destrói leva 1")

	_check(Relics.swaps(&"fita_no", [&"anel_ouro", &"atadura_limpa"]) == [&"atadura_limpa"], "no pulso só cabe uma")
	_check(Relics.swaps(&"anel_ferro", [&"anel_ouro", &"atadura_limpa"]).is_empty(), "há lugar para a terceira")
	var run: Node = load("res://scripts/run/run_state.gd").new()
	run.new_run(3)
	for id: StringName in [&"anel_ouro", &"fita_no", &"anel_ferro", &"dedal_prata"]:
		run.wear(id)
	_check(run.relics == [&"anel_ouro", &"fita_no", &"anel_ferro"], "no máximo três")
	run.wear(&"dedal_prata", &"anel_ouro")
	_check(run.relics[0] == &"dedal_prata" and run.relics.size() == 3, "a troca fica no mesmo lugar")
	run.save_path = "user://teste_regras.save"
	run.save_run()
	run.relics = []
	run.load_run()
	_check(run.relics == [&"dedal_prata", &"fita_no", &"anel_ferro"], "relíquias salvas")
	DirAccess.remove_absolute(run.save_path)
	run.new_run(3)
	_check(run.relics.is_empty(), "run nova começa sem relíquias")
	run.free()


func _test_ashes() -> void:
	var run: Node = load("res://scripts/run/run_state.gd").new()
	run.new_run(7)
	var plain: Array = run.deck.duplicate()
	_check(AshBank.held() == 0 and not AshBank.buy_upgrade(&"bolso"), "sem cinzas não se compra")
	_check(Relics.tier(&"anel_cobre_velho") == 4, "Anel azinhavrado é lendário")
	for level: int in Relics.ALL.values().map(func(piece: Array) -> int: return piece[2]):
		_check(level < Relics.TIER_NAMES.size() and level < Relics.TIER_WEIGHTS.size(), "nível sem nome ou peso")
	AshBank.earn(1000)
	_check(AshBank.buy_upgrade(&"bolso") and AshBank.held() == 985 and AshBank.level(&"bolso") == 1, "a melhoria custa o que diz")
	for i in 5:
		AshBank.buy_upgrade(&"bolso")
	_check(AshBank.level(&"bolso") == 3 and AshBank.held() == 905, "a melhoria para no último nível")
	for id: StringName in [&"guardada", &"guardada", &"fregues", &"faro", &"heranca"]:
		_check(AshBank.buy_upgrade(id), "comprar %s" % id)
	run.enter(0)
	var offers: Array = run.shop_offers()
	run.new_run(7)
	_check(run.fragments == run.STARTING_FRAGMENTS + 3, "Bolso fundo: fragmentos a mais")
	_check(run.deck.size() == plain.size() and run.deck.filter(func(card: CardData) -> bool: return card.is_gap).size() == 8, "Carta guardada: duas no lugar de Vazios")
	_check(run.relics.size() == 1 and Relics.tier(run.relics[0]) == 1, "Herança: um artefato comum")
	_check(offers.all(func(offer: Dictionary) -> bool: return offer["price"] == maxi(run.price_of(offer["card"]) - 1, 1)), "Freguês antigo: 1 a menos")
	# O que foi comprado volta do arquivo.
	var left := AshBank.held()
	AshBank._loaded_from = ""
	_check(AshBank.held() == left and AshBank.level(&"guardada") == 2, "a loja volta igual do arquivo")
	run.free()
	DirAccess.remove_absolute(AshBank.path)
	AshBank._loaded_from = ""


func _test_difficulty() -> void:
	# O rival fala no tom do nível: comum até o 3, desconfia do 4 ao 6, sabe no 7 e no 8.
	var boy: EnemyData = load("res://data/enemies/menino.tres")
	_check(boy.lines_at(3)[&"entrada"] == boy.lines[&"entrada"] and boy.lines_at(5)[&"entrada"] == boy.lines[&"entrada_desconfia"] \
			and boy.lines_at(8)[&"entrada"] == boy.lines[&"entrada_sabe"] and boy.lines_at(8)[&"perdeu"] == boy.lines[&"perdeu"] \
			and not boy.lines_at(8).has(&"entrada_sabe"), "falas no tom do nível")
	_check(Difficulty.RULES.size() == Difficulty.COUNT + 1, "uma regra por nível")
	_check(AshBank.top_level() == 1 and AshBank.open_level(2) and not AshBank.open_level(2) and AshBank.top_level() == 2, "vencer abre o nível seguinte")
	_check(AshBank.open_level(99) and AshBank.top_level() == Difficulty.COUNT, "o último nível é o 8")
	var run: Node = load("res://scripts/run/run_state.gd").new()
	run.start_run(1)
	_check(run.quill and run.fragments == 3 and run.deck.size() == 20, "nível 1: o jogo como ele é")
	for level in range(1, Difficulty.COUNT + 1):
		run.quill = false
		run.start_run(level)
		_check(run.quill == (level < Difficulty.NO_QUILL), "nível %d: a carta do Quill vem até o nível 3" % level)
	var hard: Dictionary = {}
	while hard.is_empty() or run.map.filter(_stranger_room).is_empty():
		run.start_run(8)
		for room: Dictionary in run.map:
			if room["kind"] == MapGen.Kind.HARD:
				hard = room
	_check(not run.quill and run.fragments == 0 and run.deck.size() == 22, "nível 8: sem bilhete, sem fragmentos, 2 Vazios a mais")
	var maw := _card("maw")
	run.enter(hard["id"])
	var pair: Array = run.empowered([maw, maw])
	var tough: CardData = pair[0]
	_check(tough.hp == maw.hp + 1 and tough.atk == maw.atk and pair[1] == maw, "combate difícil: metade com +1 de vida")
	_check(run.ash_reward() == 17, "nível 8: 6 cinzas viram 17")
	run.take_reward(_card("drip"))
	_check(run.ashes == 17, "a sala vencida paga as cinzas")
	var stranger: Dictionary = run.map.filter(_stranger_room)[0]
	run.enter(stranger["id"])
	_check(run.empowered([maw])[0].hp == maw.hp + int(stranger["tier"]) + 1, "Estranhos com +1 de vida")
	run.difficulty = 1
	_check(run.ash_reward() == 3, "nível 1: 3 cinzas por combate")
	run.save_path = "user://teste_regras.save"
	run.difficulty = 5
	run.save_run()
	run.difficulty = 1
	_check(run.load_run() and run.difficulty == 5 and run.ashes == 17, "nível e cinzas voltam do save")
	DirAccess.remove_absolute(run.save_path)
	run.free()


func _stranger_room(room: Dictionary) -> bool:
	return room["kind"] == MapGen.Kind.FIGHT and room["enemy"] == MapGen.GENERIC_ENEMY
