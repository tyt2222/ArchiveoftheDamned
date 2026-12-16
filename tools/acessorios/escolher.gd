extends SceneTree
## Mostra as relíquias geradas por gerar_reliquias.py, três versões por vez, para marcar quantas quiser.
## Uso: Godot --path magnum_opus -s res://tools/acessorios/escolher.gd -- <pasta dos .glb> [pasta para fotos]
## A escolha fica em escolhas.json, na mesma pasta. Com a pasta de fotos, fotografa cada página e fecha.

const PAGES := [
	["anel_cobre", "Anel de cobre", ["Martelado", "Fios torcidos", "Com azinhavre"]],
	["anel_ferro", "Anel de ferro enferrujado", ["Forjado grosso", "Prego dobrado", "Chapa partida"]],
	["dedal", "Dedal", ["Prata", "Latão, aberto na ponta", "Ferro velho"]],
	["fita", "Fita vermelha", ["Fita com nó", "Cordão em voltas", "Laço"]],
	["corrente", "Corrente", ["Ferro grosso", "Prata com chave", "Com cadeado"]],
	["sinete", "Sinete", ["Ouro, fechadura", "Prata, olho", "Bronze, vela"]],
	["atadura", "Atadura", ["Limpa", "Com sangue", "Velha, com nó"]],
]


