extends Node

const SAMPLE_RATE := 22050
var _player: AudioStreamPlayer
var _music_player: AudioStreamPlayer

func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.name = "GeneratedSfxPlayer"
	_player.volume_db = -16.0
	add_child(_player)
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "GeneratedAmbientMusic"
	_music_player.volume_db = -20.0
	_music_player.stream = _make_ambient_music()
	add_child(_music_player)
	_music_player.play()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		if _music_player != null:
			_music_player.stop()
			_music_player.stream = null
		if _player != null:
			_player.stop()
			_player.stream = null

func _make_ambient_music() -> AudioStreamWAV:
	# Original, sample-free ambient bed: a slow four-chord pad generated at runtime.
	var chords := [
		[110.0, 164.81, 220.0, 261.63],
		[87.31, 130.81, 174.61, 220.0],
		[130.81, 196.0, 261.63, 329.63],
		[98.0, 146.83, 196.0, 246.94]
	]
	var section_duration := 3.0
	var duration := section_duration * float(chords.size())
	var frame_count := roundi(SAMPLE_RATE * duration)
	var samples := PackedByteArray()
	samples.resize(frame_count * 2)
	var phases := [0.0, 0.0, 0.0, 0.0]
	for index in range(frame_count):
		var time := float(index) / float(SAMPLE_RATE)
		var section := mini(chords.size() - 1, floori(time / section_duration))
		var section_time := fmod(time, section_duration)
		var blend := clampf((section_time - (section_duration - 0.55)) / 0.55, 0.0, 1.0)
		blend = blend * blend * (3.0 - 2.0 * blend)
		var current_chord: Array = chords[section]
		var next_chord: Array = chords[(section + 1) % chords.size()]
		var value := 0.0
		for voice in range(4):
			var frequency := lerpf(float(current_chord[voice]), float(next_chord[voice]), blend)
			phases[voice] = fmod(float(phases[voice]) + TAU * frequency / float(SAMPLE_RATE), TAU)
			value += sin(float(phases[voice]) + float(voice) * 0.37) * (0.48 if voice == 0 else 0.22)
		var edge_fade := clampf(minf(time, duration - time) / 0.16, 0.0, 1.0)
		var slow_pulse := 0.78 + 0.22 * sin(TAU * time / 9.0)
		var sample := value * 0.12 * edge_fade * slow_pulse
		var pcm := clampi(roundi(sample * 32767.0), -32768, 32767)
		samples[index * 2] = pcm & 0xFF
		samples[index * 2 + 1] = (pcm >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = frame_count
	stream.data = samples
	return stream

func play(sound_name: String) -> void:
	if _player == null:
		return
	var start_frequency := 620.0
	var end_frequency := 620.0
	var duration := 0.045
	match sound_name:
		"click":
			start_frequency = 720.0
			end_frequency = 540.0
			duration = 0.035
		"recruit":
			start_frequency = 420.0
			end_frequency = 760.0
			duration = 0.16
		"war":
			start_frequency = 190.0
			end_frequency = 105.0
			duration = 0.24
		"peace":
			start_frequency = 520.0
			end_frequency = 880.0
			duration = 0.22
		_:
			return
	var stream := _make_tone(start_frequency, end_frequency, duration)
	_player.stop()
	_player.stream = stream
	_player.play()

func _make_tone(start_frequency: float, end_frequency: float, duration: float) -> AudioStreamWAV:
	var frame_count := maxi(1, roundi(SAMPLE_RATE * duration))
	var samples := PackedByteArray()
	samples.resize(frame_count * 2)
	var phase := 0.0
	for index in range(frame_count):
		var progress := float(index) / float(frame_count)
		var frequency := lerpf(start_frequency, end_frequency, progress)
		phase += TAU * frequency / float(SAMPLE_RATE)
		var attack := clampf(progress / 0.08, 0.0, 1.0)
		var release := clampf((1.0 - progress) / 0.22, 0.0, 1.0)
		var envelope := minf(attack, release)
		var sample := sin(phase) * envelope * 0.18
		var value := clampi(roundi(sample * 32767.0), -32768, 32767)
		samples[index * 2] = value & 0xFF
		samples[index * 2 + 1] = (value >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = samples
	return stream
