extends Node3D
## Blocking and encounters for the two companions, the figure and the intruder.

const Person := preload("res://actors/person.gd")
const MARA_ARRIVAL := Vector3(-0.68, 0, 12.95)
const IVO_ARRIVAL := Vector3(-1.65, 0, 14.08)
const MARA_MEAL := Vector3(-1.7, 0, 1.92)
const IVO_MEAL := Vector3(-1.72, 0, -1.42)
const MARA_HOME := Vector3(-3.24, 0, 2.09)
const IVO_HOME := Vector3(-2.40, 0, -1.53)
const MARA_COVER := Vector3(-3.74, 0, -11.16)
const IVO_COVER := Vector3(-4.27, 0, -10.76)
const HUMAN_THRESHOLD := Vector3(-1.65, 0, -17.25)
const HUMAN_SHADOW := Vector3(-1.65, 0.70, -20.17)
const MARA_SURFACE := Vector3(0.78, 3.05, -27.7)
const IVO_SURFACE := Vector3(0.10, 3.05, -27.80)
const SHADE_RETURN := Vector3(12.62, 0, -6.22)
const SHADE_RECESS := Vector3(13.40, 0, -5.62)
const IDENTIFICATION_REACH := 3.5
const CONVERSATIONS := [
	[["Mara", "Is that your cup or mine?"], ["Ivo", "Depends. Is it empty?"]],
	[["Ivo", "If the ferry's late, I can tell you which shop has the driest step."], ["Mara", "Put that on the new timetable."]],
	[["Mara", "Give your ankle a rest. Nobody's waiting for a delivery tonight."], ["Ivo", "Strange to hear that."]],
]

enum Figure { HIDDEN, GLIMPSE, HUNT, WATCH, FOLD }
enum Intruder { HIDDEN, WAIT, SEARCH, ALERT, RETREAT }

var level: Node3D
var mara: Person
var ivo: Person
var shade: Person
var human: Person
var _player: CharacterBody3D
var _eyes: Node3D
var _chapter := 1
var _target := ""
var _stage_time := 0.0
var _play_time := 0.0
var _convo_index := 0
var _convo_line := 0
var _convo_time := 0.0
var _figure := Figure.HIDDEN
var _figure_time := 0.0
var _light_contact := 0.0
var _shade_attack := 0.0
var _shade_hint := false
var _ivo_call_sent := false
var _return_echo_sent := false
var _intruder := Intruder.HIDDEN
var _intruder_time := 0.0
var _awareness := 0.0
var _undetected := 0.0
var _human_hits := 0
var _attack_delay := 0.0
var _stagger := 0.0
var _last_seen := Vector3.ZERO
var _cover_hint := false
var _title_active := false
var _ending_active := false


func _ready() -> void:
	add_to_group("cast")
	mara = _make_person("mara", "Mara")
	ivo = _make_person("ivo", "Ivo")
	shade = _make_person("shade", "Figure")
	human = _make_person("human", "Intruder")
	human.target_hit = _hit_intruder
	_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
	_eyes = get_tree().get_first_node_in_group("eyes") as Node3D
	Run.chapter_changed.connect(_on_chapter)
	Run.stage_changed.connect(_on_stage)
	Run.mode_changed.connect(_on_mode)
	Run.restored.connect(_reset_to_checkpoint)
	Run.interaction.connect(_on_interaction)
	_reset_to_checkpoint()
	_on_mode()


func target_actor(id: String) -> Node3D:
	match id:
		"mara": return mara
		"ivo": return ivo
		"shade": return shade
		"human": return human
	return null


