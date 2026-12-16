extends SceneTree

# Abre um duelo de verdade para testar. F5 recomeça.
# Rivais: 1 Menino, 2 Gatuno, 3 Faminto, 4 Desenterrado, 5 Nobre, 6 Marionetista, 7 tutorial, 8 mapa.
# D tira um dedo do rival e S um seu, para ver o fim sem jogar tudo.
# Rodar: godot --path magnum_opus -s res://tools/duelo_dedos.gd
# Usa save, conquistas, coleção e dicas à parte: não mexe no progresso de verdade.
const RIVALS := {KEY_1: "menino", KEY_2: "gatuno", KEY_3: "faminto", KEY_4: "desenterrado", KEY_5: "nobre",
		KEY_6: "marionetista", KEY_7: "", KEY_8: "mapa"}

var rival := "gatuno"
var _held := {}


func _initialize() -> void:
	_open.call_deferred()


func _open() -> void:
	var run: Node = root.get_node("RunState")
	run.save_path = "user://teste_dedos.save"
	root.get_node("Achievements").path = "user://teste_conquistas.cfg"
	load("res://scripts/run/collection.gd").path = "user://teste_colecao.cfg"
	load("res://scripts/run/ash_bank.gd").path = "user://teste_cinzas.cfg"
	load("res://scenes/battle/ui/first_time.gd").path = "user://teste_dicas.cfg"
	if rival == "":
		change_scene_to_file(TableStage.route("res://scenes/tutorial/tutorial.tscn"))
		return
	run.start_run()
	if rival == "mapa":
		change_scene_to_file("res://scenes/map/map.tscn")
		return
	for id in ["loom", "moth", "fang", "rascunho"]:
		var gap: int = run.deck.find_custom(func(card: CardData) -> bool: return card.is_gap)
		run.deck[gap] = load("res://data/cards/%s.tres" % id)
	run.enter(run.available()[0])
	for i in run.ENEMIES.size():
		if (run.ENEMIES[i] as String).get_file().get_basename() == rival:
			run.map[run.node]["enemy"] = i
	change_scene_to_file(TableStage.route("res://scenes/battle/battle.tscn"))


# Sem citar o tipo BattleScene: um script de abertura é lido antes de o RunState existir.
func duel() -> Control:
	return current_scene.duel()


func _process(_delta: float) -> bool:
	for key: Key in [KEY_F5, KEY_D, KEY_S] + RIVALS.keys():
		var down := Input.is_physical_key_pressed(key)
		if down and not _held.get(key, false):
			if key == KEY_D or key == KEY_S:
				var scene = duel() if current_scene is TableStage else null
				if scene != null and not scene._busy:
					scene.battle.wound(BattleManager.ENEMY if key == KEY_D else BattleManager.PLAYER, 3)
					scene._refresh()
			else:
				rival = RIVALS.get(key, rival)
				_open.call_deferred()
		_held[key] = down
	return false
