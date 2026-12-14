extends Node

const SAMPLE_RATE := 22050
var _player: AudioStreamPlayer

func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.name = "GeneratedSfxPlayer"
	_player.volume_db = -16.0
	add_child(_player)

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
