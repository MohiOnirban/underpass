extends Node3D
## Playback for the baked combat foley. Story audio remains owned by Soundscape.

const DIRECTORY := "res://ui/combat_foley/"
const MIX_BUS := &"CombatFoley"
const INAUDIBLE_DB := -72.0
const PORTALS := [Vector3(-2.0, 4.0, -27.0), Vector3(2.0, 4.0, 27.0)]
const FOOT_SURFACES := ["stair","deck","street"]
const WEAPONS := ["hands", "knife", "baton"]
const WEAPON_CUES := ["swing", "equip", "pickup", "drop", "hit", "block", "parry", "counter", "guard_break"]
enum { TAKES, GAIN, PITCH_VARIATION, PRIORITY }

# Each entry defines take count, gain in dB, maximum pitch deviation, and voice priority.
const CUES := {
	"step": [4, -14.0, 0.055, 0],
	"sprint": [4, -11.0, 0.052, 0],
	"windup": [3, -17.0, 0.033, 1],
	"swing": [2, -14.0, 0.035, 1],
	"guard": [2, -23.0, 0.045, 0],
	"dodge": [3, -12.0, 0.044, 1],
	"evade": [2, -14.0, 0.038, 1],
	"tired": [3, -16.0, 0.036, 1],
	"hit": [2, -8.0, 0.044, 2],
	"block": [2, -11.0, 0.039, 2],
	"parry": [2, -8.5, 0.029, 2],
	"counter": [2, -6.5, 0.033, 2],
	"guard_break": [2, -8.0, 0.044, 2],
	"down": [3, -9.0, 0.041, 2],
	"equip": [2, -17.0, 0.040, 1],
	"pickup": [2, -14.0, 0.040, 1],
	"drop": [2, -12.0, 0.045, 2],
	"arrival": [2, -13.0, 0.036, 2],
	"gate": [1, -10.0, 0.0, 3],
	"ferry": [1, -10.0, 0.0, 3],
	"drip": [3, -25.0, 0.070, 0],
	"vehicle": [2, -25.0, 0.052, 0],
}

var _takes := {}
var _previous_take := {}
var _voices: Array[AudioStreamPlayer3D] = []
var _flat_voices: Array[AudioStreamPlayer] = []
var _room: AudioStreamPlayer
var _streets: Array[AudioStreamPlayer3D] = []
var _variation := RandomNumberGenerator.new()
var _ambience := RandomNumberGenerator.new()
var _state := "title"
var _wave := 0
var _drip_after := 6.0
var _traffic_after := 9.0
var _audio_enabled := false
var _owns_bus := false


func _ready() -> void:
	name = "CombatAudio"
	_audio_enabled = DisplayServer.get_name() != "headless"
	if not _audio_enabled:
		set_process(false)
		return
	_variation.seed = 141401
	_ambience.seed = 141402
	_install_mix_bus()
	_load_takes()
	for index in range(22):
		var source := AudioStreamPlayer3D.new()
		source.name = "PositionalFoley%d" % index
		source.bus = MIX_BUS
		source.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		source.attenuation_filter_cutoff_hz = 3300
		source.attenuation_filter_db = -14.0
		source.panning_strength = 1.10
		source.max_db = 0.0
		add_child(source)
		_voices.append(source)
	for index in range(4):
		var source := AudioStreamPlayer.new()
		source.name = "CenteredFoley%d" % index
		source.bus = MIX_BUS
		add_child(source)
		_flat_voices.append(source)
	_start_beds()


func _exit_tree() -> void:
	stop_audio()
	if _owns_bus:
		var index := AudioServer.get_bus_index(MIX_BUS)
		if index >= 1:
			AudioServer.remove_bus(index)


func stop_audio() -> void:
	set_process(false)
	_audio_enabled = false
	for bank in [_voices, _flat_voices, _streets]:
		for source in bank:
			source.stop()
			source.stream = null
	if is_instance_valid(_room):
		_room.stop()
		_room.stream = null
	_takes.clear()


