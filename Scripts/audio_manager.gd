extends Node

const SAMPLE_RATE := 22050
var _music_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var _music_started := false

func _ready() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "OriginalMusic"
	_music_player.volume_db = -19.0
	add_child(_music_player)
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "OriginalSFX"
	_sfx_player.volume_db = -7.0
	add_child(_sfx_player)
	_music_player.stream = _build_music_loop()

func start_music() -> void:
	if _music_player == null or _music_started:
		return
	_music_started = true
	_music_player.play()

func stop_music() -> void:
	if _music_player != null:
		_music_player.stop()
	_music_started = false

func play_sfx(kind: String) -> void:
	if _sfx_player == null:
		return
	var stream: AudioStreamWAV
	match kind:
		"click":
			stream = _build_tone([740.0], 0.055, 0.20)
		"recruit":
			stream = _build_tone([440.0, 660.0, 880.0], 0.24, 0.22)
		"war":
			stream = _build_tone([110.0, 146.8, 196.0], 0.42, 0.28)
		"peace":
			stream = _build_tone([523.25, 659.25, 783.99], 0.38, 0.20)
		_:
			return
	_sfx_player.stop()
	_sfx_player.stream = stream
	_sfx_player.play()

func _build_tone(frequencies: Array, duration: float, amplitude: float) -> AudioStreamWAV:
	var frames := maxi(1, roundi(SAMPLE_RATE * duration))
	var bytes := PackedByteArray()
	bytes.resize(frames * 2)
	for i in range(frames):
		var t := float(i) / SAMPLE_RATE
		var envelope := minf(1.0, float(i) / 180.0) * pow(maxf(0.0, 1.0 - float(i) / frames), 1.7)
		var sample := 0.0
		for f in frequencies:
			sample += sin(TAU * float(f) * t) / maxf(1.0, float(frequencies.size()))
		var value := clampi(roundi(sample * envelope * amplitude * 32767.0), -32767, 32767)
		var unsigned_value := value if value >= 0 else 65536 + value
		bytes[i * 2] = unsigned_value & 255
		bytes[i * 2 + 1] = (unsigned_value >> 8) & 255
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav

func _build_music_loop() -> AudioStreamWAV:
	# Original algorithmic ambient cue: four slow minor/major-7 chords, no external samples.
	var progression := [
		[110.0, 164.81, 220.0, 261.63],
		[87.31, 130.81, 174.61, 220.0],
		[98.0, 146.83, 196.0, 246.94],
		[73.42, 110.0, 146.83, 185.0]
	]
	var duration := 16.0
	var frames := roundi(SAMPLE_RATE * duration)
	var bytes := PackedByteArray()
	bytes.resize(frames * 2)
	for i in range(frames):
		var t := float(i) / SAMPLE_RATE
		var chord_index := posmod(floori(t / 4.0), progression.size())
		var local_t := fposmod(t, 4.0)
		var fade_in := minf(1.0, local_t / 0.65)
		var fade_out := minf(1.0, (4.0 - local_t) / 0.65)
		var envelope := minf(fade_in, fade_out)
		var sample := 0.0
		for note_index in range(progression[chord_index].size()):
			var frequency: float = progression[chord_index][note_index]
			var slow_modulation := 0.92 + 0.08 * sin(TAU * (0.07 + note_index * 0.013) * t)
			sample += sin(TAU * frequency * t) * slow_modulation * (0.55 if note_index == 0 else 0.22)
			sample += sin(TAU * frequency * 2.0 * t) * 0.035
		sample = clampf(sample * envelope * 0.075, -0.8, 0.8)
		var value := clampi(roundi(sample * 32767.0), -32767, 32767)
		var unsigned_value := value if value >= 0 else 65536 + value
		bytes[i * 2] = unsigned_value & 255
		bytes[i * 2 + 1] = (unsigned_value >> 8) & 255
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = frames
	return wav
