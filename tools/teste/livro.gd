extends SceneTree

# Abre o menu com o livro já aberto e quase tudo descoberto. F5 recomeça.
# Rodar: godot --path magnum_opus -s res://tools/teste/livro.gd
# Usa arquivos à parte: não mexe no progresso de verdade.
var _held := false


func _initialize() -> void:
	_open.call_deferred()


func _open() -> void:
	root.get_node("RunState").save_path = "user://teste_livro.save"
	load("res://scripts/run/ash_bank.gd").path = "user://teste_cinzas.cfg"
	var collection = load("res://scripts/run/collection.gd")
	collection.path = "user://teste_livro_colecao.cfg"
	change_scene_to_file("res://scenes/menu/menu.tscn")
	await create_timer(0.8).timeout
	var cards: Array = collection.all_cards()
	for i in cards.size():
		if i % 5 != 4:
			collection.see(cards[i].id)
	var relics: Array = load("res://scripts/run/relics.gd").ALL.keys()
	for i in relics.size():
		if i % 4 != 3:
			collection.see_relic(relics[i])
	current_scene._open_book()


func _process(_delta: float) -> bool:
	var down := Input.is_physical_key_pressed(KEY_F5)
	if down and not _held:
		_open.call_deferred()
	_held = down
	return false
