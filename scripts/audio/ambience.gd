class_name Ambience
extends Node

# Música e ambiente, no canal "Musica": uma trilha por clima (calma no mapa e na loja, tensa na batalha)
# A trilha troca sozinha conforme a cena atual.
const CALM := "res://audio/musica_calma.ogg"
const TENSE := "res://audio/musica_batalha.ogg"
const MUSIC_DB := -17.0
const FADE := 1.6
const CLEAR := 20500.0 # corte do filtro sem tensão: o som passa inteiro
const MUFFLED := 1500.0 # com o monte quase no fim, a música soa como se viesse de outro cômodo
const TENSION_FROM := 6 # com tantas cartas no monte ou menos, a tensão começa a subir
const LIMIT_DB := -1.0

var _tension := 0.0
var _filter: AudioEffectLowPassFilter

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


func _process(delta: float) -> void:
	var scene := get_tree().current_scene
	_follow_tension(scene.duel() if scene != null and scene.has_method("duel") else scene, delta)
	var wanted := CALM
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
		_music.stream = _looped(path)
		_music.play())
	_tween.tween_property(_music, "volume_db", MUSIC_DB, FADE)


func _looped(path: String) -> AudioStream:
	var stream: AudioStream = load(path)
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	return stream


# Quanto menos cartas no monte, mais abafada e lenta fica a música: o perigo se ouve antes de se ler.
func _follow_tension(scene: Node, delta: float) -> void:
	var aim := 0.0
	var duel = scene.get("battle") if scene != null else null
	if duel is BattleManager and not duel.is_over():
		var left: int = duel.decks[BattleManager.PLAYER].size()
		aim = clampf(1.0 - float(left) / TENSION_FROM, 0.0, 1.0)
	_tension = lerpf(_tension, aim, 1.0 - exp(-delta * 1.5))
	var eased := _tension * _tension
	_filter.cutoff_hz = exp(lerpf(log(CLEAR), log(MUFFLED), eased))
	_music.pitch_scale = 1.0 - 0.05 * eased