func try_identify_ivo() -> bool:
	if Run.mode != "play" or _chapter != 7 or _target != "exit" or Run.flags.get("rescue", false):
		return false
	if Run.flags.get("identified_ivo", false):
		return true
	if not is_instance_valid(_eyes) or not ivo.visible or ivo.global_position.distance_squared_to(_brace_side()) > 0.56:
		return false
	var torso := ivo.global_position + Vector3.UP * 1.25
	var face := _ivo_voice_point()
	# The lamp is broad. Catching his jacket, face or shoulder gives the same confirmation.
	var shoulder := torso + Vector3.RIGHT * 0.17
	for point: Vector3 in [torso, face, shoulder]:
		if _in_flashlight(point, 0.81, IDENTIFICATION_REACH):
			Run.flags.identified_ivo = true
			Run.say("Ivo", "It's me. I can't pull my boot clear while I'm holding the timber.")
			Run.sfx("voice", face)
			Run.changed.emit()
			return true
	return false


func _make_person(id: String, node_name: String) -> Person:
	var person := Person.new()
	person.kind = id
	person.name = node_name
	add_child(person)
	person.set_present(false)
	return person


func _anchor(id: String) -> Vector3:
	return Vector3(level.anchor(id))


func _winch_side() -> Vector3:
	return _anchor("winch") + Vector3(0.98, 0, -0.42)


func _brace_side() -> Vector3:
	return _anchor("brace") + Vector3(-0.58, 0, -0.49)


func _ivo_voice_point() -> Vector3:
	return ivo.global_position + Vector3.UP * 1.56


func _on_mode() -> void:
	var title: bool = Run.mode == "menu" or Run.mode == "credits" or (Run.mode == "settings" and Run.settings_return == "menu")
	if title and not _title_active:
		_set_title()
	_title_active = title
	if not Run.ending.is_empty() and Run.mode in ["dialogue", "ending"] and not _ending_active:
		_set_ending(Run.ending == "together")
	if Run.mode == "board" and _chapter == 3:
		ivo.place(IVO_HOME, _anchor("board"))
		ivo.pose_now("sit_work")


func _set_title() -> void:
	mara.set_present(true)
	ivo.set_present(true)
	shade.set_present(false)
	human.set_present(false)
	mara.place(MARA_HOME, IVO_HOME)
	mara.pose_now("sit")
	mara.show_tool(false)
	ivo.place(IVO_HOME, MARA_HOME)
	ivo.pose_now("sit_talk")


func _set_ending(together: bool) -> void:
	_ending_active = true
	mara.set_present(true)
	mara.place(MARA_SURFACE, Vector3(-1.5, 3, -30))
	mara.pose_now("")
	mara.show_tool(false)
	ivo.set_present(together)
	if together:
		ivo.place(IVO_SURFACE, MARA_SURFACE)
		ivo.pose_now("")
	shade.set_present(false)
	human.set_present(false)


func _reset_to_checkpoint() -> void:
	_title_active = false
	_ending_active = false
	_chapter = 0
	_target = ""
	_play_time = 0.0
	_sync_stage(true)


func _on_chapter(_next: int) -> void:
	if _chapter != Run.chapter:
		_sync_stage(false)


func _on_stage() -> void:
	if _target != Run.target():
		_sync_stage(false)


func _sync_stage(reset: bool) -> void:
	var first_in_chapter: bool = _chapter != Run.chapter
	_chapter = Run.chapter
	_target = Run.target()
	_stage_time = 0.0
	if first_in_chapter or reset:
		_figure = Figure.HIDDEN
		_intruder = Intruder.HIDDEN
		_ivo_call_sent = false
		_return_echo_sent = false
		if _chapter != 4:
			shade.set_present(false)
		if _chapter != 5:
			human.set_present(false)
	_convo_time = 8.0
	_convo_line = 0
	if reset:
		_convo_index = 0
	mara.set_present(_chapter >= 2)
	ivo.set_present(_chapter >= 2)
	mara.show_tool(_chapter == 2 and _target == "mara")
	match _chapter:
		2: _stage_arrival(first_in_chapter or reset)
		3: _stage_home(reset)
		4: _stage_figure(reset)
		5: _stage_intruder(first_in_chapter or reset, reset)
		6, 7: _stage_escape(reset)


func _assign(person: Person, at: Vector3, toward: Vector3, posture: String, immediate: bool, speed := 2.1) -> void:
	if immediate:
		person.place(at, toward)
		person.pose_now(posture)
	person.go(at, speed, toward, posture)


