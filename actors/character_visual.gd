extends Node3D
## Plays the character rig and layers expression shapes over its body animation.

const ONE_SHOTS := ["kick", "flinch", "recoil", "shade_fold"]
const VOICES := {"mara": "Mara", "ivo": "Ivo"}

var _model: Node3D
var _player: AnimationPlayer
var _tool: MeshInstance3D
var _cup: MeshInstance3D
var _kind := ""
var _voice := ""
var _posture := ""
var _playing := ""
var _pace := 0.0
var _clock := 0.0
var _next_blink := 2.7
var _recoil_until := 0.0
var _tension := 0.0
var _speaking := false
var _expression_meshes: Array[MeshInstance3D] = []
var _open := 0.0
var _press := 0.0


func build(scene: PackedScene, kind: String) -> void:
	_kind = kind
	_voice = VOICES.get(kind, "")
	_model = scene.instantiate() as Node3D
	add_child(_model)
	_player = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_tool = _model.find_child("HeldTool", true, false) as MeshInstance3D
	_cup = _model.find_child("EnamelCup", true, false) as MeshInstance3D
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		if mesh.get_blend_shape_count() > 0:
			_expression_meshes.append(mesh)
	for name: String in _player.get_animation_list():
		if name != "RESET" and name not in ONE_SHOTS:
			_player.get_animation(name).loop_mode = Animation.LOOP_LINEAR
	_next_blink = 2.1 if kind == "mara" else (3.4 if kind == "ivo" else 2.8)
	animate(0.0, 0.0, "", 0.0, true)


func animate(delta: float, pace: float, posture: String, tension: float, snap: bool) -> void:
	_pace = pace
	_posture = posture
	_tension = tension
	if _kind == "shade":
		var flatten := tension * (0.37 if posture == "flinch" else 0.08)
		var desired := Vector3(1.0 + tension * 0.12, 1.0 - flatten, 1.0 + tension * 0.05)
		_model.scale = desired if snap else _model.scale.lerp(desired, 1.0 - exp(-delta * 8.0))
	_select_pose(snap)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or Run.mode in ["pause", "settings"]:
		_player.pause()
		return
	var speaking: bool = not _voice.is_empty() and Run.speaker.begins_with(_voice) and not Run.words.is_empty()
	if speaking != _speaking or not _player.is_playing():
		_speaking = speaking
		_select_pose(false)
	_clock += delta
	if _clock > _next_blink + 0.19:
		_next_blink = _clock + 2.4 + 1.5 * absf(sin(_clock * 0.73))
	var blink := sin(clampf((_clock - _next_blink) / 0.19, 0, 1) * PI)
	var rhythm := sin(_clock * 12.7) * 0.35 + sin(_clock * 21.3) * 0.22
	var open := clampf(0.34 + rhythm, 0.10, 0.77) if speaking else 0.0
	var press := maxf(0.0, sin(_clock * 7.2)) * 0.33 if speaking else 0.0
	_open = lerpf(_open, open, 1.0 - exp(-delta * 19.0))
	_press = lerpf(_press, press, 1.0 - exp(-delta * 13.0))
	for mesh in _expression_meshes:
		_set_shape(mesh, "blink_left", blink)
		_set_shape(mesh, "blink_right", blink * 0.96)
		_set_shape(mesh, "mouth_open", _open)
		_set_shape(mesh, "mouth_press", _press)
		_set_shape(mesh, "brow_tense", _tension * 0.65)


func _select_pose(snap: bool) -> void:
	var clip := _posture if not _posture.is_empty() else "stand"
	var speed := 1.0
	if _kind == "shade":
		clip = "shade_fold" if _posture == "flinch" else ("shade_stalk" if _pace > 0.13 else "stand")
		speed = clampf(_pace * 1.6, 0.8, 1.35) if clip == "shade_stalk" else 1.0
	elif _clock < _recoil_until:
		clip = "recoil"
	elif _pace > 0.13 and clip not in ONE_SHOTS and clip != "hide":
		clip = "run" if _pace >= 0.90 else "walk"
		speed = clampf(_pace * 1.8, 0.72, 1.30)
	elif _speaking and clip in ["stand", "sit"]:
		clip = "sit_talk" if clip == "sit" else "talk"
	if clip != _playing or snap or not _player.is_playing():
		if clip == _playing and clip in ONE_SHOTS and not snap:
			return
		_player.play(clip, 0.0 if snap else 0.16)
		_playing = clip
		if snap:
			_player.advance(0.0)
	_player.speed_scale = speed
	_show_cup(clip)


func recoil() -> void:
	if _kind == "human":
		_recoil_until = _clock + 0.20
		_select_pose(true)


func show_tool(value: bool) -> void:
	if _tool != null:
		_tool.visible = value
	_show_cup(_playing)


func _show_cup(clip: String) -> void:
	if _cup != null:
		_cup.visible = clip.begins_with("sit") and (_tool == null or not _tool.visible)


func _set_shape(mesh: MeshInstance3D, name: StringName, amount: float) -> void:
	var shape := mesh.find_blend_shape_by_name(name)
	if shape >= 0:
		mesh.set_blend_shape_value(shape, amount)
