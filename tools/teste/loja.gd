extends SceneTree

# Abre o menu com Cinzas para gastar e os 8 níveis abertos. F5 recomeça do zero.
# Rodar: godot --path magnum_opus -s res://tools/teste/loja.gd
# Usa arquivos à parte: não mexe no progresso de verdade.
# Com "-- foto", fotografa a loja, a escolha de nível e as fichas de fim em user:// e fecha.
var _held := false


func _initialize() -> void:
	_open.call_deferred()


func _open() -> void:
	root.get_node("RunState").save_path = "user://teste_loja.save"
	root.get_node("Achievements").path = "user://teste_conquistas.cfg"
	load("res://scripts/run/collection.gd").path = "user://teste_colecao.cfg"
	load("res://scenes/battle/ui/first_time.gd").path = "user://teste_dicas.cfg"
	var bank = load("res://scripts/run/ash_bank.gd")
	bank.path = "user://teste_cinzas.cfg"
	DirAccess.remove_absolute(bank.path)
	bank._loaded_from = ""
	bank.earn(300)
	var photo := "foto" in OS.get_cmdline_user_args()
	bank.open_level(5 if photo else 8)
	root.get_node("RunState").start_run(3 if photo else 1)
	change_scene_to_file("res://scenes/menu/menu.tscn")
	if photo:
		_photos()


func _process(_delta: float) -> bool:
	var down := Input.is_physical_key_pressed(KEY_F5)
	if down and not _held:
		_open.call_deferred()
	_held = down
	return false


func _photos() -> void:
	await create_timer(2.5).timeout
	await _shoot("menu")
	var menu = current_scene
	menu._open_shop()
	await create_timer(0.5).timeout
	menu._panel._offers[1]["button"].grab_focus()
	await _shoot("loja_melhoria")
	menu._panel._offers[-1]["button"].grab_focus()
	await _shoot("loja_artefato")
	menu._panel._buy(5)
	await create_timer(0.2).timeout
	await _shoot("loja_confirmar")
	menu._panel.get_child(-1).answered.emit(true)
	await create_timer(0.2).timeout
	await _shoot("loja_comprado")
	menu._panel.close()
	await create_timer(0.3).timeout
	await _shoot("menu_depois")
	menu._new_run()
	await create_timer(0.5).timeout
	await _shoot("niveis")
	menu._panel.answered.emit(0)
	await create_timer(0.2).timeout
	var screen = load("res://scenes/battle/ui/result_screen.gd").new(menu._sfx)
	menu.add_child(screen)
	screen.show_run_won(4)
	await create_timer(0.5).timeout
	await _shoot("fim")
	quit()


func _shoot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://loja_teste_%s.png" % name)
