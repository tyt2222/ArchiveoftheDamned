class_name AmbientLoop
extends AudioStreamPlayer

# Som de fundo de um terreno: repete e acompanha o quanto ele já tomou a mesa.
var _full_db: float


func _init(sound: AudioStreamOggVorbis, full_db: float) -> void:
	sound.loop = true
	stream = sound
	bus = &"Efeitos"
	_full_db = full_db


# `amount` vai de 0 (calado) a 1 (no volume cheio).
func follow(amount: float) -> void:
	if amount <= 0.0:
		stop()
		return
	volume_db = _full_db + linear_to_db(amount)
	if not playing:
		play()
