extends CanvasLayer

# Autoload "FinalLook": passa o mesmo acabamento por cima do jogo inteiro, menus incluídos.
const SHADER := preload("res://scripts/table/final_look.gdshader")
const LIGHT := preload("res://scripts/table/final_look_light.gdshader") # qualidade baixa
const PAPER := preload("res://scripts/table/paper_grain.gdshader")
# Teste de estilos: F5, F6 e F7 ligam um estilo de pixel art (apertar a mesma tecla de novo desliga); F8 volta ao normal.
const PIXEL := preload("res://scripts/table/pixel_look.gdshader")
const MODES := [
	["Acabamento normal", {}],
	["F5 · Pixel claro", {"block": 3.0}],
	["F6 · Pixel grosso e escuro", {"block": 4.0, "levels": 6.0, "color_back": 0.6}],
	["F7 · Pixel fino e escuro", {"block": 3.0, "gain": 1.04, "tone_gamma": 0.86, "color_back": 0.65}],
	["F9 · Pixel fino, bordas limpas", {"block": 3.0, "gain": 1.04, "tone_gamma": 0.86, "color_back": 0.65, "edge_clean": 1.0}],
]
const KEYS := {KEY_F5: 1, KEY_F6: 2, KEY_F7: 3, KEY_F9: 4, KEY_F8: 0} # tecla -> estilo

const BACKDROP := ["river.gd", "hearth.gd", "garden.gd", "cellar.gd", "treasury.gd"] # camadas de fundo do duelo
const PROPS := ["focus_candles.gd"] # objetos soltos na mesa que também levam o filtro
const SIZE := Vector2(1280.0, 720.0)

const HIGH := {"ink": 0.5, "blotch": 0.0, "grain": 0.0, "vignette": 0.0, "muted": 1.0, "contrast": 1.22}

var _high := false
var _bright := 1.0
var _vision := 0
var _fix := 1.0
var _glass: ColorRect
var _paper := SubViewport.new() # o grão do papel, do tamanho da janela, desenhado uma vez
var _mode := 0
var _caption: Label
var _veil: ColorRect # o filtro de pixel, pendurado no meio do desenho do duelo
var _copy: BackBufferCopy # refaz a cópia da tela antes do filtro: sem ela, o filtro não vê os terrenos


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	var glass := ColorRect.new()
	glass.size = Vector2(1280, 720)
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = SHADER
	glass.material = material
	add_child(glass)
	_glass = glass
	_build_paper()
	add_to_group(Quality.GROUP)
	fit_quality()
	_caption = Label.new()
	_caption.position = Vector2(24, 20)
	_caption.add_theme_font_size_override("font_size", 28)
	_caption.add_theme_color_override("font_color", Color("f3e3bd"))
	_caption.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_caption.add_theme_constant_override("outline_size", 8)
	_caption.modulate.a = 0.0
	add_child(_caption)


func _build_paper() -> void:
	_paper.disable_3d = true
	_paper.gui_disable_input = true
	var grain := ColorRect.new()
	grain.set_anchors_preset(Control.PRESET_FULL_RECT)
	var material := ShaderMaterial.new()
	material.shader = PAPER
	grain.material = material
	_paper.add_child(grain)
	add_child(_paper)
	(_glass.material as ShaderMaterial).set_shader_parameter("paper_grain", _paper.get_texture())
	get_window().size_changed.connect(_draw_paper)
	_draw_paper()


func _draw_paper() -> void:
	_paper.size = get_window().size.max(Vector2i.ONE * 2)
	_paper.render_target_update_mode = SubViewport.UPDATE_ONCE


# Na qualidade baixa a tela não é lida de volta. O alto contraste, o brilho e a correção de daltonismo dependem dessa leitura, então a mantêm.
func fit_quality() -> void:
	(_glass.material as ShaderMaterial).shader = LIGHT if Quality.level == Quality.LOW and not Settings.high_contrast and Settings.brightness == 1.0 and Settings.color_vision == 0 else SHADER


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo and KEYS.has(event.keycode)):
		return
	var wanted: int = KEYS[event.keycode]
	_mode = 0 if wanted == _mode else wanted
	_drop_veil()
	_caption.text = MODES[_mode][0]
	_caption.modulate.a = 1.0
	create_tween().tween_property(_caption, "modulate:a", 0.0, 0.4).set_delay(1.6)


# Alto contraste (acessibilidade): sem manchas, grão nem vinheta, com o traço mais forte e as luzes mais separadas das sombras.
func _apply_contrast() -> void:
	if Settings.high_contrast == _high and Settings.brightness == _bright and Settings.color_vision == _vision and Settings.color_fix == _fix:
		return
	_vision = Settings.color_vision
	_fix = Settings.color_fix
	_bright = Settings.brightness
	_high = Settings.high_contrast
	fit_quality()
	var material := _glass.material as ShaderMaterial
	material.set_shader_parameter("brightness", _bright)
	material.set_shader_parameter("vision", _vision)
	material.set_shader_parameter("vision_fix", _fix)
	for key in HIGH:
		material.set_shader_parameter(key, HIGH[key] if _high else null)


func _drop_veil() -> void:
	for node in [_veil, _copy]:
		if is_instance_valid(node):
			node.queue_free()
	_veil = null
	_copy = null


func _in_duel() -> bool:
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("duel"):
		scene = scene.duel()
	return scene is Control and scene.get("_table_cards") != null


func _script_name(node: Node) -> String:
	return str(node.get_script().resource_path).get_file() if node.get_script() != null else ""


# O filtro é um retângulo posto na ordem de desenho do duelo logo depois do fundo: ele só enxerga
# (e só muda) o que já foi desenhado até ali. Gavetas, cartas, menus, balões e botões vêm depois.
func _process(_delta: float) -> void:
	_apply_contrast()
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("duel"):
		scene = scene.duel()
	if _mode == 0 or not _in_duel():
		_drop_veil()
		return
	if is_instance_valid(_veil) and _veil.get_parent() == scene:
		return
	_copy = BackBufferCopy.new()
	_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	scene.add_child(_copy)
	_veil = ColorRect.new()
	_veil.size = SIZE
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = PIXEL
	for key in MODES[_mode][1]:
		material.set_shader_parameter(key, MODES[_mode][1][key])
	_veil.material = material
	scene.add_child(_veil)
	var last := scene.get_child(0).get_index()
	for child in scene.get_children():
		if child == _veil or child == _copy:
			continue
		if child == scene.get("_table") or BACKDROP.has(_script_name(child)):
			last = maxi(last, child.get_index())
	for child in scene.get_children():
		if PROPS.has(_script_name(child)) and child.get_index() > last:
			scene.move_child(child, last + 1)
			last += 1
	scene.move_child(_copy, last + 1)
	scene.move_child(_veil, last + 2)
