extends SceneTree

# Abre um duelo de teste com a carta Mestre do Jogo (vida infinita, ataca quantas vezes quiser) na sua mão.
# Rodar: godot --path magnum_opus -s res://tools/duelo_teste.gd -- menino
# O rival é o nome do arquivo em data/enemies (menino, gatuno, faminto, desenterrado, nobre, marionetista...).
# Usa um save à parte: não mexe no progresso de verdade.
var frames := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var rival := "menino"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		rival = args[0]
	var run: Node = root.get_node("RunState")
	run.save_path = "user://teste_duelo.save"
	load("res://scripts/run/ash_bank.gd").path = "user://teste_cinzas.cfg"
	run.new_run(3)
	run.enter(run.available()[0])
	for i in run.ENEMIES.size():
		if (run.ENEMIES[i] as String).get_file().get_basename() == rival:
			run.map[run.node]["enemy"] = i
	change_scene_to_file(TableStage.route("res://scenes/battle/battle.tscn"))


func _process(_delta: float) -> bool:
	frames += 1
	if frames == 300:
		_give.call_deferred()
	return false


func _give() -> void:
	var scene = current_scene
	if not scene.has_method("_refresh"):
		scene = current_scene.find_children("*", "", true, false).filter(func(n): return n.get("battle") != null and n.get("_table_cards") != null)[0]
	var b = scene.battle
	if b.pending_draw > 0:
		b.draw_pending(0)
	b.hands[0].append(load("res://data/cards/gamemaster.tres"))
	scene._refresh()
