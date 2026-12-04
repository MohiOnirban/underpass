extends Node3D
## Offline procedural sound. Every clip uses oscillators and seeded noise.

const RATE := 22050
const SILENCE := -55.0
const CLIPS := {
	"step": [0.22, 69.0, 0.67, 0.13], "sprint": [0.24, 70.0, 0.62, 0.17],
	"kick": [0.32, 117.0, 0.42, 0.36], "return": [0.33, 143.0, 0.38, 0.32],
	"select": [0.09, 415.0, 0.18, 0.18], "click": [0.14, 233.0, 0.42, 0.25],
	"door": [0.96, 90.0, 0.72, 0.41], "pickup": [0.27, 368.0, 0.50, 0.31],
	"shot": [0.47, 90.0, 0.95, 0.81], "threat": [1.10, 70.0, 0.76, 0.44],
	"shade": [1.80, 52.0, 0.67, 0.44], "hum": [0.85, 50.0, 0.31, 0.34],
	"alarm": [1.10, 182.0, 0.26, 0.40], "hit": [0.31, 62.0, 0.73, 0.36],
	"knock": [0.34, 104.0, 0.48, 0.35], "board": [0.20, 539.0, 0.40, 0.24],
	"voice": [0.17, 123.0, 0.14, 0.05], "clear": [1.32, 221.0, 0.12, 0.30],
	"breath": [0.93, 86.0, 0.84, 0.17], "rumble": [2.75, 38.0, 0.71, 0.61],
	"drip": [0.52, 654.0, 0.08, 0.18], "metal": [1.02, 148.0, 0.45, 0.40],
	"wind": [2.10, 100.0, 0.81, 0.21],
	"three_knocks": [1.14, 103.0, 0.48, 0.50],
	"hatch_knocks": [2.70, 103.0, 0.48, 0.50],
	"ivo_call": [1.24, 164.0, 0.04, 0.36], "mimic": [1.24, 164.0, 0.22, 0.46],
}

var clips: Dictionary = {}
var room_beds: Array[AudioStreamPlayer] = []
var ears := AudioStreamPlayer.new()
var spatial_pool: Array[AudioStreamPlayer3D] = []
var flat_pool: Array[AudioStreamPlayer] = []
var next_spatial := 0
var next_flat := 0
var ambient_delay := 1.2
var ambient_count := 0
var time_alarm := 0.0
var has_audio_output := false
var stopping := false
var pitch_rng := RandomNumberGenerator.new()

func _ready() -> void:
	name = "PassageSound"
	has_audio_output = DisplayServer.get_name() != "headless"
	pitch_rng.seed = 1414
	for id: String in CLIPS:
		clips[id] = _make_clip(id)
	for type in range(3):
		var bed := AudioStreamPlayer.new()
		bed.stream = _make_bed(type)
		bed.volume_db = SILENCE
		add_child(bed)
		if has_audio_output:
			bed.play()
		room_beds.append(bed)
	for index in range(8):
		var flat := AudioStreamPlayer.new()
		flat.volume_db = -7.0
		add_child(flat)
		flat_pool.append(flat)
		var source := AudioStreamPlayer3D.new()
		source.unit_size = 5.0
		source.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		source.attenuation_filter_cutoff_hz = 3200
		source.max_distance = 30
		source.volume_db = -4.0
		add_child(source)
		spatial_pool.append(source)
	add_child(ears)
	ears.volume_db = -9
	Run.sound.connect(_cue)
	Run.chapter_changed.connect(_chapter)
	Run.restored.connect(_reset_clock)

func _exit_tree() -> void:
	stop_audio()

func stop_audio() -> void:
	stopping = true
	for bank in [room_beds, spatial_pool, flat_pool, [ears]]:
		for source in bank:
			source.stop()
			source.stream = null
	clips.clear()

func _reset_clock() -> void:
	ambient_delay = 0.45
	ambient_count = 0
	time_alarm = 0.0

func _chapter(_number: int) -> void:
	_reset_clock()

