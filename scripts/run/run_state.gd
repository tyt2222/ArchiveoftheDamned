extends Node

# Autoload: o que persiste entre os duelos de uma run.
const STARTING_FRAGMENTS := 3
const SHOP_SLOTS := 3
const REWARDS := ["wick", "rust", "slump", "maw", "creak", "lurk", "shriek", "drip",
		"knot", "chime", "gnash", "moth", "wail", "dusk", "fogueira", "porao", "jardim", "goteira"]
const CARDS_DIR := "res://data/cards/"
const SAVE_FILE := "user://run.save"
# O que vai para o arquivo além do baralho.
const SAVED := ["active", "map_seed", "node", "cleared", "fragments", "defeated", "sold", "quill", "quill_torn", "quill_pos", "quill_turn", "candle_spots", "known_rules", "gems", "gem_spots"]
# Ele acorda quase sem nada: 5 lembranças e 15 buracos.
const STARTER := {
	"rust": 1, "wick": 1, "slump": 1,
	"maw": 1, "creak": 1, "husk": 15,
}
const ENEMIES := [
	"res://data/enemies/menino.tres",
	"res://data/enemies/gatuno.tres",
	"res://data/enemies/faminto.tres",
	"res://data/enemies/desenterrado.tres",
	"res://data/enemies/nobre.tres",
]

var deck: Array = []
var map: Array = []
var map_seed := 0
var node := -1 # sala em jogo
var cleared := -1 # última sala vencida; -1 é o começo
var fragments := 0 # a moeda: cacos de lembrança que caem dos rivais
var defeated := 0 # rivais vencidos nesta run
var sold: Dictionary = {} # sala do mercador -> ids já comprados
# A carta do Quill acompanha o jogador entre duelos e runs; rasgada, nunca volta.
var quill := false
var quill_torn := false
var quill_pos := Vector2(1130, 470)
var quill_turn := -0.12
var candle_spots: Array = [] # onde o jogador deixou as velas; vazio = lugar de origem
var known_rules: Array = [] # habilidades de rival já vistas; vale para as próximas runs
var gems: Array = [] # pedras ganhas; ficam na mesa nas próximas runs
var gem_spots: Dictionary = {} # número da pedra -> onde o jogador a deixou
var active := false # há um caminho em andamento (vira falso ao vencer o último rival)
var save_path := SAVE_FILE


func _ready() -> void:
	if not load_run():
		new_run()


func new_run(seed_value := -1) -> void:
	map_seed = seed_value if seed_value >= 0 else randi() % 100000000
	map = MapGen.generate(map_seed)
	node = -1
	cleared = -1
	fragments = STARTING_FRAGMENTS
	defeated = 0
	sold = {}
	active = true
	deck = []
	for card_id in STARTER:
		for i in STARTER[card_id]:
			deck.append(load(CARDS_DIR + card_id + ".tres"))


# Nova run já gravada em disco.
func start_run() -> void:
	new_run()
	autosave()


# O último rival caiu: não há mais o que continuar.
func finish_run() -> void:
	active = false
	autosave()


# ---- salvamento ----


func has_save() -> bool:
	return FileAccess.file_exists(save_path)


func has_run() -> bool:
	return has_save() and active


# Fora da árvore (nos testes) nada é gravado, para não tocar no save do jogador.
func autosave() -> void:
	if is_inside_tree():
		save_run()


func save_run() -> void:
	var file := ConfigFile.new()
	var ids := PackedStringArray()
	for card in deck:
		ids.append(String(card.id))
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
		var path: String = CARDS_DIR + card_id + ".tres"
		if ResourceLoader.exists(path):
			cards.append(load(path))
	if cards.is_empty():
		return false
	deck = cards
	for key in SAVED:
		set(key, file.get_value("run", key, get(key)))
	map = MapGen.generate(map_seed)
	return true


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
	return enemy.rule == &"" or known_rules.has(String(enemy.rule))


func learn(enemy: EnemyData) -> void:
	if not knows(enemy):
		known_rules.append(String(enemy.rule))
		autosave()


func is_boss_fight() -> bool:
	return room().get("kind", -1) == MapGen.Kind.BOSS


# Três lembranças diferentes para o jogador escolher uma.
func reward_choices() -> Array:
	var pool := REWARDS.duplicate()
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
	cleared = node
	autosave()


# ---- fragmentos e mercador ----


# O que um rival derrubado deixa cair.
func fragment_reward() -> int:
	match room().get("kind", -1):
		MapGen.Kind.FIGHT:
			return 2
		MapGen.Kind.HARD:
			return 4
	return 0


func add_fragments(amount: int) -> void:
	fragments += amount


# Quanto uma lembrança pesa na balança: as mais fortes e caras pesam mais.
static func price_of(card: CardData) -> int:
	if card.is_terrain:
		return 2
	return clampi(card.cost + int(round((card.atk + card.hp) / 3.0)), 1, 5)


# O que o mercador desta sala tem; sempre o mesmo para a mesma sala e semente.
func shop_offers() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = map_seed + node * 131
	var pool := REWARDS.duplicate()
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap = pool[i]
		pool[i] = pool[j]
		pool[j] = swap
	var offers: Array = []
	for card_id in pool.slice(0, SHOP_SLOTS):
		if not sold.get(node, []).has(card_id):
			var card: CardData = load(CARDS_DIR + card_id + ".tres")
			offers.append({"card": card, "price": price_of(card)})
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
