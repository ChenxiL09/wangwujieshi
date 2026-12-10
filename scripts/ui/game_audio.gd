class_name GameAudio
extends Node
## Quiet synthesized effects keep this playable without external audio dependencies.

var enabled = true
var cache: Dictionary = {}
var voices: Array[AudioStreamPlayer] = []
var voice = 0

func _ready() -> void:
	for i in range(4):
		var player = AudioStreamPlayer.new()
		player.volume_db = -20
		add_child(player)
		voices.append(player)

func play(cue: String) -> void:
	if not enabled or voices.is_empty():
		return
	if not cache.has(cue):
		cache[cue] = _sound(cue)
	var player = voices[voice % voices.size()]
	voice += 1
	player.stream = cache[cue]
	player.play()

func _sound(cue: String) -> AudioStreamWAV:
	var lengths = {"step": 0.06, "click": 0.08, "coin": 0.35, "cut": 0.45, "reveal": 0.8, "error": 0.2, "parry": .22, "swing": .09, "hurt": .12, "peril": .35, "execution": .45}
	var length: float = lengths.get(cue, 0.1)
	var samples = int(length * 22050)
	var bytes = PackedByteArray()
	bytes.resize(samples * 2)
	var noise = RandomNumberGenerator.new()
	noise.seed = 537
	for i in range(samples):
		var t = i / 22050.0
		var envelope = minf(t * 150, 1) * pow(1 - t / length, 2)
		var value = 0.0
		match cue:
			"step": value = noise.randf_range(-0.4, 0.4) + sin(TAU * 130 * t) * 0.3
			"cut": value = noise.randf_range(-0.5, 0.5) * (0.5 + 0.5 * sin(t * 67)) + sin(TAU * 180 * t) * 0.1
			"reveal": value = (sin(TAU * 523.25 * t) + sin(TAU * 659.25 * t) + sin(TAU * 783.99 * t)) * 0.22
			"coin": value = sin(TAU * (880 if t < 0.12 else 1174) * t) * 0.6
			"parry", "execution": value = sin(TAU * 1700 * t) * .45 + noise.randf_range(-.25,.25)
			"peril": value = sin(TAU * (850+t*1200) * t) * .5
			"swing": value = noise.randf_range(-.4,.4)
			"hurt": value = sin(TAU * 110 * t) * .5
			"error": value = sin(TAU * 196 * t) * 0.4
			_: value = sin(TAU * 660 * t) * 0.35
		bytes.encode_s16(i * 2, int(clampf(value * envelope, -1, 1) * 18000))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	stream.data = bytes
	return stream
