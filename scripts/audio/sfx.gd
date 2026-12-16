class_name Sfx
extends Node

# Efeitos sonoros. Cada som tem variações gravadas em audio/<nome>_1.ogg, _2.ogg...
# e uma delas é sorteada a cada vez. Sem arquivo, o som é gerado por código.
# Também vale um único audio/<nome>.wav ou .ogg.
signal played(sound: StringName)

const RATE := 22050
const VOICES := 16 # um som longo não é cortado pelo seguinte
const VOLUME := { # em decibéis
	&"passar": -32.0, &"pegar": -23.0, &"baixar": -16.0, &"negado": -10.0, &"comprar": -9.0,
	&"queimar": -4.0, &"carimbo": -5.0, &"golpe": -2.0, &"derrubar": -6.0, &"apagar": -6.0,
	&"nitida": -9.0, &"vitoria": -13.0, &"derrota": -6.0, &"tapa": 0.0,
	&"coracao": -7.0, &"ataque": -12.0, &"virar": -14.0, &"caco": -14.0, &"recolher": -12.0, &"balanca": -16.0, &"mesa": -10.0,
	&"livro_abre": -10.0, &"livro_folhas": -11.0, &"livro_fecha": -13.0, &"livro_pousa": -17.0,
	&"agua": -22.0, &"pingo": -27.0, &"fogo": -15.0, &"labareda": -16.0,
	&"jardim": -14.0, &"florescer": -18.0, &"porao": -12.0, &"abrigo": -14.0,
}
const MAX_VARIANTS := 8
const HUSHES := {&"derrubar": 500} # por quantos milissegundos a música abaixa

static var hushed_until := 0 # até quando a música fica baixa (ver Ambience)

var _streams := {}
var _players: Array = []
var _next := 0
var _last_hover := 0
var _last_take := {} # som -> a variação que tocou por último
var _random := RandomNumberGenerator.new()


func _init() -> void:
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		player.bus = &"Efeitos"
		_players.append(player)
		add_child(player)


func play(sound: StringName, variation := 0.08) -> void:
	# Passar rápido por várias cartas não vira uma metralhadora de sons.
	if sound == &"passar":
		if Time.get_ticks_msec() - _last_hover < 110:
			return
		_last_hover = Time.get_ticks_msec()
	var player: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % VOICES
	var bank: Array = _bank(sound)
	var take := randi() % bank.size()
	if take == _last_take.get(sound, -1): # a mesma variação nunca toca duas vezes seguidas
		take = (take + 1) % bank.size()
	_last_take[sound] = take
	player.stream = bank[take]
	player.volume_db = VOLUME.get(sound, -6.0)
	player.pitch_scale = 1.0 + randf_range(-variation, variation)
	player.play()
	if HUSHES.has(sound):
		hush(HUSHES[sound])
	played.emit(sound)


# A música abre espaço por `ms` milissegundos.
static func hush(ms: int) -> void:
	hushed_until = maxi(hushed_until, Time.get_ticks_msec() + ms)


func stream(sound: StringName) -> AudioStream:
	var bank: Array = _bank(sound)
	return bank[0]


# Todas as variações de um som, carregadas uma vez.
func _bank(sound: StringName) -> Array:
	if _streams.has(sound):
		return _streams[sound]
	var found: Array = []
	for i in range(1, MAX_VARIANTS + 1):
		var path := "res://audio/%s_%d.ogg" % [sound, i]
		if ResourceLoader.exists(path):
			found.append(load(path))
	if found.is_empty():
		for extension in ["wav", "ogg"]:
			var path := "res://audio/%s.%s" % [sound, extension]
			if ResourceLoader.exists(path):
				found.append(load(path))
				break
	if found.is_empty():
		found.append(_make(sound))
	_streams[sound] = found
	return found


