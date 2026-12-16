class_name MapGen
extends RefCounted

# Mapa de salas em losangos: começa no alto e desce, com caminhos que se cruzam.
# O mesmo número de semente sempre dá o mesmo mapa.
enum Kind { FIGHT, HARD, MEMORY, BOSS, SHOP, TREASURE }

const COLS := 5
const ROWS := 6 # fileiras de salas; o chefe fica numa fileira a mais
const PATHS := 3
const KIND_NAMES := ["Combate", "Combate difícil", "Lembrança", "Último rival", "Mercador", "Tesouro"]
const TREASURES := 2 # salas do tesouro por mapa
const RARE_ENEMY := 5 # a Mercenária
const RARE_CHANCE := 0.0 # desligada por enquanto (era 0.12): a Mercenária não aparece nos mapas
const GENERIC_ENEMY := 6 # o Estranho: a mão sem nome das salas comuns
const GENERIC_CHANCE := 0.65 # chance de um combate comum ser com um Estranho; os rivais com nome ficam com o resto e com os combates difíceis
const PUPPETEER_ENEMY := 7 # o Marionetista: raro, aparece no máximo uma vez por mapa
const PUPPETEER_CHANCE := 0.3 # chance de o mapa ter um; vira uma sala de duelo, da quarta fileira em diante
const GENERIC_TIER_ROWS := 3 # a cada tantas fileiras o Estranho fica um nível mais forte


# Cada sala: id, row, col, kind, enemy (índice em RunState.ENEMIES), voice (1 a 5) e next (ids).
static func generate(seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var nodes: Array = []
	var by_cell := {}
	var edges := {} # Vector3i(fileira, coluna de cima, coluna de baixo)

	var starts: Array = []
	while starts.size() < PATHS:
		var col := rng.randi_range(0, COLS - 1)
		if not starts.has(col):
			starts.append(col)

	for start in starts:
		var col: int = start
		for row in ROWS:
			var node := _node_at(nodes, by_cell, row, col)
			if row == ROWS - 1:
				break
			var options: Array = []
			for step in [-1, 0, 1]:
				var next_col: int = col + step
				if next_col < 0 or next_col >= COLS:
					continue
				# Duas ligações em X não podem existir.
				if step != 0 and edges.has(Vector3i(row, next_col, col)):
					continue
				options.append(next_col)
			var chosen: int = options[rng.randi_range(0, options.size() - 1)]
			edges[Vector3i(row, col, chosen)] = true
			var below := _node_at(nodes, by_cell, row + 1, chosen)
			if not node["next"].has(below["id"]):
				node["next"].append(below["id"])
			col = chosen

	rng.randi() # mantém os mapas das runs já gravadas
	var boss := {"id": nodes.size(), "row": ROWS, "col": COLS / 2, "kind": Kind.BOSS, "enemy": 4, "next": []}
	nodes.append(boss)
	for node in nodes:
		if node["row"] == ROWS - 1:
			node["next"].append(boss["id"])
		if node["kind"] != Kind.BOSS:
			_decide(node, rng)
	_ensure_shop(nodes, rng)
	_place_treasures(nodes, seed_value)
	_place_generics(nodes, seed_value)
	_place_puppeteer(nodes, seed_value)
	return nodes


# Os combates comuns têm, na maioria, um Estranho no lugar do rival com nome. Sorteio à parte, para o resto do mapa ficar como estava.
# `tier` diz o quanto o baralho dele fica mais forte, conforme a fileira (ver RunState.empowered).
static func _place_generics(nodes: Array, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 31337
	for node in nodes:
		if node["kind"] != Kind.FIGHT or node["enemy"] == RARE_ENEMY:
			continue
		if rng.randf() < GENERIC_CHANCE:
			node["enemy"] = GENERIC_ENEMY
			node["tier"] = int(node["row"]) / GENERIC_TIER_ROWS


# O Marionetista toma o lugar de um duelo difícil ou de um rival com nome. Sorteio à parte, para o resto do mapa ficar como estava.
static func _place_puppeteer(nodes: Array, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 51407
	if rng.randf() >= PUPPETEER_CHANCE:
		return
	var candidates: Array = nodes.filter(func(n: Dictionary) -> bool:
		return n["row"] >= 3 and (n["kind"] == Kind.HARD or n["kind"] == Kind.FIGHT) and n["enemy"] != RARE_ENEMY and n["enemy"] != GENERIC_ENEMY and n["kind"] != Kind.BOSS)
	if candidates.is_empty():
		return
	candidates[rng.randi_range(0, candidates.size() - 1)]["enemy"] = PUPPETEER_ENEMY


# Algumas salas viram tesouro. Sorteio à parte, para o resto do mapa ficar como estava.
static func _place_treasures(nodes: Array, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 9157
	var candidates: Array = nodes.filter(func(n: Dictionary) -> bool:
		return n["row"] >= 1 and n["row"] < ROWS - 1 and (n["kind"] == Kind.FIGHT or n["kind"] == Kind.MEMORY))
	for i in mini(TREASURES, candidates.size()):
		var pick := rng.randi_range(0, candidates.size() - 1)
		candidates[pick]["kind"] = Kind.TREASURE
		candidates.remove_at(pick)


# Todo mapa tem ao menos um mercador, no meio do caminho.
static func _ensure_shop(nodes: Array, rng: RandomNumberGenerator) -> void:
	for node in nodes:
		if node["kind"] == Kind.SHOP:
			return
	var middle: Array = nodes.filter(func(n: Dictionary) -> bool: return (n["row"] == 2 or n["row"] == 3) and n["kind"] != Kind.HARD)
	if middle.is_empty():
		middle = nodes.filter(func(n: Dictionary) -> bool: return n["row"] >= 1 and n["row"] < ROWS and n["kind"] != Kind.HARD)
	var pick: Dictionary = middle[rng.randi_range(0, middle.size() - 1)]
	pick["kind"] = Kind.SHOP


static func _node_at(nodes: Array, by_cell: Dictionary, row: int, col: int) -> Dictionary:
	var cell := Vector2i(row, col)
	if not by_cell.has(cell):
		by_cell[cell] = nodes.size()
		nodes.append({"id": nodes.size(), "row": row, "col": col, "kind": Kind.FIGHT, "enemy": 0, "next": []})
	return nodes[by_cell[cell]]


static func _decide(node: Dictionary, rng: RandomNumberGenerator) -> void:
	var row: int = node["row"]
	var roll := rng.randf()
	if row == ROWS - 1:
		node["kind"] = Kind.MEMORY # descanso antes do chefe
	elif row == 0:
		node["kind"] = Kind.FIGHT
	elif row >= 2 and roll < 0.22:
		node["kind"] = Kind.HARD
	elif row >= 1 and roll >= 0.9:
		node["kind"] = Kind.SHOP
	elif roll < 0.5:
		node["kind"] = Kind.MEMORY
	else:
		node["kind"] = Kind.FIGHT
	var pool: Array = [0, 0, 1] if row <= 1 else ([1, 2, 3] if row <= 3 else [2, 3, 3])
	if node["kind"] == Kind.HARD:
		pool = [2, 3]
	node["enemy"] = pool[rng.randi_range(0, pool.size() - 1)]
	if row >= 2 and rng.randf() < RARE_CHANCE and node["kind"] != Kind.MEMORY and node["kind"] != Kind.SHOP:
		node["enemy"] = RARE_ENEMY # a Mercenária: rara, só do meio do mapa em diante
	rng.randi() # idem
