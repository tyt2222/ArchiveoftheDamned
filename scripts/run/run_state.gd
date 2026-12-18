extends Node

# Autoload: o que persiste entre os duelos de uma run.
const STARTING_FRAGMENTS := 3
const SHOP_SLOTS := 3
const REWARDS := ["wick", "rust", "slump", "maw", "creak", "lurk", "shriek", "drip",
		"knot", "chime", "gnash", "moth", "wail", "dusk",
		"pebble", "clam", "fang", "bellow", "oaf", "loom", "mope",
		"thorn", "murmur", "jolt", "gloom", "pry", "quake", "spite", "tether", "rascunho", "pregos"]
# Cartas exclusivas de cada rival: só entram nas recompensas e no mercador depois de o jogador vencê-lo uma vez.
const UNLOCKS := {
	"menino": ["caixa", "piao", "bola", "soldadinho", "pipa", "bonecapano"],
	"gatuno": ["gazua", "maoleve", "sombra", "bolso", "ratoeira", "gato"],
	"faminto": ["fartura", "banquete", "osso", "dentada", "barriga", "sobra"],
	"desenterrado": ["cova", "raiz", "lapide", "pa", "muralha", "coveiro"],
	"nobre": ["subdito", "herdeiro", "estatua", "cetro", "brinde", "armadura"],
	"marionetista": ["carretel", "cordel", "ventriloquo"],
}
# Terrenos só se acham nos baús do tesouro e no mercador.
const TERRAINS := ["fogueira", "porao", "jardim", "goteira"]
const CARDS_DIR := "res://data/cards/"
# O que cada pedra soma à carta: [ataque, vida, custo].
const GEM_BUFFS := {
	&"rubi": [1, 2, 0], &"safira": [0, 4, 0], &"esmeralda": [0, 2, -1],
	&"ametista": [1, 3, 0], &"topazio": [3, 1, 0], &"diamante": [2, 3, 0],
}
const GEM_TEXTS := {
	&"rubi": "Rubi: +1 de ataque e +2 de vida",
	&"safira": "Safira: +4 de vida",
	&"esmeralda": "Esmeralda: custa 1 vela a menos e +2 de vida",
	&"ametista": "Ametista: +1 de ataque e +3 de vida",
	&"topazio": "Topázio: +3 de ataque e +1 de vida",
	&"diamante": "Diamante: +2 de ataque e +3 de vida",
}
const ENDLESS_FRAGMENTS := 6 # o que se ganha ao descer mais uma volta
const SAVE_FILE := "user://run.save"
const OLD_NAMES := ["Archive of the Damned", "The Archive"] # como o jogo se chamava
# O que vai para o arquivo além do baralho.
const QUILL_SPOT := Vector2(1040, 150) # onde a carta do Quill fica no duelo, acima da sua mão
const SAVED := ["active", "map_seed", "node", "cleared", "fragments", "defeated", "sold", "quill", "quill_torn", "quill_pos", "quill_turn", "candle_spots", "known_rules", "gems", "gem_spots", "loop", "trail", "relics", "difficulty", "ashes"]
const RELIC_DROP := 1.0 / 3.0 # chance de um combate difícil render uma relíquia
const ASHES := {MapGen.Kind.FIGHT: 3, MapGen.Kind.HARD: 6, MapGen.Kind.BOSS: 15} # quantas Cinzas vale cada duelo vencido, no nível 1
const CHEST_RELIC := 0.4 # chance de um baú trazer uma relíquia
const KEY_FRAGMENTS := 2 # o que a Corrente com chave acha a mais em cada baú
# Ele acorda com 5 lembranças, duas cópias de cada, e só 10 buracos: menos Husks a cada compra.
const STARTER := {
	"rust": 2, "wick": 2, "slump": 2,
	"maw": 2, "creak": 2, "husk": 10,
}
const ENEMIES := [
	"res://data/enemies/menino.tres",
	"res://data/enemies/gatuno.tres",
	"res://data/enemies/faminto.tres",
	"res://data/enemies/desenterrado.tres",
	"res://data/enemies/nobre.tres",
	"res://data/enemies/generico.tres",
	"res://data/enemies/marionetista.tres",
]

var deck: Array = []
var map: Array = []
var map_seed := 0
var node := -1 # sala em jogo
var cleared := -1: # última sala vencida; -1 é o começo
	set(value):
		cleared = value
		if value < 0:
			trail = []
		elif not trail.has(value):
			trail.append(value)
