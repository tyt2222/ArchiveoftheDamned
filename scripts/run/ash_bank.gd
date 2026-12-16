class_name AshBank
extends RefCounted

# As Cinzas: a moeda que fica entre uma run e outra, e o que já se comprou com ela na loja do menu.
# Guarda também até que nível de dificuldade o jogador já abriu.

# id -> [nome, o que faz, preço de cada nível]. O efeito de cada uma está em RunState.
const UPGRADES := {
	&"bolso": ["Bolso fundo", "Você começa cada partida com 1 fragmento a mais por nível.", [15, 30, 50]],
	&"guardada": ["Carta guardada", "Você começa cada partida com uma carta sorteada no lugar de um Vazio, uma por nível.", [40, 80]],
	&"fregues": ["Freguês antigo", "Tudo no mercador custa 1 fragmento a menos.", [45]],
	&"faro": ["Faro", "Os baús trazem artefatos mais vezes: 10% por nível.", [30, 60]],
	&"heranca": ["Herança", "Você começa cada partida com um artefato comum sorteado.", [100]],
}
const RELIC_PRICES := [0, 0, 40, 70, 150] # por nível do artefato; os comuns já vêm liberados

static var path := "user://cinzas.cfg"
static var _loaded_from := ""
static var _held := 0
static var _bought := {} # melhoria -> nível
static var _relics := {} # artefatos liberados
static var _top := 1


static func held() -> int:
	_load()
	return _held


static func earn(amount: int) -> void:
	_load()
	_held += amount
	_save()


# ---- melhorias ----


static func level(id: StringName) -> int:
	_load()
	return _bought.get(String(id), 0)


static func most(id: StringName) -> int:
	return (UPGRADES[id][2] as Array).size()


# O preço do próximo nível, ou 0 se já está no último.
static func upgrade_price(id: StringName) -> int:
	return UPGRADES[id][2][level(id)] if level(id) < most(id) else 0


static func buy_upgrade(id: StringName) -> bool:
	if not _pay(upgrade_price(id)):
		return false
	_bought[String(id)] = level(id) + 1
	_save()
	return true


# ---- artefatos ----


static func has_relic(id: StringName) -> bool:
	_load()
	return relic_price(id) == 0 or _relics.has(String(id))


static func relic_price(id: StringName) -> int:
	return RELIC_PRICES[Relics.tier(id)]


static func buy_relic(id: StringName) -> bool:
	if has_relic(id) or not _pay(relic_price(id)):
		return false
	_relics[String(id)] = true
	_save()
	return true


# Os artefatos que podem aparecer nas runs.
static func relic_pool() -> Array:
	return Relics.ALL.keys().filter(has_relic)


# ---- dificuldade ----


static func top_level() -> int:
	_load()
	return _top


# Abre até este nível. Devolve verdadeiro se ainda estava fechado.
static func open_level(number: int) -> bool:
	_load()
	number = mini(number, Difficulty.COUNT)
	if number <= _top:
		return false
	_top = number
	_save()
	return true


# ---- arquivo ----


static func _pay(price: int) -> bool:
	_load()
	if price <= 0 or price > _held:
		return false
	_held -= price
	return true


static func _load() -> void:
	if _loaded_from == path:
		return
	_loaded_from = path
	var file := ConfigFile.new()
	file.load(path) # sem arquivo, fica tudo no começo
	_held = file.get_value("cinzas", "guardadas", 0)
	_bought = file.get_value("cinzas", "melhorias", {})
	_top = clampi(file.get_value("cinzas", "nivel", 1), 1, Difficulty.COUNT)
	_relics = {}
	for id: String in file.get_value("cinzas", "artefatos", PackedStringArray()):
		_relics[id] = true


static func _save() -> void:
	var file := ConfigFile.new()
	file.set_value("cinzas", "guardadas", _held)
	file.set_value("cinzas", "melhorias", _bought)
	file.set_value("cinzas", "nivel", _top)
	file.set_value("cinzas", "artefatos", PackedStringArray(_relics.keys()))
	file.save(path)