func _cue(id: String, at: Vector3) -> void:
	if stopping or not clips.has(id):
		return
	var sample_id := "hatch_knocks" if id == "three_knocks" and Run.chapter == 1 else id
	var wave: AudioStreamWAV = clips[sample_id]
	var pitch := pitch_rng.randf_range(0.87, 1.13) if id in ["step", "sprint", "board", "voice", "knock", "drip"] else 1.0
	if at != Vector3.INF:
		var source := spatial_pool[next_spatial]
		next_spatial = (next_spatial + 1) % spatial_pool.size()
		source.global_position = at
		source.pitch_scale = pitch
		source.stream = wave
		if has_audio_output:
			source.play()
	else:
		var source := flat_pool[next_flat]
		next_flat = (next_flat + 1) % flat_pool.size()
		source.pitch_scale = pitch
		source.volume_db = -11 if id in ["knock", "select", "click", "voice"] else -6
		source.stream = wave
		if has_audio_output:
			source.play()

func _process(delta: float) -> void:
	if stopping:
		return
	var in_title := Run.mode == "menu" or Run.mode == "credits" or (Run.mode == "settings" and Run.settings_return == "menu")
	var quiet := in_title or Run.mode in ["pause", "settings", "dead"]
	var bed_type := 0
	if not in_title and Run.chapter in [2, 3, 7]:
		bed_type = 1
	elif not in_title and Run.chapter in [4, 5, 6]:
		bed_type = 2
	for index in range(room_beds.size()):
		var destination := -20.0 if index == bed_type else SILENCE
		if quiet and index == bed_type:
			destination -= 8.0
		room_beds[index].volume_db = move_toward(room_beds[index].volume_db, destination, delta * 19.0)
	if Run.mode != "play" and not (Run.mode == "panel" and Run.chapter == 6):
		return
	_tick_scene_audio(delta)

func _tick_scene_audio(delta: float) -> void:
	ambient_delay -= delta
	if Run.chapter == 6 and Run.remaining < 37.0:
		time_alarm -= delta
		if time_alarm <= 0.0:
			_cue("alarm", Vector3.INF)
			time_alarm = 2.4 if Run.remaining < 15.0 else 5.8
	if ambient_delay > 0.0:
		return
	ambient_count += 1
	match Run.chapter:
		1:
			if ambient_count % 2 == 1:
				_play_at("rumble", Vector3(-2, 4, 24))
			else:
				_play_at("metal", Vector3(2, 3, 25))
			ambient_delay = 4.1 + pitch_rng.randf() * 4.2
		2, 3:
			_play_at("drip", Vector3(-4, 2, 3))
			ambient_delay = 12.0 + pitch_rng.randf() * 7.0
		4:
			var deeper := Vector3(10.5, 0.9, -7.0)
			if ambient_count % 4 == 3:
				_play_at("breath", deeper)
			else:
				_play_at("knock", deeper - Vector3(minf(4.0, float(ambient_count)), 0, 0))
			ambient_delay = 1.1 if ambient_count % 5 in [1, 2] else 5.5
		5:
			_play_at("metal", Vector3(0.5, 2.9, -23.0))
			ambient_delay = 7.2
		6:
			_play_at("metal", Vector3(0.8, 1.2, -17.4))
			ambient_delay = 4.2
		7:
			_play_at("wind", Vector3(0, 4, -26))
			ambient_delay = 8.6

func _play_at(id: String, location: Vector3) -> void:
	Run.sfx(id, location)
	# The street is heard faintly even before the 3D camera nears the stairs.
	if has_audio_output and (Run.chapter == 1 or Run.chapter == 6):
		ears.stream = clips[id]
		ears.volume_db = -16.0 if Run.chapter == 1 else -24.0
		ears.play()

