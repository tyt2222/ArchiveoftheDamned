class_name Ambience
extends Node

# Música e ambiente, no canal "Musica": uma trilha por clima (a do menu, a do Quill no tutorial, calma no mapa e na loja, a do rival na batalha)
# A trilha troca sozinha conforme a cena atual.
const CALM := "res://audio/musica_calma.ogg"
const MENU := "res://audio/musica_menu.ogg"
const QUILL := "res://audio/musica_quill.ogg"
const TENSE := "res://audio/musica_batalha.ogg"
const MUSIC_DB := -17.0
const FADE := 1.6
const CLEAR := 20500.0 # corte do filtro sem tensão: o som passa inteiro
const MUFFLED := 1500.0 # com o monte quase no fim, a música soa como se viesse de outro cômodo
const TENSION_FROM := 3 # com tantos dedos além do último, a tensão começa a subir
const LIMIT_DB := -1.0
const HUSH_DB := -7.0 # quanto a música abaixa enquanto uma magia ou um golpe forte pede atenção

var _tension := 0.0
var _layers: AudioStreamSynchronized # a música e a sua camada de tensão; null = a trilha não tem camada
var _filter: AudioEffectLowPassFilter
var _hush := AudioEffectAmplify.new()

var _music := AudioStreamPlayer.new()
var _current := ""
var _tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music.bus = &"Musica"
	add_child(_music)
	_music.volume_db = -60.0
	var master := AudioServer.get_bus_index("Master")
	var limiter := AudioEffectHardLimiter.new() # muitos efeitos juntos não estouram
	limiter.ceiling_db = LIMIT_DB
	AudioServer.add_bus_effect(master, limiter)
	_filter = AudioEffectLowPassFilter.new()
	_filter.cutoff_hz = CLEAR
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Musica"), _filter)
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Musica"), _hush)


func _process(delta: float) -> void:
	var hush := HUSH_DB if Time.get_ticks_msec() < Sfx.hushed_until else 0.0
	_hush.volume_db = lerpf(_hush.volume_db, hush, 1.0 - exp(-delta * (9.0 if hush < 0.0 else 2.0)))
	var scene := get_tree().current_scene
	_follow_tension(scene.duel() if scene != null and scene.has_method("duel") else scene, delta)
	var wanted := CALM
	if scene != null and scene.scene_file_path.contains("/menu/"):
		wanted = MENU
	if scene != null and scene.scene_file_path.contains("/tutorial/"):
		wanted = QUILL
	if scene != null and scene.scene_file_path.contains("battle"):
		wanted = TENSE
		var duel = scene.duel() if scene.has_method("duel") else null
		if duel != null and duel.enemy != null and not duel.enemy.music.is_empty():
			wanted = duel.enemy.music
	if wanted != _current:
		_switch(wanted)


func _switch(path: String) -> void:
	_current = path
	if _tween:
		_tween.kill()
	_tween = create_tween()
	if _music.playing:
		_tween.tween_property(_music, "volume_db", -60.0, FADE * 0.5)
	_tween.tween_callback(func() -> void:
		_music.stream = _layered(path)
		_music.play())
	_tween.tween_property(_music, "volume_db", MUSIC_DB, FADE)


func _looped(path: String) -> AudioStream:
	var stream: AudioStream = load(path)
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	return stream


# Uma trilha com "<nome>_tensao.ogg" toca as duas juntas: a camada começa muda e cresce com o perigo.
func _layered(path: String) -> AudioStream:
	var extra := path.get_basename() + "_tensao.ogg"
	_layers = null
	if not ResourceLoader.exists(extra):
		return _looped(path)
	_layers = AudioStreamSynchronized.new()
	_layers.stream_count = 2
	_layers.set_sync_stream(0, _looped(path))
	_layers.set_sync_stream(1, _looped(extra))
	_layers.set_sync_stream_volume(1, -60.0)
	return _layers


# Quanto menos dedos abertos, mais abafada e lenta fica a música: o perigo se ouve antes de se ler.
func _follow_tension(scene: Node, delta: float) -> void:
	var aim := 0.0
	var duel = scene.get("battle") if scene != null else null
	if duel is BattleManager and not duel.is_over():
		var each: int = duel.resist[BattleManager.PLAYER]
		aim = clampf(1.0 - float(duel.life[BattleManager.PLAYER] - each) / (TENSION_FROM * each), 0.0, 1.0)
	_tension = lerpf(_tension, aim, 1.0 - exp(-delta * 1.5))
	if _layers != null: # bumbo e arco grave entram, e a música continua nítida
		_layers.set_sync_stream_volume(1, linear_to_db(maxf(_tension, 0.001)))
		_filter.cutoff_hz = CLEAR
		_music.pitch_scale = 1.0
		return
	var eased := _tension * _tension
	_filter.cutoff_hz = exp(lerpf(log(CLEAR), log(MUFFLED), eased))
	_music.pitch_scale = 1.0 - 0.05 * eased
