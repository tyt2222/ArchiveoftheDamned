extends SceneTree

# Protótipo dos dedos. F5 recomeça.
# Rivais: 1 Menino, 2 Gatuno, 3 Faminto, 4 Desenterrado, 5 Nobre, 6 Marionetista, 7 Mercenária.
# Rodar: godot --path . -s res://prototipos/dedos/abrir.gd
const DECK := {"rust": 2, "wick": 2, "maw": 2, "creak": 1, "slump": 1, "moth": 1, "loom": 1, "lurk": 1, "fang": 1, "husk": 8}

const RIVALS := {KEY_1: "menino", KEY_2: "gatuno", KEY_3: "faminto", KEY_4: "desenterrado", KEY_5: "nobre",
		KEY_6: "marionetista", KEY_7: "mercenaria"}

var _held := {}


func _initialize() -> void:
	_open.call_deferred()


func _open() -> void:
	var run: Node = root.get_node("RunState")
	run.save_path = "user://teste_dedos.save"
	run.start_run()
	run.deck = []
	for id in DECK:
		for i in DECK[id]:
			run.deck.append(load("res://data/cards/%s.tres" % id))
	var plain: Node = load("res://scenes/battle/battle.tscn").instantiate()
	plain.set_script(load("res://prototipos/dedos/dedos.gd"))
	var inner := PackedScene.new()
	inner.pack(plain)
	plain.free()
	var stage: Node = load("res://scenes/battle/table_stage.tscn").instantiate()
	stage.inner = inner
	var whole := PackedScene.new()
	whole.pack(stage)
	stage.free()
	change_scene_to_packed(whole)


func _process(_delta: float) -> bool:
	for key in [KEY_F5] + RIVALS.keys():
		var down := Input.is_physical_key_pressed(key)
		if down and not _held.get(key, false):
			var duel: GDScript = load("res://prototipos/dedos/dedos.gd")
			if RIVALS.has(key):
				duel.rival = RIVALS[key]
			_open.call_deferred()
		_held[key] = down
	return false