var trail: Array = [] # as salas vencidas, em ordem: o caminho feito no mapa
var fragments := 0 # a moeda: cacos de lembrança que caem dos rivais
var defeated := 0 # rivais vencidos nesta run
var loop := 0 # voltas do modo infinito; 0 é a descida normal
var sold: Dictionary = {} # sala do mercador -> ids já comprados
# A carta do Quill: toda run começa com ela; rasgada, só volta na próxima.
var quill := false
var quill_torn := false
var quill_pos := QUILL_SPOT
var quill_turn := -0.12
var candle_spots: Array = [] # onde o jogador deixou as velas; vazio = lugar de origem
var known_rules: Array = [] # habilidades de rival já vistas; vale para as próximas runs
var gems: Array = [] # pedras ganhas nesta run
var gem_spots: Dictionary = {} # número da pedra -> onde o jogador a deixou
var relics: Array = [] # relíquias em uso, no máximo Relics.MAX
var difficulty := 1 # o nível desta run; ver Difficulty
var ashes := 0 # as Cinzas ganhas nesta run; elas já estão guardadas em AshBank
var active := false # há um caminho em andamento (vira falso ao vencer o último rival)
var save_path := SAVE_FILE


func _ready() -> void:
	_bring_old_files()
	if not load_run():
		new_run()


# O Godot guarda o progresso numa pasta com o nome do jogo. Na primeira vez com o nome novo, traz o que ficou na antiga.
func _bring_old_files() -> void:
	if FileAccess.file_exists("user://ajustes.cfg") or FileAccess.file_exists(SAVE_FILE):
		return
	for old_name: String in OLD_NAMES:
		var old := OS.get_user_data_dir().get_base_dir().path_join(old_name)
		if not DirAccess.dir_exists_absolute(old):
			continue
		for file: String in ["ajustes.cfg", "colecao.cfg", "conquistas.cfg", "dicas.cfg", "run.save"]:
			if FileAccess.file_exists(old.path_join(file)):
				DirAccess.copy_absolute(old.path_join(file), "user://".path_join(file))
		return


func new_run(seed_value := -1) -> void:
	map_seed = seed_value if seed_value >= 0 else randi() % 100000000
	map = MapGen.generate(map_seed)
	node = -1
	cleared = -1
	fragments = (0 if difficulty >= Difficulty.POOR else STARTING_FRAGMENTS) + AshBank.level(&"bolso")
	ashes = 0
	defeated = 0
	loop = 0
	sold = {}
	# A mesa volta arrumada: cada objeto no lugar de origem.
	candle_spots = []
	gems = []
	gem_spots = {}
	relics = []
	quill = difficulty < Difficulty.NO_QUILL
	quill_torn = false
	quill_pos = QUILL_SPOT
	quill_turn = -0.12
	active = true
	deck = []
	for card_id in STARTER:
		for i in STARTER[card_id]:
			deck.append(load(CARDS_DIR + card_id + ".tres"))
	if difficulty >= Difficulty.HUSKS:
		for i in Difficulty.EXTRA_HUSKS:
			deck.append(load(CARDS_DIR + "husk.tres"))
	_take_belongings()


# O que as melhorias da loja do menu põem na mesa logo no começo.
func _take_belongings() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = map_seed + 4421
	var pool := reward_pool()
	for i in AshBank.level(&"guardada"):
		var gap := deck.find_custom(func(card: CardData) -> bool: return card.is_gap)
		deck[gap] = load(CARDS_DIR + pool.pop_at(rng.randi_range(0, pool.size() - 1)) + ".tres")
	if AshBank.level(&"heranca") > 0:
		wear(Relics.roll(rng, relics, Relics.ALL.keys().filter(func(id: StringName) -> bool: return Relics.tier(id) == 1)))


# Nova run já gravada em disco. Sem dizer o nível, fica o da run anterior.
func start_run(level := difficulty) -> void:
	difficulty = level
	new_run()
	autosave()


# O último rival caiu: não há mais o que continuar.
func finish_run() -> void:
	active = false
	autosave()


# O último rival desta run foi vencido. Devolve o nível de dificuldade que se abriu, ou 0.
func win_run() -> int:
	_bank_ashes()
	finish_run()
	return difficulty + 1 if is_inside_tree() and AshBank.open_level(difficulty + 1) else 0


# Depois do último rival: um mapa novo, o mesmo baralho e rivais mais fortes.
func enter_endless() -> void:
	loop += 1
	map_seed = randi() % 100000000
	map = MapGen.generate(map_seed)
	node = -1
	cleared = -1
	sold = {}
	fragments += ENDLESS_FRAGMENTS
	active = true
	autosave()