func _make(sound: StringName) -> AudioStreamWAV:
	_random.seed = hash(sound)
	match sound:
		&"passar": # toque quase imperceptível de papel
			return _noise(0.06, 0.14, 45.0, 90.0)
		&"pegar": # folha deslizando
			return _noise(0.13, 0.11, 20.0, 45.0)
		&"comprar":
			return _noise(0.22, 0.25, 9.0)
		&"baixar": # toque abafado de carta na madeira
			return _soft_tap(0.14, 130.0)
		&"tapa":
			return _hit(0.35, 70.0, 14.0, 0.7, 55.0)
		&"coracao": # duas pancadas graves
			return _render(0.6, func(t: float) -> float:
				var first := sin(TAU * 58.0 * t) * exp(-t * 20.0) * minf(t * 150.0, 1.0)
				var since := t - 0.24
				var second := 0.0 if since < 0.0 else sin(TAU * 48.0 * since) * exp(-since * 22.0) * minf(since * 150.0, 1.0) * 0.7
				return first + second)
		&"carimbo":
			return _hit(0.22, 105.0, 22.0, 0.35, 90.0)
		&"golpe":
			return _hit(0.28, 90.0, 17.0, 0.8, 30.0)
		&"derrubar":
			return _hit(0.5, 55.0, 8.0, 0.9, 12.0)
		&"negado":
			return _render(0.18, func(t: float) -> float:
				return signf(sin(TAU * 110.0 * t)) * (1.0 if fmod(t, 0.09) < 0.06 else 0.0) * 0.5)
		&"apagar": # papel rasgando
			return _render(0.45, func(t: float) -> float:
				var grain := 1.0 if _random.randf() < 0.35 else 0.15
				return _random.randf_range(-1.0, 1.0) * grain * sin(PI * t / 0.45))
		&"queimar": # chiado com estalos
			var low := [0.0]
			return _render(1.1, func(t: float) -> float:
				low[0] = lerpf(low[0], _random.randf_range(-1.0, 1.0), 0.12)
				var crackle := _random.randf_range(-1.0, 1.0) if _random.randf() < 0.012 else 0.0
				return (low[0] * 1.6 + crackle * 1.4) * minf(t * 12.0, 1.0) * (1.0 - t / 1.1))
		&"nitida": # sino que vai se abrindo
			return _notes([523.0, 659.0, 784.0, 1047.0], 0.09, 5.0)
		&"vitoria":
			return _notes([392.0, 523.0, 659.0, 784.0], 0.17, 3.0)
		&"derrota":
			return _notes([330.0, 294.0, 247.0, 165.0], 0.28, 2.5)
	return _noise(0.1, 0.3, 20.0)


# Ruído filtrado duas vezes: quanto menor o brilho, mais abafado.
func _noise(seconds: float, brightness: float, decay: float, attack := 200.0) -> AudioStreamWAV:
	var low := [0.0, 0.0]
	return _render(seconds, func(t: float) -> float:
		low[0] = lerpf(low[0], _random.randf_range(-1.0, 1.0), brightness)
		low[1] = lerpf(low[1], low[0], brightness * 2.0)
		return low[1] * exp(-t * decay) * minf(t * attack, 1.0))


# Batida curta e sem estalo agudo.
func _soft_tap(seconds: float, pitch: float) -> AudioStreamWAV:
	var low := [0.0]
	return _render(seconds, func(t: float) -> float:
		low[0] = lerpf(low[0], _random.randf_range(-1.0, 1.0), 0.18)
		return (sin(TAU * pitch * t) * exp(-t * 38.0) + low[0] * exp(-t * 55.0) * 0.8) * minf(t * 300.0, 1.0))


# Pancada: um grave que decai mais o estalo do contato.
func _hit(seconds: float, pitch: float, decay: float, slap: float, slap_decay: float) -> AudioStreamWAV:
	return _render(seconds, func(t: float) -> float:
		var body := sin(TAU * pitch * t * (1.0 - t * 0.6)) * exp(-t * decay)
		return body + _random.randf_range(-1.0, 1.0) * exp(-t * slap_decay) * slap)


func _notes(pitches: Array, gap: float, decay: float) -> AudioStreamWAV:
	return _render(gap * pitches.size() + 0.7, func(t: float) -> float:
		var sum := 0.0
		for i in pitches.size():
			var since := t - i * gap
			if since > 0.0:
				sum += (sin(TAU * pitches[i] * since) + 0.3 * sin(TAU * pitches[i] * 2.01 * since)) * exp(-since * decay) * minf(since * 120.0, 1.0)
		return sum)


# Calcula as amostras e normaliza o volume.
func _render(seconds: float, wave: Callable) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(RATE * seconds))
	var peak := 0.001
	for i in samples.size():
		samples[i] = wave.call(float(i) / RATE)
		peak = maxf(peak, absf(samples[i]))
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	var fade := int(RATE * 0.005)
	for i in samples.size():
		var tail := minf(float(samples.size() - i) / fade, 1.0)
		data.encode_s16(i * 2, int(samples[i] / peak * tail * 26000))
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = RATE
	sound.data = data
	return sound
