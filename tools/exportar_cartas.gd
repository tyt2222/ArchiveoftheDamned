extends SceneTree

# Salva modelos em art/modelos. Rodar sem --headless:
# godot --path . -s res://tools/exportar_cartas.gd
const SCALE := 3.0
const OUT := "res://art/modelos/"

var _face_script: Script


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_face_script = load("res://scenes/card/card_face.gd")
	var size: Vector2 = _face_script.SIZE
	var full := Rect2(Vector2.ZERO, size)
	for file in DirAccess.get_files_at("res://data/cards"):
		if not file.ends_with(".tres"):
			continue
		var card: Resource = load("res://data/cards/" + file)
		var id := file.get_basename()
		await _save(card, _face_script.Mode.COMPLETA, full, "cartas/%s.png" % id)
	await _save(load("res://data/cards/maw.tres"), _face_script.Mode.LAYOUT, full, "layout_comum.png")
	await _save(load("res://data/cards/husk.tres"), _face_script.Mode.LAYOUT, full, "layout_husk.png")
	# art/modelos/desenhos guarda os rascunhos das criaturas, usados como referência.
	await _save(null, _face_script.Mode.COMPLETA, full, "verso.png")
	print("modelos salvos")
	quit()


func _save(card: Resource, mode: int, area: Rect2, path: String) -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(area.size * SCALE)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var face: Control = _face_script.new()
	face.card = card
	face.mode = mode
	face.scale = Vector2.ONE * SCALE
	face.position = -area.position * SCALE
	viewport.add_child(face)
	for i in 3:
		await process_frame
	var error := viewport.get_texture().get_image().save_png(OUT + path)
	if error != OK:
		printerr("falha ao salvar " + path)
	viewport.queue_free()