func _make_clip(id: String) -> AudioStreamWAV:
	var spec: Array = CLIPS[id]
	var length: float = spec[0]
	var frequency: float = spec[1]
	var texture: float = spec[2]
	var volume: float = spec[3]
	var count := roundi(length * RATE)
	var frames := PackedByteArray()
	frames.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id) + 4014
	var smooth := 0.0
	var rough := 0.0
	for index in range(count):
		var position := float(index) / count
		var second := float(index) / RATE
		var grit := rng.randf_range(-1.0, 1.0)
		smooth = lerpf(smooth, grit, 0.042)
		rough = lerpf(rough, grit, 0.35)
		var decay := pow(1.0 - position, 3.1) * minf(1.0, second * 500.0)
		var angle := TAU * frequency * second * (1.0 - 0.42 * position)
		var tone := sin(angle) * 0.52 + sin(angle * 2.71) * 0.19
		var noise := smooth * 2.3 + rough * 0.25
		if id in ["door", "wind", "breath", "hum", "shade", "rumble"]:
			decay = sin(PI * position) * (0.6 + 0.4 * sin(TAU * position * 2.0))
			tone *= sin(TAU * position * 3.5) * 0.35 + 0.65
			noise = smooth * 2.9 + rough * 0.11
		elif id in ["three_knocks","hatch_knocks"]:
			# A pair close together and a third, slightly delayed, across the tiles.
			var measure := second - 1.50 if id == "hatch_knocks" and second >= 1.5 else second
			var since := measure - 0.07
			if measure >= 0.63: since = measure - 0.63
			elif measure >= 0.26: since = measure - 0.26
			decay = 0.0 if since < 0.0 else exp(-since * 23.0) * minf(1.0, since * 510.0)
			tone = 0.72 * sin(TAU * 109.0 * since) + 0.20 * sin(TAU * 246.0 * since)
		elif id in ["ivo_call", "mimic"]:
			# The same four syllable contours accompany the caption. The echo loses its upper harmonics.
			var syllable := 0
			if second >= 0.76: syllable = 3
			elif second >= 0.58: syllable = 2
			elif second >= 0.32: syllable = 1
			var start: float = [0.04,0.32,0.58,0.76][syllable]
			var width: float = [0.22,0.21,0.12,0.37][syllable]
			var phase := clampf((second-start)/width,0.0,1.0)
			var pitch: float = [176.0,188.0,162.0,147.0][syllable]
			if id == "mimic": pitch *= 0.88
			var fundamental := TAU * pitch * (second-start)
			decay = pow(maxf(0.0,sin(phase * PI)), 1.6)
			tone = 0.68 * sin(fundamental) + 0.16 * sin(fundamental * 3.0) + 0.09 * sin(fundamental * 5.0)
			if id == "mimic": tone *= 0.80 + 0.18 * cos(37.0 * second)
		elif id == "shot":
			noise = smooth * 1.9 + grit * 1.05 * exp(-second * 22)
		elif id == "alarm":
			decay *= 0.38 + 0.62 * stepify_pulse(position)
		elif id == "clear":
			tone = 0.43 * sin(TAU * 220 * second) + 0.32 * sin(TAU * 329.63 * second) + 0.18 * sin(TAU * 440 * second)
		var sample := clampf(lerpf(tone, noise, texture) * volume * decay, -0.94, 0.94)
		frames.encode_s16(index * 2, roundi(sample * 32767))
	return _stream(frames)

func stepify_pulse(position: float) -> float:
	return 1.0 if sin(TAU * position * 3) > 0 else 0.0

func _make_bed(type: int) -> AudioStreamWAV:
	var count := RATE * 8
	var frames := PackedByteArray()
	frames.resize(count * 2)
	for index in range(count):
		var phase := TAU * float(index) / count
		var breath := (0.62 + 0.21 * sin(phase * 2.0) + 0.17 * cos(phase * 3.0))
		var noise := (sin(phase * 1143) + 0.7 * sin(phase * 813) + 0.7 * sin(phase * 951)) * 0.027
		var base := sin(phase * (307 + type * 23)) * 0.18 + sin(phase * (462 + type * 12)) * 0.075
		var harmonic := sin(phase * 592 + sin(phase * 7.0)) * 0.053
		var frame := (base + noise + harmonic) * breath
		frames.encode_s16(index * 2, roundi(frame * 32767))
	var loop := _stream(frames)
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = count
	return loop

func _stream(frames: PackedByteArray) -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	wave.mix_rate = RATE
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.data = frames
	return wave
