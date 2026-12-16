class_name Quality
extends Node

# Quanto o jogo pede da placa de vídeo. ALTA é o visual completo; BAIXA tira sombras, reflexos e filtros e desenha com
# menos pontos, para rodar em vídeo integrado antigo. No automático, começa pelo tipo da placa e desce sozinho um
# degrau quando os quadros demoram demais. Quem muda de cara com o nível entra no grupo GROUP e tem fit_quality().
signal lowered(level: int)

enum {LOW, MEDIUM, HIGH}

const GROUP := &"qualidade"
const NAMES := ["Automática", "Alta", "Média", "Baixa"] # a ordem em que o botão dos ajustes passa
const LEVELS := [-1, HIGH, MEDIUM, LOW]
const SLOW := 1.45 # um quadro é lento quando demora isto a mais que o esperado
const WINDOW := 4.0 # segundos de cada medida
const REST := 2.0 # depois de trocar de tela, os primeiros segundos não contam
# Placas antigas demais até para o nível médio.
const OLD := ["hd graphics 2", "hd graphics 3", "hd graphics 4", "hd graphics (", "gma", "g45", "g41", "ivybridge", "ivy bridge", "sandybridge", "sandy bridge", "bay trail",
		"haswell", "hd 2", "hd 3", "hd 4", "geforce 2", "geforce 3", "geforce 6", "geforce 7", "geforce 8", "geforce 9", "microsoft basic"]

static var level := HIGH

var auto := false
var _scene: Node
var _calm := REST
var _time := 0.0
var _frames := 0
var _slow := 0
var _cap := 0


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


# `choice`: posição em NAMES. `found`: o nível a que o automático já tinha chegado neste computador (-1 = nenhum).
func choose(choice: int, found := -1) -> void:
	auto = LEVELS[choice] < 0
	if auto:
		use(found if found >= 0 else guess())
	else:
		use(LEVELS[choice])


func use(value: int) -> void:
	level = value
	limit(_cap)
	_calm = REST
	if is_inside_tree():
		get_tree().call_group(GROUP, &"fit_quality")


# O limite de quadros escolhido pelo jogador (0 = sem limite). Na qualidade baixa, nunca passa de 60.
func limit(fps: int) -> void:
	_cap = fps
	Engine.max_fps = (60 if fps == 0 else mini(fps, 60)) if level == LOW else fps


# O ponto de partida, pelo tipo da placa. Sem placa (desenho feito pelo processador), o mínimo.
static func guess() -> int:
	var name := RenderingServer.get_video_adapter_name().to_lower()
	var kind := RenderingServer.get_video_adapter_type()
	if kind == RenderingDevice.DEVICE_TYPE_CPU or name.contains("llvmpipe") or name.contains("swiftshader") or OS.get_processor_count() <= 2:
		return LOW
	for old: String in OLD:
		if name.contains(old):
			return LOW
	var shared := ["intel", "uhd", "iris", "vega", "radeon(tm) graphics", "radeon graphics", "adreno", "mali", "apple"]
	if kind == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU or shared.any(func(part: String) -> bool: return name.contains(part)):
		return MEDIUM
	return HIGH


# Quadros lentos um atrás do outro, e não um engasgo solto, pedem um nível a menos.
func _process(_delta: float) -> void:
	if not auto or level == LOW:
		return
	var scene := get_tree().current_scene
	if scene != _scene or not get_window().has_focus():
		_scene = scene
		_calm = REST
	var delta := get_process_delta_time() / maxf(Engine.time_scale, 0.001)
	if _calm > 0.0:
		_calm -= delta
		_time = 0.0
		_frames = 0
		_slow = 0
		return
	_time += delta
	_frames += 1
	if delta > SLOW / clampf(minf(DisplayServer.screen_get_refresh_rate(), _cap if _cap > 0 else 60), 30.0, 60.0):
		_slow += 1
	if _time < WINDOW:
		return
	if _slow > _frames * 0.6:
		use(level - 1)
		lowered.emit(level)
	_time = 0.0
	_frames = 0
	_slow = 0


# ---- o que cada nível muda ----


# Suavização das bordas 3D: o valor do visual completo, ou menos.
static func msaa(full: Viewport.MSAA) -> Viewport.MSAA:
	if level == HIGH:
		return full
	return mini(full, Viewport.MSAA_2X) as Viewport.MSAA if level == MEDIUM else Viewport.MSAA_DISABLED


# De quantos pontos as imagens 3D são feitas, em relação ao visual completo.
static func sharpness() -> float:
	return [0.5, 0.8, 1.0][level]