# As cartas do rival nesta volta: cada nível dá +1 de vida e +1 de ataque a cada dois. O nível é a volta do modo infinito
# mais o `tier` da sala (os Estranhos ficam mais fortes mais fundo no mapa).
func empowered(cards: Array) -> Array:
	var level := loop + int(room().get("tier", 0))
	var kind: int = room().get("kind", -1)
	var tough_stranger: bool = difficulty >= Difficulty.STRANGERS and kind == MapGen.Kind.FIGHT and current_enemy().generic
	if tough_stranger or (difficulty >= Difficulty.HARD and kind == MapGen.Kind.HARD):
		cards = half_tougher(cards)
	if level <= 0:
		return cards
	return cards.map(func(card: CardData) -> CardData: return _stronger(card, level))


# Uma carta em cada Difficulty.TOUGH_EVERY com +1 de vida. Com uma sim, outra não, o nível 2 já ficava duro demais (tests/sim_balance.gd -- niveis).
func half_tougher(cards: Array) -> Array:
	var out := cards.duplicate()
	for i in range(0, out.size(), Difficulty.TOUGH_EVERY):
		out[i] = _tougher(out[i])
	return out


# +1 de vida, sem mexer no ataque.
func _tougher(card: CardData) -> CardData:
	if card.is_gap or card.is_special():
		return card
	var out: CardData = card.duplicate()
	out.hp += 1
	if card.evolves_to != null:
		out.evolves_to = _tougher(card.evolves_to)
	return out


func _stronger(card: CardData, level: int) -> CardData:
	if card.is_gap or card.is_special():
		return card
	var out: CardData = card.duplicate()
	out.hp += level
	if card.atk > 0:
		out.atk += (level + 1) / 2
	if card.evolves_to != null:
		out.evolves_to = _stronger(card.evolves_to, level)
	return out


# ---- pedras ----


# Só lembranças aceitam pedra, e uma só.
static func can_set_gem(card: CardData) -> bool:
	return not card.is_gap and not card.is_special() and card.gem == &""


# A cópia da carta com a pedra cravada; a forma evoluída herda a pedra.
static func with_gem(card: CardData, gem: StringName) -> CardData:
	var buff: Array = GEM_BUFFS[gem]
	var out: CardData = card.duplicate()
	out.gem = gem
	out.atk = maxi(card.atk + buff[0], 0)
	out.hp = maxi(card.hp + buff[1], 1)
	out.cost = maxi(card.cost + buff[2], 0)
	if card.evolves_to != null:
		out.evolves_to = with_gem(card.evolves_to, gem)
	return out


# Crava uma pedra do jogador numa carta do baralho. Não tem volta.
func set_gem(index: int, gem: StringName) -> bool:
	if not gems.has(String(gem)) or not can_set_gem(deck[index]):
		return false
	deck[index] = with_gem(deck[index], gem)
	gems.erase(String(gem))
	gem_spots = {} # os lugares na mesa eram por ordem das pedras
	autosave()
	return true


# ---- salvamento ----


func has_save() -> bool:
	return FileAccess.file_exists(save_path)


func has_run() -> bool:
	return has_save() and active


# Fora da árvore (nos testes) nada é gravado, para não tocar no save do jogador.
# No tutorial também não: o save é o que diz que ele já foi jogado, e quem sai no meio tem de jogá-lo de novo.
func autosave() -> void:
	if is_inside_tree() and not _in_tutorial():
		save_run()


func _in_tutorial() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.scene_file_path.contains("tutorial")


func save_run() -> void:
	var file := ConfigFile.new()
	var ids := PackedStringArray()
	for card in deck:
		ids.append(String(card.id) if card.gem == &"" else "%s+%s" % [card.id, card.gem])
	file.set_value("run", "deck", ids)
	for key in SAVED:
		file.set_value("run", key, get(key))
	file.save(save_path)


