extends SceneTree

# Testa as relíquias. F5 recomeça a cena atual.
# 1: duelo difícil em que o rival entrega uma. 2: baú com uma. 3: mapa.
# R sorteia outras três para a sua mão. N esvazia a mão. D tira um dedo do rival e S um seu.
# Rodar: godot --path magnum_opus -s res://tools/teste/reliquias.gd [-- relíquias separadas por espaço]
# Usa save, conquistas, coleção e dicas à parte: não mexe no progresso de verdade.
const SCENES := {KEY_1: "duelo", KEY_2: "bau", KEY_3: "mapa"}

var scene := "duelo"
var worn: Array = [&"sinete_olho", &"anel_cobre_torcido", &"atadura_sangue"]
var _held := {}


func _initialize() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		worn = Array(OS.get_cmdline_user_args()).map(func(id: String) -> StringName: return StringName(id))
	_open.call_deferred()


func _open() -> void:
	var run: Node = root.get_node("RunState")
	run.save_path = "user://teste_reliquias.save"
	root.get_node("Achievements").path = "user://teste_conquistas.cfg"
	load("res://scripts/run/collection.gd").path = "user://teste_colecao.cfg"
	load("res://scripts/run/ash_bank.gd").path = "user://teste_cinzas.cfg"
	load("res://scenes/battle/ui/first_time.gd").path = "user://teste_dicas.cfg"
	while not _find(run):
		pass
	if scene == "mapa":
		change_scene_to_file("res://scenes/map/map.tscn")
	elif scene == "bau":
		change_scene_to_file("res://scenes/treasure/treasure.tscn")
	else:
		change_scene_to_file(TableStage.route("res://scenes/battle/battle.tscn"))


# Sorteia uma run até achar uma sala com relíquia.
func _find(run: Node) -> bool:
	run.new_run()
	run.relics = worn.duplicate()
	if scene == "mapa":
		return true
	for room: Dictionary in run.map:
		run.enter(room["id"])
		if scene == "duelo" and run.relic_drop() != &"":
			return true
		if scene == "bau" and room["kind"] == MapGen.Kind.TREASURE and run.treasure_reward()["kind"] == &"relic":
			return true
	return false


func _shuffle() -> void:
	worn = []
	var dice := RandomNumberGenerator.new()
	dice.randomize()
	while worn.size() < Relics.MAX:
		var id := Relics.roll(dice, worn)
		if Relics.swaps(id, worn).is_empty():
			worn.append(id)
	_open.call_deferred()


func _process(_delta: float) -> bool:
	for key: Key in [KEY_F5, KEY_R, KEY_N, KEY_D, KEY_S] + SCENES.keys():
		var down := Input.is_physical_key_pressed(key)
		if down and not _held.get(key, false):
			_press(key)
		_held[key] = down
	return false


func _press(key: Key) -> void:
	if key == KEY_R:
		_shuffle()
	elif key == KEY_N:
		worn = []
		_open.call_deferred()
	elif key == KEY_D or key == KEY_S:
		# Sem citar o tipo BattleScene: um script de abertura é lido antes de o RunState existir.
		var duel = current_scene.duel() if current_scene is TableStage else null
		if duel != null and not duel._busy:
			duel.battle.wound(BattleManager.ENEMY if key == KEY_D else BattleManager.PLAYER, 3)
			duel._refresh()
	else:
		scene = SCENES.get(key, scene)
		_open.call_deferred()
