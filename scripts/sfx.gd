extends Node

const SAMPLE_RATE := 22050
const EVENTS: Array[StringName] = [
	&"fire",
	&"shield_break",
	&"armor_hit",
	&"explode",
	&"wall_hit",
	&"pickup",
	&"base_destroyed",
	&"stage_start",
	&"stage_clear",
	&"game_over",
	&"victory",
	&"hit_light",
	&"kill_light",
	&"hit_boss",
	&"hit_super",
	&"kill_heavy",
	&"blast",
]

var play_counts: Dictionary = {}
var _players: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_sounds()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("mute"):
		toggle_mute()

func toggle_mute() -> void:
	AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))

func play(event: StringName) -> void:
	if _players.has(event):
		play_counts[event] = int(play_counts.get(event, 0)) + 1
		(_players[event] as AudioStreamPlayer).play()

func has_event(event: StringName) -> bool:
	return _players.has(event)

func get_stream(event: StringName) -> AudioStreamWAV:
	if not _players.has(event):
		return null
	return (_players[event] as AudioStreamPlayer).stream as AudioStreamWAV

func _build_sounds() -> void:
	_register(&"fire", _make_sweep(680.0, 220.0, 0.08, 0.35, false))
	_register(&"shield_break", _make_sweep(1100.0, 420.0, 0.14, 0.4, true))
	_register(&"armor_hit", _make_sweep(300.0, 190.0, 0.07, 0.35, false))
	_register(&"explode", _make_sweep(160.0, 48.0, 0.28, 0.5, true))
	_register(&"wall_hit", _make_sweep(240.0, 120.0, 0.06, 0.3, true))
	_register(&"pickup", _make_notes([523.25, 659.25, 783.99, 1046.5], 0.06, 0.35))
	_register(&"base_destroyed", _make_sweep(130.0, 32.0, 0.55, 0.55, true))
	_register(&"stage_start", _make_notes([392.0, 523.25, 659.25, 783.99], 0.11, 0.35))
	_register(&"stage_clear", _make_notes([523.25, 659.25, 783.99, 1046.5, 1318.5], 0.1, 0.38))
	_register(&"game_over", _make_notes([392.0, 349.23, 311.13, 261.63], 0.16, 0.4))
	_register(&"victory", _make_notes([523.25, 659.25, 783.99, 1046.5, 783.99, 1046.5, 1318.5], 0.11, 0.4))
	_register(&"hit_light", _make_sweep(900.0, 500.0, 0.05, 0.3, false))
	_register(&"kill_light", _make_sweep(220.0, 90.0, 0.16, 0.42, true))
	_register(&"hit_boss", _make_sweep(260.0, 150.0, 0.09, 0.42, true))
	_register(&"hit_super", _make_sweep(520.0, 140.0, 0.12, 0.45, true))
	_register(&"kill_heavy", _make_sweep(140.0, 40.0, 0.4, 0.55, true))
	_register(&"blast", _make_sweep(110.0, 28.0, 0.6, 0.6, true))

func _register(event: StringName, stream: AudioStreamWAV) -> void:
	var player := AudioStreamPlayer.new()
	player.name = String(event)
	player.stream = stream
	player.max_polyphony = 4
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(player)
	_players[event] = player

func _make_sweep(freq_start: float, freq_end: float, duration: float, volume: float, with_noise: bool) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(freq_start * 100.0 + freq_end)
	var phase := 0.0
	for i in count:
		var t := float(i) / float(maxi(1, count - 1))
		var freq := lerpf(freq_start, freq_end, t)
		phase += freq / float(SAMPLE_RATE)
		var sq := 1.0 if fposmod(phase, 1.0) < 0.5 else -1.0
		var sample := sq
		if with_noise:
			sample = sq * 0.45 + rng.randf_range(-1.0, 1.0) * 0.55
		var env := 1.0 - t
		var val := clampi(int(sample * env * volume * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, val)
	return _wrap_wav(data)

func _make_notes(freqs: Array[float], note_dur: float, volume: float) -> AudioStreamWAV:
	var per_note := int(SAMPLE_RATE * note_dur)
	var total := per_note * freqs.size()
	var data := PackedByteArray()
	data.resize(total * 2)
	for n in freqs.size():
		var freq := freqs[n]
		var phase := 0.0
		for i in per_note:
			var t := float(i) / float(maxi(1, per_note - 1))
			phase += freq / float(SAMPLE_RATE)
			var sq := 1.0 if fposmod(phase, 1.0) < 0.5 else -1.0
			var env := 1.0 - t * 0.65
			var val := clampi(int(sq * env * volume * 32767.0), -32768, 32767)
			data.encode_s16((n * per_note + i) * 2, val)
	return _wrap_wav(data)

func _wrap_wav(data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