func load_run() -> bool:
	var file := ConfigFile.new()
	if file.load(save_path) != OK:
		return false
	var cards: Array = []
	for card_id in file.get_value("run", "deck", PackedStringArray()):
		var parts: PackedStringArray = card_id.split("+") # "carta" ou "carta+pedra"
		var path: String = CARDS_DIR + parts[0] + ".tres"
		if ResourceLoader.exists(path):
			var card: CardData = load(path)
			if parts.size() > 1 and GEM_BUFFS.has(StringName(parts[1])):
				card = with_gem(card, StringName(parts[1]))
			cards.append(card)
	if cards.is_empty():
		return false
	deck = cards
	trail = []
	for key in SAVED:
		set(key, file.get_value("run", key, get(key)))
	relics = relics.map(func(id: Variant) -> StringName: return StringName(id)).filter(func(id: StringName) -> bool: return Relics.ALL.has(id))
	map = MapGen.generate(map_seed)
	_complete_trail()
	return true


# Runs gravadas antes de o caminho ser guardado: refaz um que leve até a última sala vencida.
func _complete_trail() -> void:
	if cleared < 0 or cleared >= map.size() or trail.size() > int(map[cleared]["row"]):
		return
	trail = [cleared]
	while int(map[trail[0]]["row"]) > 0:
		var before: Array = map.filter(func(past: Dictionary) -> bool: return past["next"].has(trail[0]))
		trail.push_front(before[0]["id"])


# Resumo para o menu e para as fichas de fim de duelo.
func summary() -> Dictionary:
	var memories := 0
	for card in deck:
		if not card.is_gap:
			memories += 1
	var rooms := 0 if cleared < 0 or cleared >= map.size() else int(map[cleared]["row"]) + 1
	return {"rooms": rooms, "total": MapGen.ROWS + 1, "defeated": defeated, "memories": memories, "fragments": fragments}


# Salas que o jogador pode escolher agora.
func available() -> Array:
	var ids: Array = []
	if cleared == -1:
		for room in map:
			if room["row"] == 0:
				ids.append(room["id"])
	else:
		ids = map[cleared]["next"].duplicate()
	return ids


func enter(id: int) -> void:
	node = id


func room() -> Dictionary:
	return map[node] if node >= 0 and node < map.size() else {}


func current_enemy() -> EnemyData:
	return load(ENEMIES[room().get("enemy", 0)])


# O jogador já viu este rival usar a habilidade? Sem habilidade, não há o que esconder.
func knows(enemy: EnemyData) -> bool:
	if enemy.generic:
		return false
	return enemy.rule == &"" or known_rules.has(String(enemy.rule))


func learn(enemy: EnemyData) -> void:
	if enemy.generic:
		return
	if not knows(enemy):
		known_rules.append(String(enemy.rule))
		autosave()


func is_boss_fight() -> bool:
	return room().get("kind", -1) == MapGen.Kind.BOSS


# As lembranças que podem aparecer: as comuns e as dos rivais já vencidos.
func reward_pool() -> Array:
	var pool := REWARDS.duplicate()
	var tree := Engine.get_main_loop() as SceneTree
	var records: Node = tree.root.get_node_or_null("Achievements") if tree != null and tree.root != null else null
	for rival in UNLOCKS:
		if records != null and records.defeated("res://data/enemies/%s.tres" % rival):
			pool.append_array(UNLOCKS[rival])
	return pool


# Três lembranças diferentes para o jogador escolher uma.
func reward_choices() -> Array:
	var pool := reward_pool()
	pool.shuffle()
	var choices: Array = []
	for card_id in pool.slice(0, 3):
		choices.append(load(CARDS_DIR + card_id + ".tres"))
	return choices


# A lembrança recuperada ocupa o lugar de um Husk; a sala fica vencida.
func take_reward(reward: CardData) -> void:
	for i in deck.size():
		if deck[i].is_gap:
			deck[i] = reward
			break
	_bank_ashes()
	cleared = node
	autosave()


# ---- tesouro ----


# O que há no baú desta sala; sempre o mesmo para a mesma sala e semente.
func treasure_reward() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = map_seed + node * 977 + 13
	var roll := rng.randf()
	var odds := CHEST_RELIC + 0.1 * AshBank.level(&"faro")
	# O resto dos achados se aperta no que sobra; sem Faro, a conta não muda.
	roll = roll / odds * CHEST_RELIC if roll < odds else remap(roll, odds, 1.0, CHEST_RELIC, 1.0)
	if roll < CHEST_RELIC:
		var relic := Relics.roll(rng, relics)
		if relic != &"":
			return {"kind": &"relic", "relic": relic}
	if roll < 0.6:
		return {"kind": &"fragments", "amount": rng.randi_range(4, 7)}
	if roll < 0.8:
		var kinds := GEM_BUFFS.keys()
		return {"kind": &"gem", "gem": kinds[rng.randi_range(0, kinds.size() - 1)]}
	if not has_gap(): # sem lugar no baralho, a lembrança não cabe
		return {"kind": &"fragments", "amount": rng.randi_range(4, 7)}
	return {"kind": &"card", "card": load(CARDS_DIR + TERRAINS[rng.randi_range(0, TERRAINS.size() - 1)] + ".tres")}


