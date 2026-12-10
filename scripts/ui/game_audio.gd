class_name GameAudio
extends Node
## Quiet synthesized effects keep this playable without external audio dependencies.

var enabled = true:
	set(value):
		enabled = value
		for stream in atmosphere: stream.stream_paused = not enabled
var cache: Dictionary = {}
var voices: Array[AudioStreamPlayer] = []
var voice = 0
var atmosphere: Array[AudioStreamPlayer] = []
var atmosphere_index = 0
var atmosphere_cue = ""
var fade: Tween

func _ready() -> void:
	if DisplayServer.get_name() == "headless": return
	for i in range(10):
		var player = AudioStreamPlayer.new()
		player.volume_db = -15
		add_child(player)
		voices.append(player)
	for i in range(2):
		var layer = AudioStreamPlayer.new()
		layer.volume_db = -54
		add_child(layer)
		atmosphere.append(layer)

func _exit_tree() -> void:
	if fade != null: fade.kill()
	for player in voices + atmosphere: player.stop()

func ambient(region: String, phase: int = 1, weather: String = "") -> void:
	if atmosphere.is_empty(): return
	var cue = "shore" if region in ["sea","harbor","wetland"] else ("forest_air" if region in HabitatPlan.REGIONS else "town_air")
	if region in ["market","civic","ranch","home","harbor"]:
		cue = ["morning_air","town_air","evening_air","night_air"][clampi(phase,0,3)]
	if region=="home": cue = "home_rain" if weather in ["降雨","暴雨"] else "home_air"
	if cue == atmosphere_cue: return
	atmosphere_cue = cue
	if not cache.has(cue):
		var sound = _sound(cue)
		sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
		sound.loop_end = sound.data.size() / 2
		cache[cue] = sound
	var prior = atmosphere[atmosphere_index]
	atmosphere_index = 1-atmosphere_index
	var next = atmosphere[atmosphere_index]
	next.stream = cache[cue]
	next.volume_db = -54
	next.play()
	next.stream_paused = not enabled
	if fade != null and fade.is_running(): fade.kill()
	fade = create_tween().set_parallel()
	fade.tween_property(next,"volume_db",-25,1.0)
	fade.tween_property(prior,"volume_db",-54,1.0)
	fade.chain().tween_callback(prior.stop)

func play(cue: String, stage: int = 0) -> void:
	if not enabled or voices.is_empty():
		return
	if not cache.has(cue):
		cache[cue] = _sound(cue)
	var player = voices[voice % voices.size()]
	voice += 1
	player.stream = cache[cue]
	player.pitch_scale = [1.0, .94, 1.02, 1.14][clampi(stage, 0, 3)] * randf_range(.96, 1.04)
	player.play()

func _sound(cue: String) -> AudioStreamWAV:
	var lengths = {"step": 0.06, "click": 0.08, "coin": 0.35, "cut": 0.45, "reveal": 0.8, "error": 0.2,
		"parry":.46, "swing":.13, "hurt":.14, "peril":.34, "execution":.68, "hit":.16, "break":.38, "quake":.42, "charge":.25, "sonar":.72, "cannon":.45,
		"shore":3.0,"forest_air":3.0,"town_air":3.0,"morning_air":3.0,"evening_air":3.0,"night_air":3.0,"anvil":.58,"home_rain":3.0,"home_air":3.0,"pet":.31,"water_tap":.19}
	var length: float = lengths.get(cue, 0.1)
	var samples = int(length * 22050)
	var bytes = PackedByteArray()
	bytes.resize(samples * 2)
	var noise = RandomNumberGenerator.new()
	noise.seed = 537
	var low = 0.0
	var bright = 0.0
	for i in range(samples):
		var t = i / 22050.0
		var envelope = minf(t * 150, 1) * pow(1 - t / length, 2)
		var value = 0.0
		var white = noise.randf_range(-1.0, 1.0)
		low += (white - low) * lerpf(.11, .025, t / length)
		bright += (white - bright) * .42
		match cue:
			"step": value = noise.randf_range(-0.4, 0.4) + sin(TAU * 130 * t) * 0.3
			"cut": value = noise.randf_range(-0.5, 0.5) * (0.5 + 0.5 * sin(t * 67)) + sin(TAU * 180 * t) * 0.1
			"reveal": value = (sin(TAU * 523.25 * t) + sin(TAU * 659.25 * t) + sin(TAU * 783.99 * t)) * 0.22
			"coin": value = sin(TAU * (880 if t < 0.12 else 1174) * t) * 0.6
			"parry":
				value = (sin(TAU * 1480 * t) + .71 * sin(TAU * 2217 * t)) * .30 + sin(TAU * 3037 * t) * exp(-t * 22) * .2
			"execution", "break", "quake", "cannon":
				value = sin(TAU * (110 * t - 75 * t * t)) * .53 + (white - low) * exp(-t * 12) * .44
				if cue == "execution": value += sin(TAU * 1340 * t) * .22 * exp(-t * 3)
			"peril": value = sin(TAU * (850+t*1200) * t) * .5
			"swing": value = (bright - low) * 1.4 + sin(TAU * (1360 * t - 3100 * t * t)) * .23 * exp(-t * 24)
			"hit": value = sin(TAU * (160 * t - 370 * t * t)) * .64 + (white - bright) * .61 * exp(-t * 39)
			"charge": value = (sin(TAU * 942 * t) + .65 * sin(TAU * 1633 * t)) * .28
			"pet": value = .20*sin(TAU*(440*t+330*t*t))+.13*sin(TAU*(712*t-300*t*t))
			"water_tap": value = .28*sin(TAU*(980*t-900*t*t))+.14*(bright-low)
			"home_rain":
				envelope = .15 * minf(1.0,minf(t,length-t)*7)
				value = .58*low+.24*bright
			"home_air":
				envelope = .15 * minf(1.0,minf(t,length-t)*7)
				value = .47*low+.09*sin(TAU*206*t)*pow(maxf(0,sin(t*1.48)),7)
			"anvil": value = (sin(TAU*1292*t) + .5*sin(TAU*2106*t)) * .22 * exp(-fposmod(t,.27)*17)
			"sonar": value = sin(TAU * 1124 * t) * .45 * exp(-t * 5.4) + sin(TAU * 596 * t) * .16
			"shore", "forest_air", "town_air", "morning_air", "evening_air", "night_air":
				envelope = .14 * minf(1.0,minf(t,length-t)*7)
				var flow = .52+.32*sin(t*TAU/length)
				value = low*flow*(1.4 if cue=="shore" else .62)+bright*.10
				if cue == "forest_air": value += sin(TAU*(1490*t+sin(t*TAU/length)*.65))*.11*pow(maxf(0,sin(t*7)),8)
				if cue == "town_air": value += sin(TAU*75*t)*.12*flow
				if cue == "morning_air": value += sin(TAU*(1400*t+4.2*t*t))*.27*pow(maxf(0,sin(t*6)),8)
				if cue == "evening_air": value += .20*sin(TAU*396*t)*pow(maxf(0,sin(t*2.1)),6)
				if cue == "night_air": value += .11*sin(TAU*3170*t)*pow(maxf(0,sin(t*13)),14)
			"hurt": value = sin(TAU * 110 * t) * .5
			"error": value = sin(TAU * 196 * t) * 0.4
			_: value = sin(TAU * 660 * t) * 0.35
		bytes.encode_s16(i * 2, int(clampf(value * envelope, -1, 1) * 18000))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	stream.data = bytes
	return stream
