extends SceneTree

# Mede o desempenho de cada tela, sem V-Sync. Mostra quadros por segundo, o pior 1%, o tempo do código e o da placa de vídeo.
# Rodar: godot --audio-driver Dummy --path . -s res://tools/medir.gd -- [tela ...] [qualidade=baixa|media|alta] [foto=pasta]
# Telas: menu, mapa, mapa_mao, mapa_icone, duelo, fogueira, porao, jardim, goteira, nobre, loja, tesouro. Sem nomes, mede todas.
const ALL := ["menu", "mapa", "mapa_mao", "mapa_icone", "duelo", "fogueira", "porao", "jardim", "goteira", "nobre", "loja", "tesouro"]
const SECONDS := 3.0

var _photos := ""
var _detail := false # mostra o custo de cada imagem desenhada à parte
var _mouse := Vector2(-1, -1)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var run: Node = root.get_node("RunState")
	run.save_path = "user://teste_medir.save"
	root.get_node("Achievements").path = "user://teste_conquistas.cfg"
	load("res://scripts/run/collection.gd").path = "user://teste_colecao.cfg"
	load("res://scripts/run/ash_bank.gd").path = "user://teste_cinzas.cfg"
	load("res://scenes/battle/ui/first_time.gd").path = "user://teste_dicas.cfg"
	var chosen: Array = []
	var level := 2
	for word in OS.get_cmdline_user_args():
		if word.begins_with("qualidade="):
			level = ["baixa", "media", "alta"].find(word.get_slice("=", 1))
		elif word.begins_with("foto="):
			_photos = word.get_slice("=", 1)
		elif word == "detalhe":
			_detail = true
		else:
			chosen.append(word)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var quality: Node = root.get_node("Settings")._quality
	quality.auto = false
	quality.use(level)
	Engine.max_fps = 0
	print("%s, janela %s" % [RenderingServer.get_video_adapter_name(), root.size])
	print("%-12s %8s %8s %9s %9s %9s %8s %9s" % ["tela", "fps", "pior 1%", "codigo ms", "cpu ms", "video ms", "desenhos", "video MB"])
	for name: String in (chosen if not chosen.is_empty() else ALL):
		await _open(run, name)
		await _measure(name)
	quit()


func _open(run: Node, name: String) -> void:
	run.new_run(456)
	_mouse = Vector2(-1, -1)
	match name:
		"menu":
			change_scene_to_file("res://scenes/menu/menu.tscn")
		"mapa", "mapa_mao", "mapa_icone":
			if name == "mapa_icone": # uma sala antes do mercador
				for i in 2:
					for id in run.available():
						if i == 0 or run.map[id]["kind"] == 2:
							run.enter(id)
							run.cleared = id
							break
			change_scene_to_file("res://scenes/map/map.tscn")
		"loja", "tesouro":
			run.fragments = 20
			run.enter(run.available()[0])
			change_scene_to_file("res://scenes/shop/shop.tscn" if name == "loja" else "res://scenes/treasure/treasure.tscn")
		_:
			run.enter(run.available()[0])
			run.map[run.node]["enemy"] = 4 if name == "nobre" else 1
			change_scene_to_file(load("res://scripts/table/table_stage.gd").route("res://scenes/battle/battle.tscn"))
	await create_timer(4.0).timeout
	if name.begins_with("mapa_"):
		var map := current_scene
		for id in run.available():
			if name == "mapa_mao" or run.map[id]["kind"] == 4:
				_mouse = map._table.to_screen(map._sheet.spot(id))
	elif name in ["duelo", "fogueira", "porao", "jardim", "goteira", "nobre"]:
		_fill_table(current_scene.duel(), name)
		await create_timer(3.0).timeout


# Seis cartas na mesa e o terreno pedido: o pior caso comum de um duelo.
func _fill_table(scene: Control, terrain: String) -> void:
	var battle = scene.battle
	var ids := ["loom", "moth", "fang", "thorn", "oaf", "drip"]
	for side in 2:
		for lane in 3:
			if battle.board.get_creature(side, lane) == null:
				battle.hands[side].append(load("res://data/cards/%s.tres" % ids[side * 3 + lane]))
				battle.essence[side] = 2
				battle.board.place(side, lane, load("res://scripts/battle/creature.gd").new(battle.hands[side].pop_back()))
	if terrain != "duelo" and terrain != "nobre":
		battle.terrain = load("res://data/cards/%s.tres" % terrain)
	scene._refresh()


func _measure(name: String) -> void:
	var views: Array = [root.get_viewport_rid()] # a tela e cada imagem desenhada à parte (mesa, mãos, mapa)
	var owners: Array = [root]
	var each: Array = [0.0]
	for node in root.find_children("*", "SubViewport", true, false):
		views.append(node.get_viewport_rid())
		owners.append(node)
		each.append(0.0)
	for view: RID in views:
		RenderingServer.viewport_set_measure_render_time(view, true)
	var frames: Array = []
	var code := 0.0
	var cpu := 0.0
	var gpu := 0.0
	var last := Time.get_ticks_usec()
	var end := last + int(SECONDS * 1000000)
	while last < end:
		if _mouse.x >= 0:
			var move := InputEventMouseMotion.new()
			move.position = _mouse + Vector2(randf_range(-3, 3), randf_range(-3, 3))
			move.global_position = move.position
			root.push_input(move, true)
		await process_frame
		var began := Time.get_ticks_usec()
		await RenderingServer.frame_pre_draw # daqui para trás é o código do jogo; daqui em diante, o desenho
		code += (Time.get_ticks_usec() - began) / 1000.0
		var now := Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		last = now
		for i in views.size():
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(views[i])
			var spent := RenderingServer.viewport_get_measured_render_time_gpu(views[i])
			gpu += spent
			each[i] += spent
	var count := frames.size()
	var total: float = frames.reduce(func(sum: float, frame: float) -> float: return sum + frame, 0.0)
	frames.sort()
	for view: RID in views:
		RenderingServer.viewport_set_measure_render_time(view, false)
	print("%-12s %8.0f %8.0f %9.2f %9.2f %9.2f %8d %9.0f" % [name, 1000.0 * count / total, 1000.0 / frames[int(count * 0.99)], code / count, cpu / count, gpu / count,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	for i in views.size():
		if _detail and each[i] / count > 0.02 and is_instance_valid(owners[i]):
			print("    %6.2f ms  %s  %s" % [each[i] / count, owners[i].size, str(owners[i].get_path()).right(90)])
	if _photos != "":
		root.get_texture().get_image().save_png("%s/%s.png" % [_photos, name])