# Quem pega o que veio no baú; a sala fica vencida.
func take_treasure(reward: Dictionary) -> void:
	fragments += chest_bonus()
	match reward["kind"]:
		&"fragments":
			fragments += reward["amount"]
		&"gem":
			gems.append(String(reward["gem"]))
		&"relic":
			wear(reward["relic"], reward.get("out", &""))
		&"card":
			take_reward(reward["card"])
	cleared = node
	autosave()


# A lembrança fica no baú.
func skip_treasure() -> void:
	fragments += chest_bonus()
	cleared = node
	autosave()


func chest_bonus() -> int:
	return KEY_FRAGMENTS if relics.has(&"corrente_chave") else 0


# ---- relíquias ----


# A relíquia que o rival desta sala entrega ao ser vencido, ou vazio. Só em combate difícil, e sempre a mesma para a mesma semente.
func relic_drop() -> StringName:
	if room().get("kind", -1) != MapGen.Kind.HARD or current_enemy().other_hand != null:
		return &""
	var rng := RandomNumberGenerator.new()
	rng.seed = map_seed + node * 613 + 71
	return Relics.roll(rng, relics) if rng.randf() < RELIC_DROP else &""


# Põe a relíquia na mão. `out` é a que sai para dar lugar; a nova fica no lugar dela.
func wear(id: StringName, out := &"") -> void:
	if relics.has(id):
		return
	var place := relics.find(out)
	if place >= 0:
		relics[place] = id
	elif Relics.swaps(id, relics).is_empty():
		relics.append(id)


# ---- fragmentos e mercador ----


# O que um rival derrubado deixa cair.
func fragment_reward() -> int:
	var extra := 1 if relics.has(&"sinete_fechadura") else 0
	match room().get("kind", -1):
		MapGen.Kind.FIGHT:
			return 2 + extra
		MapGen.Kind.HARD:
			return 4 + extra
	return 0


# As Cinzas que o rival desta sala deixa, conforme o nível.
func ash_reward() -> int:
	return Difficulty.ashes(ASHES.get(room().get("kind", -1), 0), difficulty)


# Guarda as Cinzas da sala vencida. Só quando ela fica vencida de vez: refazer o duelo não paga de novo.
func _bank_ashes() -> void:
	ashes += ash_reward()
	if is_inside_tree() and ash_reward() > 0:
		AshBank.earn(ash_reward())


func add_fragments(amount: int) -> void:
	fragments += amount


# Quanto uma lembrança pesa na balança: as mais fortes e caras pesam mais.
static func price_of(card: CardData) -> int:
	if card.is_special():
		return 2
	return clampi(card.cost + int(round((card.atk + card.hp) / 3.0)), 1, 5)


# O que o mercador desta sala tem; sempre o mesmo para a mesma sala e semente.
func shop_offers() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = map_seed + node * 131
	var pool := reward_pool()
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap = pool[i]
		pool[i] = pool[j]
		pool[j] = swap
	# Duas lembranças e, na última prateleira, um terreno.
	var picks: Array = pool.slice(0, SHOP_SLOTS - 1)
	picks.append(TERRAINS[rng.randi_range(0, TERRAINS.size() - 1)])
	var change := (1 if difficulty >= Difficulty.POOR else 0) - AshBank.level(&"fregues")
	var offers: Array = []
	for card_id in picks:
		if not sold.get(node, []).has(card_id):
			var card: CardData = load(CARDS_DIR + card_id + ".tres")
			offers.append({"card": card, "price": maxi(price_of(card) + change, 1)})
	return offers


func has_gap() -> bool:
	for card in deck:
		if card.is_gap:
			return true
	return false


# A troca feita: o jogador paga e a lembrança toma o lugar de um Husk.
func buy(card: CardData, price: int) -> bool:
	if price > fragments or not has_gap():
		return false
	fragments -= price
	for i in deck.size():
		if deck[i].is_gap:
			deck[i] = card
			break
	if not sold.has(node):
		sold[node] = []
	sold[node].append(card.id)
	autosave()
	return true


# Sair da loja deixa a sala vencida.
func leave_shop() -> void:
	cleared = node
	autosave()
