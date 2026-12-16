class_name Collection
extends RefCounted

# Quais cartas, relíquias e rivais o jogador já viu, em qualquer run. É o que preenche o livro.
const CARDS_DIR := "res://data/cards/"

static var path := "user://colecao.cfg"
static var _seen := {}
static var _relics := {}
static var _rivals := {} # rival -> quantas anotações da página dele já foram lidas
static var _heard := {} # as falas de história que já aconteceram
static var _inked := {} # as que o jogador já viu se escreverem no livro
static var _loaded_from := ""
static var _asked := {} # arquivos de carta pedidos em segundo plano
static var _kept: Array = [] # as cartas já lidas


static func see(id: StringName) -> void:
	if String(id).ends_with("_ouro"): # estátua: é a mesma carta, dourada
		return
	_load()
	_note(_seen, id)


static func has(id: StringName) -> bool:
	_load()
	return _seen.has(String(id))


# As relíquias que já foram oferecidas ao jogador.
static func see_relic(id: StringName) -> void:
	_load()
	_note(_relics, id)


static func has_relic(id: StringName) -> bool:
	_load()
	return _relics.has(String(id))


# Os rivais que já sentaram na frente do jogador.
static func see_rival(id: String) -> void:
	_load()
	if not _rivals.has(id):
		read(id, 0)


static func has_rival(id: String) -> bool:
	_load()
	return _rivals.has(id)


static func read_of(id: String) -> int:
	_load()
	return _rivals.get(id, 0)


static func read(id: String, notes: int) -> void:
	_load()
	_rivals[id] = notes
	_save()


static func hear(line: String) -> void:
	_load()
	_note(_heard, line)


static func has_heard(line: String) -> bool:
	_load()
	return _heard.has(line)


static func ink(line: String) -> void:
	_load()
	_note(_inked, line)


static func has_ink(line: String) -> bool:
	_load()
	return _inked.has(line)


static func _note(list: Dictionary, id: StringName) -> void:
	if list.has(String(id)):
		return
	list[String(id)] = true
	_save()


static func _save() -> void:
	var file := ConfigFile.new()
	file.set_value("colecao", "vistas", PackedStringArray(_seen.keys()))
	file.set_value("colecao", "reliquias", PackedStringArray(_relics.keys()))
	file.set_value("colecao", "rivais", _rivals)
	file.set_value("colecao", "falas", PackedStringArray(_heard.keys()))
	file.set_value("colecao", "escritas", PackedStringArray(_inked.keys()))
	file.save(path)


# Começa a ler as cartas do disco em segundo plano, para o livro abrir sem travar.
static func warm() -> void:
	if not _kept.is_empty() or not _asked.is_empty():
		return
	for path_ in _card_files():
		if ResourceLoader.load_threaded_request(path_) == OK:
			_asked[path_] = true


static func _card_files() -> Array:
	var files: Array = []
	for file in DirAccess.get_files_at(CARDS_DIR):
		var name := file.trim_suffix(".remap") # no jogo exportado os arquivos ganham esse final
		if name.ends_with(".tres"):
			files.append(CARDS_DIR + name)
	return files


# Todas as cartas do jogo: lembranças, depois terrenos, e o Husk no fim.
static func all_cards() -> Array:
	if _kept.is_empty():
		for file: String in _card_files():
			_kept.append(ResourceLoader.load_threaded_get(file) if _asked.has(file) else load(file))
		_asked = {}
	var cards := _kept.duplicate()
	var rank := func(card: CardData) -> int: return 2 if card.is_gap else (1 if card.is_special() else 0)
	cards.sort_custom(func(a: CardData, b: CardData) -> bool:
		return rank.call(a) < rank.call(b) if rank.call(a) != rank.call(b) else String(a.id) < String(b.id))
	return cards


static func _load() -> void:
	if _loaded_from == path:
		return
	_loaded_from = path
	_seen = {}
	_relics = {}
	_rivals = {}
	_heard = {}
	_inked = {}
	var file := ConfigFile.new()
	if file.load(path) == OK:
		for id in file.get_value("colecao", "vistas", PackedStringArray()):
			_seen[id] = true
		for id in file.get_value("colecao", "reliquias", PackedStringArray()):
			_relics[id] = true
		_rivals = file.get_value("colecao", "rivais", {})
		for line in file.get_value("colecao", "falas", PackedStringArray()):
			_heard[line] = true
		for line in file.get_value("colecao", "escritas", PackedStringArray()):
			_inked[line] = true