func master_gain(value: float) -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(clampf(value, 0.0001, 1.0)))
	AudioServer.set_bus_mute(0, value <= 0.0)


func set_scene(state: String, round_index: int) -> void:
	if state == "play" and round_index == 0 and _state in ["title", "defeat", "escaped"]:
		_drip_after = 6.0
		_traffic_after = 9.0
		for bank in [_voices, _flat_voices]:
			for source in bank:
				source.stop()
	_state = state
	_wave = round_index


func play_cue(kind: String, at: Vector3, weapon: String = "hands", weight := 0.0) -> void:
	if not _audio_enabled or not CUES.has(kind):
		return
	var bank := kind
	if kind in ["step","sprint"] and at.is_finite():
		if at.z < -32.0: bank += "_deck"
		elif absf(at.z) >= 26.85: bank += "_street"
		elif absf(at.z) > 18.0: bank += "_stair"
	if kind in WEAPON_CUES:
		var material := weapon if weapon in WEAPONS else "hands"
		if kind in ["pickup", "drop"] and material == "hands":
			material = "knife"
		bank += "_" + material
	var takes: Array = _takes.get(bank, [])
	if takes.is_empty():
		return
	var settings: Array = CUES[kind]
	var sound: AudioStreamWAV = _choose_take(bank, takes)
	var pitch := 1.0 - 0.075*weight + _variation.randf_range(-float(settings[PITCH_VARIATION]), float(settings[PITCH_VARIATION]))
	if at == Vector3.INF:
		var source := _available_voice(_flat_voices, settings[PRIORITY]) as AudioStreamPlayer
		if source:
			_trigger(source, sound, settings, pitch,weight)
	else:
		var source := _available_voice(_voices, settings[PRIORITY]) as AudioStreamPlayer3D
		if source:
			source.global_position = at
			match kind:
				"ferry":
					source.unit_size = 32.0
					source.max_distance = 110.0
				"gate", "arrival", "vehicle":
					source.unit_size = 11.0
					source.max_distance = 80.0
				_:
					source.unit_size = 4.7
					source.max_distance = 46.0
			_trigger(source, sound, settings, pitch,weight)


func play_impact(kind: String, weapon: String, at: Vector3, weight := 0.0) -> void:
	play_cue("evade" if kind == "dodge" else kind, at, weapon,weight)


func play_drop(weapon: String, at: Vector3) -> void:
	play_cue("drop", at, weapon)


func _install_mix_bus() -> void:
	if AudioServer.get_bus_index(MIX_BUS) >= 0:
		return
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, MIX_BUS)
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -2.0
	AudioServer.add_bus_effect(index, limiter)
	_owns_bus = true


func _load_takes() -> void:
	for footstep in ["step","sprint"]:
		for surface in FOOT_SURFACES:
			var bank: String = footstep+"_"+surface
			var takes: Array[AudioStreamWAV] = []
			for index in range(1,4):
				var sound := _clip("%s_%d" % [bank,index])
				if sound: takes.append(sound)
			_takes[bank] = takes
	for kind: String in CUES:
		var materials: Array = WEAPONS if kind in WEAPON_CUES else [""]
		for material: String in materials:
			if material == "hands" and kind in ["pickup", "drop"]:
				continue
			var bank := kind if material.is_empty() else kind + "_" + material
			var takes: Array[AudioStreamWAV] = []
			for index in range(1, int(CUES[kind][TAKES]) + 1):
				var sound := _clip("%s_%d" % [bank, index])
				if sound:
					takes.append(sound)
			_takes[bank] = takes


func _clip(file: String) -> AudioStreamWAV:
	var path := DIRECTORY.path_join(file + ".wav")
	if ResourceLoader.exists(path):
		return load(path) as AudioStreamWAV
	push_warning("Combat audio could not load: " + path)
	return null