func _stage_arrival(immediate: bool) -> void:
	if _target == "mara":
		var player_side := _anchor("hatch")
		_assign(mara, MARA_ARRIVAL, player_side, "talk", immediate)
		_assign(ivo, IVO_ARRIVAL, player_side, "", immediate)
	elif _target == "ivo":
		_assign(mara, MARA_ARRIVAL + Vector3(-1.04, 0, -0.98), IVO_ARRIVAL, "", immediate)
		_assign(ivo, IVO_ARRIVAL + Vector3(0.73, 0, -0.82), MARA_ARRIVAL, "talk", immediate, 1.35)
	else:
		_assign(mara, MARA_MEAL, _anchor("table"), "work", immediate)
		_assign(ivo, IVO_MEAL, _anchor("table"), "", immediate, 1.72)


func _stage_home(immediate: bool) -> void:
	_assign(mara, MARA_HOME, IVO_HOME, "sit", immediate, 1.5)
	_assign(ivo, IVO_HOME, MARA_HOME, "sit", immediate, 1.55)


func _stage_figure(immediate: bool) -> void:
	_assign(mara, Vector3(-2.20, 0, -2.13), _anchor("switch"), "", immediate)
	_assign(ivo, Vector3(-1.48, 0, -1.44), _anchor("switch"), "hide" if _target != "ivo" else "", immediate, 1.5)
	if _target == "repel":
		_begin_figure(Figure.HUNT, _anchor("shade"), _anchor("fuse"))
		_shade_attack = 0.8
		_shade_hint = false
		Run.sfx("knock", shade.global_position)
	elif _target != "fuse":
		_figure = Figure.HIDDEN
		shade.set_present(false)


func _stage_intruder(first: bool, immediate: bool) -> void:
	_assign(mara, MARA_COVER, _anchor("human"), "hide", immediate, 3.18)
	_assign(ivo, IVO_COVER, _anchor("human"), "hide", immediate, 2.9)
	if first or _target == "defend":
		_intruder = Intruder.WAIT
		_intruder_time = 0.0
		_awareness = 0.0
		_undetected = 0.0
		_human_hits = 0
		_stagger = 0.0
		_attack_delay = 1.7
		_cover_hint = false
		_last_seen = _anchor("cover")
		human.place(HUMAN_THRESHOLD, _anchor("human"))
		human.pose_now("")
		human.set_present(true)
	elif _target == "mara":
		human.set_present(false)
		_intruder = Intruder.HIDDEN
		mara.pose_now("talk")
		ivo.pose_now("")


func _stage_escape(immediate: bool) -> void:
	var rescued: bool = Run.flags.get("rescue", false)
	_assign(mara, _winch_side(), _anchor("winch") + Vector3(0.45, 0, -0.9), "work", immediate, 3.1)
	_assign(ivo, IVO_SURFACE if rescued else _brace_side(), _anchor("brace") + Vector3(0.0, 0, -1.2),
		"" if rescued else "brace", immediate, 3.2)
	if _chapter == 7 and immediate:
		mara.pose_now("work")


func _on_interaction(id: String) -> void:
	if _chapter == 3:
		match id:
			"bench":
				mara.place(MARA_HOME, _anchor("bench"))
				mara.pose_now("sit_talk")
			"board", "board_done":
				ivo.place(IVO_HOME, _anchor("board"))
				ivo.pose_now("sit_work")
			"pass_return":
				_convo_time = maxf(_convo_time, 4.0)
	elif _chapter == 6:
		if id == "brace":
			_assign(ivo, _brace_side(), _anchor("brace") + Vector3(0, 0, -1.2), "brace", true)
		elif id == "winch":
			_assign(mara, _winch_side(), _anchor("winch") + Vector3(0.45, 0, -0.9), "work", true)
	elif _chapter == 7 and id == "brace" and Run.flags.get("rescue", false):
		_figure = Figure.HIDDEN
		shade.set_present(false)
		ivo.pose_now("")
		ivo.go(IVO_SURFACE, 2.86, MARA_SURFACE)


