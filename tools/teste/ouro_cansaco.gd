extends "res://tools/teste/historia.gd"

# O ouro da Nobre e o cansaço, em arquivos à parte: não mexe no progresso de verdade.
# Rodar: godot --path magnum_opus -s res://tools/teste/ouro_cansaco.gd
# 1: duelo contra a Nobre com uma carta sua já de ouro. Aperte Encerrar turno: a sala doura outra, e a antiga se quebra.
# 2: duelo no turno 15. Aperte Encerrar turno: o cansaço tira 1 de vida de cada lado, e o aviso aparece.
# F5: recomeça o que estava aberto.
const KEYS2 := [KEY_1, KEY_2, KEY_F5]

var _scene := 0
var _held2 := {}


func _initialize() -> void:
	_open.call_deferred(0)


func _open(which: int) -> void:
	_scene = which
	_prepare()
	_forget()
	load("res://scenes/battle/ui/first_time.gd").forget()
	await launch(5 if which == 0 else 6)
	var duel := find_duel()
	var battle = duel.battle
	battle.life[1] = BattleManager.FINGERS * battle.resist[1] # o rival inteiro: o teste é o que acontece, não vencer
	if which == 0:
		battle.terrain = battle.vault
		battle.terrain_age = 0
		for lane in Board.LANES:
			if battle.board.get_creature(0, lane) != null:
				battle.board.remove(0, lane)
		for pair in [[0, "slump"], [1, "maw"]]:
			var creature := Creature.new(load("res://data/cards/%s.tres" % pair[1]))
			creature.fresh = false
			battle.board.place(0, pair[0], creature)
		battle.board.get_creature(0, 0).gild()
		battle._vault_turns = BattleManager.GILD_EVERY - 1 # o próximo turno da Nobre doura outra
	else:
		battle._turns_taken = [BattleManager.FATIGUE_TURN, BattleManager.FATIGUE_TURN]
		var tips = load("res://scenes/battle/ui/first_time.gd")
		for kind: StringName in tips.TIPS: # os outros avisos já vistos: só o do cansaço aparece
			if kind != &"cansaco":
				tips._seen.set_value("vistas", kind, true)
	if battle.pending_draw > 0: # já compra a carta do turno: é só apertar Encerrar turno
		battle.draw_cards(0, battle.pending_draw)
		battle.pending_draw = 0
	duel._refresh()


func _process(_delta: float) -> bool:
	for key: Key in KEYS2:
		var down := Input.is_physical_key_pressed(key)
		if down and not _held2.get(key, false):
			paused = false
			_open(_scene if key == KEY_F5 else KEYS2.find(key))
		_held2[key] = down
	return false
