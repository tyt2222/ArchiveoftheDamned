class_name Collection
extends RefCounted

# Quais cartas o jogador já viu, em qualquer run. É o que preenche o livro.
const CARDS_DIR := "res://data/cards/"

static var path := "user://colecao.cfg"
static var _seen := {}
static var _loaded_from := ""


static func see(id: StringName) -> void:
	if String(id).ends_with("_ouro"): # estátua: é a mesma carta, dourada
		return
	_load()
	if _seen.has(String(id)):
		return
	_seen[String(id)] = true
	var file := ConfigFile.new()
	file.set_value("colecao", "vistas", PackedStringArray(_seen.keys()))
	file.save(path)


static func has(id: StringName) -> bool:
	_load()
	return _seen.has(String(id))


# Todas as cartas do jogo: lembranças, depois terrenos, e o Husk no fim.
static func all_cards() -> Array:
	var cards: Array = []
	for file in DirAccess.get_files_at(CARDS_DIR):
		var name := file.trim_suffix(".remap") # no jogo exportado os arquivos ganham esse final
		if name.ends_with(".tres"):
			cards.append(load(CARDS_DIR + name))
	var rank := func(card: CardData) -> int: return 2 if card.is_gap else (1 if card.is_special() else 0)
	cards.sort_custom(func(a: CardData, b: CardData) -> bool:
		return rank.call(a) < rank.call(b) if rank.call(a) != rank.call(b) else String(a.id) < String(b.id))
	return cards


static func _load() -> void:
	if _loaded_from == path:
		return
	_loaded_from = path
	_seen = {}
	var file := ConfigFile.new()
	if file.load(path) == OK:
		for id in file.get_value("colecao", "vistas", PackedStringArray()):
			_seen[id] = true
