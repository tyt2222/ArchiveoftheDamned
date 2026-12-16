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

static var path := "user://cinzas.cfg"
static var _loaded_from := ""
static var _held := 0
static var _bought := {} # melhoria -> nível
static var _top := 1
static var _shown := 1 # até que nível o jogador já viu a carta se virar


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


# O nível que se abriu desde a última visita às cartas, ou 0. Só avisa uma vez.
static func fresh_level() -> int:
	_load()
	if _shown >= _top:
		return 0
	_shown = _top
	_save()
	return _top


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
	_shown = file.get_value("cinzas", "nivel_visto", 1)


static func _save() -> void:
	var file := ConfigFile.new()
	file.set_value("cinzas", "guardadas", _held)
	file.set_value("cinzas", "melhorias", _bought)
	file.set_value("cinzas", "nivel", _top)
	file.set_value("cinzas", "nivel_visto", _shown)
	file.save(path)