func _physics_process(delta: float) -> void:
	if Run.mode != "play" or not is_instance_valid(_player) or not is_instance_valid(_eyes):
		return
	_play_time += delta
	_stage_time += delta
	match _chapter:
		1: _opening_audio(delta)
		2: _arrivals()
		3: _home_activities(delta)
		4: _figure_encounter(delta)
		5: _intruder_encounter(delta)
		7:
			_return_to_ivo(delta)
			_leave_together()
	if Run.mode != "play":
		return
	_update_companion(mara, delta)
	_update_companion(ivo, delta)
	shade.update_motion(delta)
	human.update_motion(delta)


func _opening_audio(delta: float) -> void:
	if _target == "hatch" and _stage_time >= 2.0 and _stage_time - delta < 2.0:
		Run.sfx("threat", Vector3(0.9, 3.0, 27.0))
	elif _target == "radio" and _stage_time >= 3.4 and _stage_time - delta < 3.4:
		Run.sfx("step", _anchor("hatch") + Vector3(1.4, 0, 1.85))


func _arrivals() -> void:
	if _target == "mara":
		mara.facing = _player.global_position
	elif _target == "ivo":
		ivo.facing = _player.global_position


func _home_activities(delta: float) -> void:
	_convo_time -= delta
	var near_mara := _player.global_position.distance_squared_to(mara.global_position) < 8.0
	var near_ivo := _player.global_position.distance_squared_to(ivo.global_position) < 8.0
	var cycle := int(_play_time / 16.0) % 3
	var mara_goal := MARA_MEAL if cycle == 1 and not near_mara else MARA_HOME
	var ivo_goal := IVO_MEAL if cycle == 2 and not near_ivo else IVO_HOME
	# Seated bodies stay oriented around the table even when someone walks behind them.
	var mara_view := IVO_HOME.lerp(_player.global_position,0.26) if near_mara else IVO_HOME
	var ivo_view := MARA_HOME.lerp(_player.global_position,0.24) if near_ivo else MARA_HOME
	mara.go(mara_goal, 1.49, mara_view, "sit" if mara_goal == MARA_HOME else "work")
	ivo.go(ivo_goal, 1.32, ivo_view, "sit" if ivo_goal == IVO_HOME else "")
	if _convo_time > 0.0 or _convo_index >= CONVERSATIONS.size() or not Run.words.is_empty():
		return
	if not near_mara and not near_ivo:
		return
	var line: Array = CONVERSATIONS[_convo_index][_convo_line]
	var speaker := mara if line[0] == "Mara" else ivo
	speaker.gesture("talk", 2.2)
	Run.say(line[0], line[1])
	Run.sfx("voice", speaker.global_position + Vector3.UP * 1.6)
	_convo_line += 1
	_convo_time = 3.0
	if _convo_line == CONVERSATIONS[_convo_index].size():
		_convo_line = 0
		_convo_index += 1
		_convo_time = 15.0


func _leave_together() -> void:
	if _target != "exit":
		return
	var climbed := _player.global_position.z < -18.35
	if climbed:
		mara.go(MARA_SURFACE, 3.5, _player.global_position)
	if Run.flags.get("rescue", false):
		var onward := IVO_SURFACE if climbed else (_anchor("rendezvous") + Vector3(-0.8, 0, 0.3))
		ivo.go(onward, 3.16, _player.global_position)


func _return_to_ivo(delta: float) -> void:
	if _target != "exit" or Run.flags.get("rescue", false):
		return
	if not _ivo_call_sent:
		_ivo_call_sent = true
		Run.say("Ivo at the lifting gear", "My boot's caught. I still have the timber.")
		Run.sfx("ivo_call", _ivo_voice_point())
	var at := _player.global_position
	var entrance := _anchor("switch")
	if not _return_echo_sent and at.x >= entrance.x - 1.4 and absf(at.z - _anchor("shade").z) <= 2.7:
		_return_echo_sent = true
		_begin_figure(Figure.WATCH, SHADE_RETURN, entrance)
		_mimic("At the far wall of maintenance", "…by the light.")
	elif _figure == Figure.WATCH:
		_react_to_light(delta)
	elif _figure == Figure.FOLD:
		_finish_fold(delta)
	try_identify_ivo()