func _choose_take(bank: String, takes: Array) -> AudioStreamWAV:
	var last: int = _previous_take.get(bank, -1)
	var selection := _variation.randi_range(0, takes.size() - 1)
	if takes.size() > 1 and last >= 0:
		selection = (last + _variation.randi_range(1, takes.size() - 1)) % takes.size()
	_previous_take[bank] = selection
	return takes[selection]


func _available_voice(pool: Array, priority: int) -> Node:
	var candidate: Node
	var lowest := priority + 1
	var longest := 0.0
	for voice in pool:
		if not voice.playing:
			return voice
		var rank: int = voice.get_meta("priority", 0)
		if rank > priority:
			continue
		var elapsed: float = voice.get_playback_position()
		if rank < lowest or (rank == lowest and elapsed > longest):
			candidate = voice
			lowest = rank
			longest = elapsed
	return candidate


func _trigger(source: Node, sound: AudioStreamWAV, settings: Array, pitch: float, weight: float) -> void:
	source.stop()
	source.set_meta("priority", settings[PRIORITY])
	source.pitch_scale = pitch
	source.volume_db = float(settings[GAIN]) + 2.0*weight + _variation.randf_range(-0.7, 0.7)
	source.stream = sound
	source.play()


func _loop(file: String) -> AudioStreamWAV:
	var original := _clip(file)
	if not original:
		return null
	var clip := original.duplicate() as AudioStreamWAV
	clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
	clip.loop_end = roundi(clip.get_length() * clip.mix_rate)
	return clip


func _start_beds() -> void:
	_room = AudioStreamPlayer.new()
	_room.name = "TiledAir"
	_room.bus = MIX_BUS
	_room.stream = _loop("tiled_air")
	_room.volume_db = INAUDIBLE_DB
	add_child(_room)
	if _room.stream:
		_room.play()
	var city := _loop("city")
	for side in range(PORTALS.size()):
		var source := AudioStreamPlayer3D.new()
		source.name = "StreetAir%d" % side
		source.bus = MIX_BUS
		source.stream = city
		source.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		source.attenuation_filter_cutoff_hz = 980
		source.attenuation_filter_db = -17.0
		source.max_db = 0.0
		source.unit_size = 9.0
		source.max_distance = 75.0
		source.panning_strength = 0.68
		source.pitch_scale = 0.98 + side * 0.04
		source.volume_db = INAUDIBLE_DB
		add_child(source)
		source.global_position = PORTALS[side]
		if city:
			source.play(1.60 + side * 4.40)
		_streets.append(source)


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var listener_z := camera.global_position.z if camera else 0.0
	var inside := 1.0 - smoothstep(17.0, 29.0, absf(listener_z))
	var playing := _state == "play"
	var quiet := 0.0 if playing else -8.0
	_room.volume_db = move_toward(_room.volume_db, lerpf(-34.0, -19.0, inside) + quiet, delta * 30.0)
	for side in range(_streets.size()):
		var favor := 1.5 if side == 0 and _wave > 0 else 0.0
		var street := _streets[side]
		street.volume_db = move_toward(street.volume_db, -19.0 + quiet + favor, delta * 20.0)
	if not playing:
		return
	_drip_after -= delta
	_traffic_after -= delta
	if _drip_after <= 0.0:
		_drip_after = _ambience.randf_range(6.5, 13.4)
		var wall := -4.4 if _ambience.randf() > 0.5 else 4.4
		play_cue("drip", Vector3(wall, 1.45, _ambience.randf_range(-13.0, 13.0)))
	if _traffic_after <= 0.0:
		_traffic_after = _ambience.randf_range(14.0, 25.0)
		var portal: Vector3 = PORTALS[_ambience.randi_range(0, PORTALS.size() - 1)]
		play_cue("vehicle", portal + Vector3(_ambience.randf_range(-3.0, 3.0), 1.1, 0.0))
