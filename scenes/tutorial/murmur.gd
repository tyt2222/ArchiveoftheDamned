class_name Murmur
extends AudioStreamPlayer

# Voz de murmúrio feita por código: sílabas curtas com timbre de vogal.
# A voz 0 é a do tutorial (grave e sempre igual); de 1 a 6 são as dos duelos.
const TUTORIAL := 0
const DUEL_VOICES := 6
const RATE := 22050
const VOWELS := [[730.0, 1090.0], [530.0, 1840.0], [390.0, 1990.0], [570.0, 840.0], [440.0, 1020.0]]
const MAX_HARMONICS := 24
# pitch: grave/agudo; scale: tamanho da garganta; length: sílaba curta ou arrastada;
# rough: ruído de voz rouca; odd: só harmônicos ímpares (nasal); wobble: quanto o tom varia.
const PRESETS := [
	{"pitch": 62.0, "scale": 0.8, "length": 0.15, "rough": 0.0, "odd": false, "wobble": 0.04, "db": -4.0},
	{"pitch": 105.0, "scale": 1.0, "length": 0.11, "rough": 0.0, "odd": false, "wobble": 0.17, "db": -6.0},
	{"pitch": 150.0, "scale": 1.15, "length": 0.085, "rough": 0.0, "odd": false, "wobble": 0.2, "db": -7.0},
	{"pitch": 82.0, "scale": 0.92, "length": 0.125, "rough": 0.4, "odd": false, "wobble": 0.12, "db": -6.0},
	{"pitch": 195.0, "scale": 1.3, "length": 0.075, "rough": 0.0, "odd": false, "wobble": 0.22, "db": -8.0},
	{"pitch": 122.0, "scale": 0.85, "length": 0.1, "rough": 0.1, "odd": true, "wobble": 0.15, "db": -6.0},
	{"pitch": 228.0, "scale": 1.18, "length": 0.14, "rough": 0.07, "odd": false, "wobble": 0.09, "db": -9.0}, # mulher, sem pressa
]

# -1 até alguém escolher: então fala com a voz 1.
var voice := -1:
	set(value):
		voice = clampi(value, 0, PRESETS.size() - 1)
		_build()

var _syllables: Array = []


func _init() -> void:
	bus = &"Voz"


func speak() -> void:
	if _syllables.is_empty():
		voice = 1
	var wobble: float = PRESETS[voice]["wobble"]
	stream = _syllables.pick_random()
	pitch_scale = randf_range(1.0 - wobble, 1.0 + wobble)
	play()


func _build() -> void:
	_syllables.clear()
	volume_db = PRESETS[voice]["db"]
	for formants in VOWELS:
		_syllables.append(_make_syllable(formants, PRESETS[voice]))


# Soma de harmônicos, reforçados perto das duas ressonâncias da vogal.
func _make_syllable(formants: Array, preset: Dictionary) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(RATE * float(preset["length"])))
	var pitch: float = preset["pitch"]
	var scale: float = preset["scale"]
	var peak := 0.001
	for harmonic in range(1, MAX_HARMONICS + 1):
		if preset["odd"] and harmonic % 2 == 0:
			continue
		var frequency := pitch * harmonic
		var gain := 0.04 / harmonic
		for formant in formants:
			gain += exp(-pow((frequency - formant * scale) / (140.0 * scale), 2.0)) * 0.5
		for i in samples.size():
			samples[i] += sin(TAU * frequency * i / RATE) * gain
	for i in samples.size():
		peak = maxf(peak, absf(samples[i]))
	var rough: float = preset["rough"]
	for i in samples.size():
		var envelope := sin(PI * i / samples.size())
		samples[i] = (samples[i] + (randf() * 2.0 - 1.0) * rough * peak * 0.5) * envelope * envelope
	peak = 0.001
	for i in samples.size():
		peak = maxf(peak, absf(samples[i]))
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(samples[i] / peak * 20000))
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = RATE
	sound.data = data
	return sound
