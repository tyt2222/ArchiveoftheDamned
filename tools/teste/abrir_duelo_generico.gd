extends SceneTree

# Duelo contra um NPC genérico, com a mão forçada a ter anéis. Save à parte.

var _keep: EnemyData


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var run: Node = root.get_node("RunState")
	run.save_path = "user://teste_generico3d.save"
	load("res://scripts/run/ash_bank.gd").path = "user://teste_cinzas.cfg"
	run.new_run(3)
	run.enter(run.available()[0])
	run.map[run.node]["enemy"] = MapGen.GENERIC_ENEMY # o Estranho (o 6 virou o Marionetista)
	var hand: HandProfile = load("res://data/hands/generico.tres").duplicate()
	hand.vary = false
	hand.skin_look = HandVariant.SKIN_TONES[9]
	hand.model_scale = 1.15
	hand.accessories = [{"name": "anel_ouro", "finger": &"anelar"}, {"name": "anel_prata", "finger": &"medio"}]
	_keep = run.current_enemy()
	_keep.hand = hand
	change_scene_to_file(TableStage.route("res://scenes/battle/battle.tscn"))
