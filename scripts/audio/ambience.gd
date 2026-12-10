class_name Ambience
extends Node

# Música e ambiente, no canal "Musica": uma trilha por clima (calma no mapa e na loja, tensa na batalha)
# A trilha troca sozinha conforme a cena atual.
const CALM := "res://audio/musica_calma.ogg"
const TENSE := "res://audio/musica_batalha.ogg"
const MUSIC_DB := -17.0
const FADE := 1.6

var _music := AudioStreamPlayer.new()
var _current := ""
var _tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music.bus = &"Musica"
	add_child(_music)
	_music.volume_db = -60.0


func _process(_delta: float) -> void:
	var scene := get_tree().current_scene
	var wanted := CALM
	if scene != null and scene.scene_file_path.contains("battle"):
		wanted = TENSE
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