class Picker extends Control:
	const VIEW := Vector2(400, 440)
	const TOP := 120.0
	var folder := ""
	var photos := ""
	var page := 0
	var picks := {}
	var spin := true
	var held := false
	var turn := Vector2(0.55, 0.6)
	var zoom := 1.0
	var pivots: Array = []
	var cams: Array = []
	var radii: Array = []
	var views: Array = []

	func _ready() -> void:
		var args := OS.get_cmdline_user_args()
		folder = args[0]
		photos = args[1] if args.size() > 1 else ""
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if FileAccess.file_exists(folder.path_join("escolhas.json")):
			picks = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("escolhas.json")))
		for k in 3:
			var box := SubViewportContainer.new()
			box.position = Vector2(20 + k * 420, TOP)
			box.size = VIEW
			box.stretch = true
			box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			box.show_behind_parent = true
			var view := SubViewport.new()
			view.own_world_3d = true
			view.msaa_3d = Viewport.MSAA_4X
			box.add_child(view)
			add_child(box)
			view.add_child(_light())
			var lamp := DirectionalLight3D.new()
			lamp.rotation_degrees = Vector3(-50, -35, 0)
			lamp.light_color = Color(1.0, 0.92, 0.8)
			lamp.light_energy = 1.25
			lamp.shadow_enabled = true
			lamp.directional_shadow_max_distance = 2.0
			view.add_child(lamp)
			var cam := Camera3D.new()
			cam.fov = 28.0
			cam.near = 0.01
			view.add_child(cam)
			var pivot := Node3D.new()
			view.add_child(pivot)
			pivots.append(pivot)
			cams.append(cam)
			views.append(view)
		_show()
		if photos != "":
			_photograph()

	# A mesma ideia do céu da mão: horizonte quente e o resto escuro, para o metal ter o que refletir.
	func _light() -> WorldEnvironment:
		var glow := ProceduralSkyMaterial.new()
		glow.sky_top_color = Color(0.12, 0.09, 0.07)
		glow.sky_horizon_color = Color(1.0, 0.84, 0.6)
		glow.ground_horizon_color = Color(0.95, 0.78, 0.55)
		glow.ground_bottom_color = Color(0.06, 0.045, 0.035)
		var sky := Sky.new()
		sky.sky_material = glow
		var air := Environment.new()
		air.background_mode = Environment.BG_COLOR
		air.background_color = Color(0.115, 0.09, 0.075)
		air.sky = sky
		air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		air.ambient_light_color = Color(0.62, 0.55, 0.5)
		air.ambient_light_energy = 0.7
		air.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		var world := WorldEnvironment.new()
		world.environment = air
		return world

	func _show() -> void:
		radii = []
		for k in 3:
			for old in pivots[k].get_children():
				old.free()
			var doc := GLTFDocument.new()
			var state := GLTFState.new()
			var radius := 0.03
			if doc.append_from_file(folder.path_join("%s_%s.glb" % [PAGES[page][0], "abc"[k]]), state) == OK:
				var piece := doc.generate_scene(state)
				pivots[k].add_child(piece)
				var bounds := AABB()
				for node in piece.find_children("*", "MeshInstance3D", true, false):
					bounds = bounds.merge((node as MeshInstance3D).get_aabb())
				piece.position = -bounds.get_center()
				radius = bounds.size.length() / 2.0
			radii.append(radius)
		queue_redraw()

	func _process(delta: float) -> void:
		if spin and not held:
			turn.x += delta * 0.5
		for k in 3:
			# O eixo do dedo fica deitado na tela e a peça gira em volta da vertical.
			pivots[k].basis = Basis(Vector3.RIGHT, turn.y) * Basis(Vector3.UP, turn.x) * Basis(Vector3.RIGHT, PI / 2.0)
			cams[k].position = Vector3(0, 0, radii[k] * 4.4 * zoom)

	func _photograph() -> void:
		spin = false
		for i in PAGES.size():
			page = i
			_show()
			await get_tree().create_timer(0.6).timeout
			get_viewport().get_texture().get_image().save_jpg(photos.path_join("%s.jpg" % PAGES[i][0]), 0.92)
		get_tree().quit()

	func _pick(k: int) -> void:
		var marked: String = picks.get(PAGES[page][0], "")
		picks[PAGES[page][0]] = marked.replace("abc"[k], "") if marked.contains("abc"[k]) else marked + "abc"[k]
		var file := FileAccess.open(folder.path_join("escolhas.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify(picks, " "))
		file.close()
		queue_redraw()

	func _go(by: int) -> void:
		page = posmod(page + by, PAGES.size())
		_show()

	func _input(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed and not event.echo:
			match event.keycode:
				KEY_LEFT:
					_go(-1)
				KEY_RIGHT:
					_go(1)
				KEY_1, KEY_2, KEY_3:
					_pick(event.keycode - KEY_1)
				KEY_SPACE:
					spin = not spin
				KEY_F5:
					page = 0
					_show()
				KEY_ESCAPE:
					get_tree().quit()
		elif event is InputEventMouseButton:
			if event.button_index == MOUSE_BUTTON_LEFT:
				held = event.pressed and event.position.y > TOP and event.position.y < TOP + VIEW.y
				if event.pressed:
					for k in 3:
						if Rect2(20 + k * 420, TOP + VIEW.y, VIEW.x, 80).has_point(event.position):
							_pick(k)
			elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
				zoom = maxf(zoom * 0.92, 0.45)
			elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				zoom = minf(zoom * 1.08, 1.8)
		elif event is InputEventMouseMotion and held:
			turn += Vector2(event.relative.x, event.relative.y) * 0.01

	func _draw() -> void:
		var title := UiStyle.title_font(0.5)
		var text := UiStyle.text_font()
		draw_string(title, Vector2(0, 62), PAGES[page][1], HORIZONTAL_ALIGNMENT_CENTER, 1280, 44, UiStyle.CHALK)
		draw_string(text, Vector2(0, 96), "%d de %d   ·   %d marcadas" % [page + 1, PAGES.size(), "".join(picks.values()).length()], HORIZONTAL_ALIGNMENT_CENTER, 1280, 18, Color(UiStyle.CHALK, 0.6))
		for k in 3:
			var at := Vector2(20 + k * 420, TOP + VIEW.y)
			var chosen: bool = picks.get(PAGES[page][0], "").contains("abc"[k])
			if chosen:
				draw_rect(Rect2(at - Vector2(0, VIEW.y), VIEW + Vector2(0, 80)), Color("d9803c"), false, 4.0)
			draw_string(title, at + Vector2(0, 36), "%d. %s" % [k + 1, PAGES[page][2][k]], HORIZONTAL_ALIGNMENT_CENTER, VIEW.x, 24, UiStyle.CHALK)
			draw_string(text, at + Vector2(0, 64), "Marcada (clique para tirar)" if chosen else "Clique para marcar", HORIZONTAL_ALIGNMENT_CENTER, VIEW.x, 17, Color("d9803c") if chosen else Color(UiStyle.CHALK, 0.5))
		draw_string(text, Vector2(0, 694), "Setas: trocar de peça   ·   1, 2, 3: marcar ou tirar   ·   Arrastar: girar   ·   Roda: aproximar   ·   Espaço: parar o giro   ·   Esc: sair", HORIZONTAL_ALIGNMENT_CENTER, 1280, 17, Color(UiStyle.CHALK, 0.7))


func _initialize() -> void:
	_open.call_deferred()


func _open() -> void:
	RenderingServer.set_default_clear_color(Color(0.07, 0.055, 0.045))
	root.add_child(Picker.new())