func _update_companion(person: Person, delta: float) -> void:
	var posture := person.stance
	if (posture in ["work", "brace", "hide"] and not person.arrived(0.72)) or (posture.begins_with("sit") and not person.arrived(0.21)):
		person.stance = ""
	person.update_motion(delta)
	person.stance = posture


func _figure_encounter(delta: float) -> void:
	if _target != "repel":
		_figure_time += delta
		_figure_glimpse()
		return
	if _figure == Figure.FOLD:
		if _finish_fold(delta):
			Run.act("repel")
		return
	if _figure != Figure.HUNT:
		return
	if _figure_time == 0.0:
		_mimic("At the far end of maintenance", "Here by the light.")
	_figure_time += delta
	var player_at := _player.global_position
	var distance := shade.global_position.distance_to(player_at)
	var lit := _react_to_light(delta)
	if _figure == Figure.FOLD:
		return
	if not _shade_hint and _figure_time > 1.85 and Run.words.is_empty():
		_shade_hint = true
		Run.say("Ivo", "Hold it there. It pulls back when you keep the beam on it.")
	if lit or _figure_time < 0.9:
		shade.go(shade.global_position, 0.0, player_at)
	elif player_at.z > -9.42 and player_at.z < -4.08 and player_at.x >= 4.5:
		shade.go(player_at, 2.48, player_at)
	else:
		shade.go(Vector3(6.25, 0, -7.0), 2.3, player_at)
	_shade_attack = maxf(0.0, _shade_attack - delta)
	if not lit and distance <= 1.55 and _figure_time > 1.05 and _shade_attack == 0.0 and (
		_clear(shade.global_position + Vector3.UP * 1.30, _eyes.global_position)
	):
		_shade_attack = 1.38
		Run.sfx("shade", shade.global_position)
		Run.hurt(22.0)


func _begin_figure(state: Figure, at: Vector3, toward: Vector3) -> void:
	_figure = state
	_figure_time = 0.0
	_light_contact = 0.0
	shade.tension = 0.0
	shade.place(at, toward)
	shade.pose_now("")
	shade.set_present(true)


func _mimic(source_caption: String, fragment: String) -> void:
	Run.sfx("mimic", shade.global_position + Vector3.UP * 1.55)
	Run.say(source_caption, fragment)


func _react_to_light(delta: float) -> bool:
	var lit := _in_flashlight(shade.global_position + Vector3.UP * 1.30)
	_light_contact = clampf(_light_contact + (delta if lit else -delta * 1.55), 0.0, 1.2)
	shade.tension = _light_contact / 1.2
	if _light_contact >= 1.2:
		_figure = Figure.FOLD
		_figure_time = 0.0
		shade.go(SHADE_RECESS, 3.6, _player.global_position, "flinch")
		Run.sfx("shade", shade.global_position)
	return lit


func _finish_fold(delta: float) -> bool:
	_figure_time += delta
	if _figure_time < 1.10 and (_figure_time <= 0.55 or not shade.arrived(0.45)):
		return false
	shade.set_present(false)
	_figure = Figure.HIDDEN
	return true


func _figure_glimpse() -> void:
	if _target == "fuse" and _figure == Figure.HIDDEN and _stage_time > 1.35 and _player.global_position.x > 4.15:
		_figure = Figure.GLIMPSE
		_figure_time = 0.0
		shade.tension = 0.30
		shade.place(Vector3(12.36, 0, -6.25), _anchor("switch"))
		shade.pose_now("")
		shade.set_present(true)
		shade.go(SHADE_RECESS, 3.3, _anchor("switch"))
		Run.sfx("knock", shade.global_position)
	elif _figure == Figure.GLIMPSE and _figure_time > 0.80:
		shade.set_present(false)


