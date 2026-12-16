extends SceneTree

# Abre o menu com Cinzas para gastar e só o primeiro nível. F5 recomeça do zero; F6 abre mais um nível, como quem vence.
# Rodar: godot --path magnum_opus -s res://tools/teste/loja.gd
# Usa arquivos à parte: não mexe no progresso de verdade.
# Com "-- foto", fotografa a loja e a escolha de nível em user:// e fecha.
var _held := false
var _more := false


func _initialize() -> void:
	_open.call_deferred()


func _open() -> void:
	root.get_node("RunState").save_path = "user://teste_loja.save"
	root.get_node("Achievements").path = "user://teste_loja_conquistas.cfg"
	root.get_node("Achievements")._done = {} # quem já venceu a Nobre começaria com o nível 2 aberto
	load("res://scripts/run/collection.gd").path = "user://teste_colecao.cfg"
	load("res://scenes/battle/ui/first_time.gd").path = "user://teste_dicas.cfg"
	var bank = load("res://scripts/run/ash_bank.gd")
	bank.path = "user://teste_cinzas.cfg"
	DirAccess.remove_absolute(bank.path)
	bank._loaded_from = ""
	bank.earn(300)
	var photo := "foto" in OS.get_cmdline_user_args()
	bank.open_level(5 if photo else 1)
	root.get_node("RunState").start_run(1)
	change_scene_to_file("res://scenes/menu/menu.tscn")
	if photo:
		_photos()


func _process(_delta: float) -> bool:
	var down := Input.is_physical_key_pressed(KEY_F5)
	if down and not _held:
		_open.call_deferred()
	var more := Input.is_physical_key_pressed(KEY_F6)
	if more and not _more:
		var bank = load("res://scripts/run/ash_bank.gd")
		bank.open_level(bank.top_level() + 1)
		change_scene_to_file("res://scenes/menu/menu.tscn")
	_more = more
	_held = down
	return false


func _photos() -> void:
	await create_timer(2.5).timeout
	var menu = current_scene
	menu._open_shop()
	await create_timer(0.5).timeout
	await _shoot("caminho")
	await create_timer(2.0).timeout
	await _shoot("loja")
	menu._panel.choose(0)
	menu._panel._purchase()
	menu._panel.choose(1)
	await create_timer(1.2).timeout
	await _shoot("loja_comprado")
	menu._panel.leave()
	await create_timer(1.5).timeout
	await _shoot("menu_depois")
	menu._new_run()
	await create_timer(1.7).timeout
	await _shoot("niveis_chegada")
	await create_timer(2.5).timeout
	await _shoot("niveis")
	menu._panel.choose(1)
	await create_timer(1.2).timeout
	await _shoot("niveis_4")
	quit()


func _shoot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://loja_teste_%s.png" % name)
