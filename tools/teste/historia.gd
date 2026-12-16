extends SceneTree

# A história nos duelos e no livro, em arquivos à parte: não mexe no progresso de verdade.
# Rodar: godot --path magnum_opus -s res://tools/teste/historia.gd
# 1 a 6: duelo contra um rival especial, quase ferido: um golpe basta para ele contar o que sabe (nesta ordem: Gatuno,
# Desenterrado, Faminto, Marionetista, Menino, Nobre). L: o menu, para ler o livro. N: o menu de quem
# nunca jogou, ainda sem livro. V: o menu de quem acabou de voltar do tutorial. F5: esquece tudo e recomeça o duelo.
const WHO := ["gatuno", "desenterrado", "faminto", "marionetista", "menino", "nobre"]
const LEVEL := [2, 4, 5, 6, 7, 8] # com que nível aberto cada um fala
const KEYS := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_L, KEY_N, KEY_V, KEY_F5]
const BOOK := "user://teste_historia_livro.cfg"

var _held := {}
var _who := 0


func _initialize() -> void:
	if "novo" in OS.get_cmdline_user_args(): # começa pelo menu de quem nunca jogou
		_menu.call_deferred(false)
	else:
		_start.call_deferred(0)


func _start(who: int) -> void:
	await launch(who)


func launch(who: int) -> void:
	_who = who
	var run := _prepare()
	_forget()
	load("res://scripts/run/ash_bank.gd").open_level(LEVEL[who])
	run.new_run(5)
	run.enter(run.available()[0])
	for i in run.ENEMIES.size():
		if String(run.ENEMIES[i]).get_file() == WHO[who] + ".tres":
			run.map[run.node]["enemy"] = i
	run.known_rules = [String(run.current_enemy().rule)]
	change_scene_to_file(load("res://scripts/table/table_stage.gd").route("res://scenes/battle/battle.tscn"))
	await create_timer(1.0).timeout
	var duel := find_duel()
	duel.battle.life[1] = 3 * duel.battle.resist[1] + 1
	duel._refresh()


# O menu com tudo esquecido. `back`: já voltou do tutorial, e o livro chega.
func _menu(back: bool) -> void:
	var run := _prepare()
	_forget()
	if back:
		run.start_run(1)
	else:
		run.active = false
		if run.has_save():
			DirAccess.remove_absolute(run.save_path)
	change_scene_to_file("res://scenes/menu/menu.tscn")


func _prepare() -> Node:
	var run: Node = root.get_node("RunState")
	run.save_path = "user://teste_historia.save"
	load("res://scripts/run/ash_bank.gd").path = "user://teste_historia_cinzas.cfg"
	load("res://scripts/run/collection.gd").path = BOOK
	load("res://scenes/battle/ui/first_time.gd").path = "user://teste_dicas.cfg"
	return run


func _forget() -> void:
	for script: String in ["collection", "ash_bank"]:
		var store = load("res://scripts/run/%s.gd" % script)
		if FileAccess.file_exists(store.path):
			DirAccess.remove_absolute(store.path)
		store._loaded_from = ""


func find_duel(node: Node = root) -> Node:
	if node.get_script() != null and node.get_script().resource_path.ends_with("battle/battle.gd"):
		return node
	for child in node.get_children():
		var found := find_duel(child)
		if found != null:
			return found
	return null


func _process(_delta: float) -> bool:
	for key: Key in KEYS:
		var down := Input.is_physical_key_pressed(key)
		if down and not _held.get(key, false):
			if key == KEY_L:
				paused = false
				change_scene_to_file("res://scenes/menu/menu.tscn")
			elif key == KEY_N or key == KEY_V:
				paused = false
				_menu(key == KEY_V)
			else:
				paused = false
				_start(_who if key == KEY_F5 else KEYS.find(key))
		_held[key] = down
	return false