func _in_flashlight(point: Vector3, cone := 0.87, reach := 11.5) -> bool:
	if not Run.lamp or Run.power <= 0.0:
		return false
	var offset := point - _eyes.global_position
	if offset.length_squared() > reach * reach or offset.length_squared() < 0.01:
		return false
	return (-_eyes.global_basis.z).dot(offset.normalized()) >= cone and _clear(_eyes.global_position, point)


func _intruder_encounter(delta: float) -> void:
	_intruder_time += delta
	if _intruder == Intruder.RETREAT:
		if _intruder_time > 1.65 or human.arrived(0.7):
			human.set_present(false)
			_intruder = Intruder.HIDDEN
			Run.act("defend")
		return
	if _target != "defend" or _intruder == Intruder.HIDDEN:
		return
	if _intruder == Intruder.WAIT:
		_intruder = Intruder.SEARCH
		Run.sfx("threat", human.global_position)
	var player_at := _player.global_position
	var observer := human.global_position + Vector3.UP * 1.50
	var distance := observer.distance_to(_eyes.global_position)
	var crouched := bool(_player.get("crouched"))
	var near_cover := player_at.distance_squared_to(_anchor("cover")) < 6.76
	var concealed: bool = crouched and near_cover and not Run.lamp
	var visible_player := distance < (12.0 if Run.lamp else 7.5) and not concealed and _clear(observer, _eyes.global_position)
	var to_player := (_eyes.global_position - observer).normalized()
	var in_view := human.global_basis.z.dot(to_player) > (0.36 if _intruder == Intruder.ALERT else 0.57)
	var spotted: bool = visible_player and (in_view or distance <= (2.0 if crouched else 3.0))
	if spotted:
		_last_seen = player_at
		_awareness = minf(1.15, _awareness + delta * (1.6 if Run.lamp or not crouched else 0.81))
		_undetected = 0.0
	else:
		_awareness = maxf(0.0, _awareness - delta * 0.61)
		_undetected += delta
	if _awareness >= 1.0 and _intruder != Intruder.ALERT:
		_intruder = Intruder.ALERT
		_attack_delay = 0.97
		Run.sfx("threat", human.global_position)
	if _awareness <= 0.0:
		_intruder = Intruder.SEARCH
	if not _cover_hint and _intruder_time >= 2.7 and Run.words.is_empty():
		_cover_hint = true
		Run.say("Mara", "You can wait him out. Stay low here and turn off your light.")
	if _undetected > (6.2 if concealed else 8.7):
		_retreat()
		return
	_stagger = maxf(0.0, _stagger - delta)
	_attack_delay = maxf(0.0, _attack_delay - delta)
	if _stagger > 0.0:
		human.go(human.global_position, 0.0, player_at, "flinch")
	elif _intruder == Intruder.ALERT:
		var pursue := distance > 4.45 or not visible_player
		human.go(_last_seen if pursue else human.global_position, 2.16, _last_seen, "alert")
		if spotted and distance <= 7.6 and _attack_delay == 0.0:
			_attack_delay = 1.38
			human.recoil()
			Run.sfx("shot", observer)
			Run.hurt(17.0)
	else:
		var sweep := Vector3(-0.74, 0, -14.52) if _undetected < 3.0 else Vector3(0.94, 0, -12.85)
		human.go(sweep, 1.42, _anchor("cover"))


func _hit_intruder() -> void:
	if Run.mode != "play" or _target != "defend" or _intruder in [Intruder.HIDDEN, Intruder.RETREAT]:
		return
	_human_hits += 1
	_stagger = 0.38
	_last_seen = _player.global_position
	_awareness = 1.15
	Run.sfx("hit", human.global_position)
	if _human_hits >= 2:
		_retreat()


func _retreat() -> void:
	if _intruder == Intruder.RETREAT:
		return
	_intruder = Intruder.RETREAT
	_intruder_time = 0.0
	human.go(HUMAN_SHADOW, 3.8, HUMAN_SHADOW)
	Run.sfx("step", human.global_position)


func _clear(from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
