extends Node3D
## Renders the fighter's authoritative state on a skinned character with local +Z forward.

const MODELS := {
	"standard": preload("res://actors/combat_art/standard.glb"),
	"heavy": preload("res://actors/combat_art/heavy.glb"),
}
const CIVILIAN_MODEL := "res://actors/combat_art/civilian.glb"
const REMY_MODEL := "res://actors/baked_appearance/remy.glb"
const CYCLE_DISTANCE := {"walk": 1.342, "run": 2.514, "backstep": 0.932, "side_l": 1.02, "side_r": 1.02}
const STRIKES := ["light", "light2", "heavy", "counter"]
const LIGHT_VARIANTS := ["light_punch", "light_cross", "light_uppercut", "light_quad"]
const HEAVY_VARIANTS := ["heavy", "heavy_kick", "heavy_roundhouse", "heavy_kick_right", "heavy_front",
	"heavy_lunge", "heavy_knee", "heavy_sweep", "heavy_crescent", "heavy_crescent_alt", "heavy_knee_chain",
	"heavy_bencao", "heavy_bencao_alt"]
const RUNNING_HEAVIES := ["heavy_kick_jump", "heavy_kick_double", "heavy_kick_air"]
const COUNTER_VARIANTS := ["counter", "counter_chapa_alt", "heavy_armada", "heavy_kick_spin", "heavy_capoeira",
	"heavy_armada_esquiva", "heavy_capoeira_alt", "heavy_meia"]
const CLOSE_CAPTURE_REACH := {"heavy_knee": 1.07, "heavy_knee_chain": 1.07, "heavy_kick_spin": 1.07,
	"light2_elbow": 1.16}
const CAPTURED_STRIKE_BONES := {
	"LeftHand": "hand_l", "RightHand": "hand_r", "RightForeArm": "lowerarm_r",
	"LeftToeBase": "ball_l", "RightToeBase": "ball_r", "LeftLeg": "calf_l", "RightLeg": "calf_r",
}
const HANDOFF_FRACTION := 0.44

var _model: Node3D
var _face := preload("res://actors/combat_face.gd").new()
var _player: AnimationPlayer
var _rig: Skeleton3D
var _grip: BoneAttachment3D
var _grip_pose: Transform3D
var _belt: BoneAttachment3D
var _baton_sheath: BoneAttachment3D
var _sheath_pose: Transform3D
var _held: Node3D
var _stowed: Dictionary[String, Node3D] = {}
var _weapon := "hands"
var _staged_weapon := ""
var _action := "idle"
var _age := 0.0
var _duration := 0.0
var _playing := ""
var _captured_performance := false
var _unarmed_openings := 0
var _unarmed_followups := 0
var _quad_followup := false
var _unarmed_heavies := 0
var _running_heavies := 0
var _unarmed_counters := 0
var _knife_followups := 0
var _knife_draws := 0
var _baton_openings := 0
var _baton_followups := 0
var _baton_heavies := 0
var _backward_dodges := 0
var _normal_hits := 0
var _heavy_hits := 0
var _windup_fraction := 0.0
var _contact_end_fraction := 0.0
var _contact_start_pose := 0.42
var _direction := Vector3.ZERO
var _gait_phase := 0.0
var _stride_scale := 1.0
var _boot_floor := 0.0
var _moving := false
var _running := false
var _grounded := true
var _turn_intent := 0.0
var _turn_left := 0.0
var _gait_launch_left := 0.0
var _gait_launch_target := ""
var _ready_left := 0.0
var _pickup_target := Vector3.INF
var _pickup_basis := Basis.IDENTITY
var _pickup_basis_valid := false
var _grip_twist := Quaternion.IDENTITY
var _pickup_transferred := false
var _draw_weapon := ""
var _draw_transferred := false
var _draw_transfer_phase := HANDOFF_FRACTION
var _heading := INF
var _reach_arm: Vector3i
var _spine: int
var _hips: int
var _feet: Array[Foot] = []
var _sole_ray := PhysicsRayQueryParameters3D.new()
var _wardrobe: Array[MeshInstance3D] = []


class Foot:
	var leg: Vector3i
	var ball: int
	var anchor := Vector3.INF
	var weight := 0.0
	var airborne := true
	var side: float
	var rest_height: float

	func _init(rig: Skeleton3D, suffix: String) -> void:
		leg = Vector3i(rig.find_bone("thigh_" + suffix),
			rig.find_bone("calf_" + suffix), rig.find_bone("foot_" + suffix))
		ball = rig.find_bone("ball_" + suffix)
		side = 1.0 if suffix == "l" else -1.0
		rest_height = rig.get_bone_global_rest(ball).origin.y


func setup(role: String) -> void:
	var model_scene: PackedScene = MODELS.get(role)
	if role == "civilian" and ResourceLoader.exists(REMY_MODEL):
		model_scene = load(REMY_MODEL) as PackedScene
	if model_scene == null:
		model_scene = load(CIVILIAN_MODEL) as PackedScene
	_model = model_scene.instantiate() as Node3D
	add_child(_model)
	_face.bind(_model, get_parent(), role)
	for piece: MeshInstance3D in _model.find_children("*","MeshInstance3D",true,false):
		# At a distance a belt clip occupies less than a pixel, but each shadowed
		# light would otherwise submit a draw. Retain the clothing/body silhouette.
		var detail := String(piece.name).to_lower()
		if detail.contains("zipper") or detail.contains("clip") or detail in ["eyebrows","eyelashes"]:
			piece.visibility_range_end = 6.5
			piece.visibility_range_end_margin = 0.75
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if role != "civilian": _wardrobe.append(piece)
	_player = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_captured_performance = preload("res://actors/combat_performance.gd").install(_player, role)
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_rig = _model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_feet = [Foot.new(_rig, "l"), Foot.new(_rig, "r")]
	var boots := _model.find_child("Cloth_boots", true, false) as MeshInstance3D
	if boots:
		_boot_floor = boots.mesh.get_aabb().position.y
	_reach_arm = Vector3i(_rig.find_bone("upperarm_r"), _rig.find_bone("lowerarm_r"), _rig.find_bone("hand_r"))
	_spine = _rig.find_bone("spine_02")
	_hips = _rig.find_bone("pelvis")
	_stride_scale = _rig.get_bone_global_rest(_hips).origin.y / 0.9233
	_sole_ray.collision_mask = 1
	_grip = BoneAttachment3D.new()
	_grip.name = "RightGrip"
	_grip.bone_name = "hand_r"
	_rig.add_child(_grip)
	var hand := _rig.get_bone_global_rest(_rig.find_bone("hand_r"))
	var index := _rig.get_bone_global_rest(_rig.find_bone("index_01_r")).origin
	var middle := _rig.get_bone_global_rest(_rig.find_bone("middle_01_r")).origin
	var pinky := _rig.get_bone_global_rest(_rig.find_bone("pinky_01_r")).origin
	var palm := (middle - hand.origin).normalized()
	var across := (index - pinky).normalized()
	var palm_normal := across.cross(palm).normalized()
	var forward := palm_normal.cross(across).normalized()
	var center := hand.origin + palm * 0.091 + palm_normal * 0.022
	_grip_pose = hand.affine_inverse() * Transform3D(Basis(forward, palm_normal, across), center)
	if role == "civilian":
		_belt = BoneAttachment3D.new()
		_belt.name = "EquipmentBelt"
		_belt.bone_name = "pelvis"
		_rig.add_child(_belt)
		if _has_capture("equip_draw"):
			_baton_sheath = BoneAttachment3D.new()
			_baton_sheath.name = "BatonSheath"
			_baton_sheath.bone_idx = _rig.find_bone("spine_03")
			_rig.add_child(_baton_sheath)
			var spine_rest := _rig.get_bone_global_rest(_baton_sheath.bone_idx)
			var shoulder := _rig.get_bone_global_rest(_rig.find_bone("upperarm_r")).origin
			var draw_pose := Transform3D(Basis.from_euler(Vector3(1.78, 0.32, 0.0)),
				shoulder + Vector3(0.10, 0.145, -0.175))
			_sheath_pose = spine_rest.affine_inverse() * draw_pose
	_play("idle", 0.0, 1.0)


func motion(speed: float, delta: float, local_direction: Vector3 = Vector3.ZERO) -> void:
	_ready_left = maxf(0.0, _ready_left - delta)
	var previous := _age
	if _action != "idle":
		_age += delta
		if _staged_weapon != "" and _age >= _duration * HANDOFF_FRACTION:
			transfer_weapon(_staged_weapon)
		if _action == "guard_hit" and _age >= _duration:
			_action = "guard"
		elif _duration > 0.0 and previous >= _duration and _action not in ["guard", "down"]:
			_action = "idle"
	var clip := ""
	if _action in ["idle", "guard"]:
		clip = "transition" if _turn_pose(speed, delta) else _move_pose(speed, delta, local_direction, _grounded)
	elif _windup_fraction > 0.0 and _action in STRIKES:
		var before := _strike_pose_time(previous)
		var after := _strike_pose_time(_age)
		_player.speed_scale = (after - before) * _player.current_animation_length / maxf(delta, 0.001)
	_update_heading(speed, delta)
	_player.advance(delta)
	_face.advance(delta, _action, speed)
	if _action == "pickup":
		_reach_for_pickup()
		if _pickup_transferred:
			_settle_grip(0.47, 0.75)
	elif not _draw_weapon.is_empty():
		if _draw_transferred:
			_settle_grip(_draw_transfer_phase, 0.80)
		else:
			_reach_for_draw()
	elif _action == "hit":
		_direct_hit_pose()
	if _grounded and (_action in ["idle", "guard", "guard_hit", "pickup", "equip"]):
		_ground_feet(clip, delta)
	else:
		for foot in _feet:
			foot.anchor = Vector3.INF
			foot.weight = 0.0
			foot.airborne = true


func _move_pose(speed: float, delta: float, direction: Vector3, grounded: bool) -> String:
	# March the gait by actual displacement. All locomotion clips share the same foot phase.
	var was_moving := _moving
	_moving = speed > (0.13 if _moving else 0.23)
	var was_running := _running
	_running = speed > (2.53 if _running else 2.80)
	var clip := "idle"
	if _moving:
		if direction.z < -0.43:
			clip = "backstep"
		elif absf(direction.x) > 0.74:
			clip = "side_l" if direction.x > 0.0 else "side_r"
		else:
			clip = "run" if _running and _action == "idle" else "walk"
	var selected := "idle_armed" if clip == "idle" and _weapon != "hands" else clip
	if _action == "guard":
		selected = "guard" if clip == "idle" else "guard_" + clip
		if clip == "idle" and _age > 0.55 and _has_capture("guard_idle"):
			selected = "guard_idle"
		elif clip == "side_l" and _has_capture("side_l_ready"):
			selected = "side_l_ready"
	elif selected == "idle" and _ready_left > 0.0 and _has_capture("idle_ready"):
		selected = "idle_ready"
	elif selected == "idle_armed" and _ready_left > 0.0 and _has_capture("idle_fight"):
		selected = "idle_fight"
	elif selected == "idle_armed" and _weapon == "knife" and _has_capture("idle_knife"):
		selected = "idle_knife"
	var previous_gait := _playing.trim_prefix("guard_").trim_suffix("_ready")
	if clip != _gait_launch_target or not grounded or _action != "idle":
		_gait_launch_left = 0.0
	if clip == "idle":
		_play(selected, 0.19 if CYCLE_DISTANCE.has(previous_gait) else 0.13, 1.0)
		return clip
	var animation := _player.get_animation(selected)
	var cadence := speed / (float(CYCLE_DISTANCE[clip]) * _stride_scale) if grounded else 0.0
	if grounded and _action == "idle":
		if clip == "run" and not was_running:
			var launch := "run_build" if (_weapon != "hands" or _ready_left > 0.0) and _has_capture("run_build") else "run_start"
			_start_gait_launch(clip, launch)
		elif clip == "walk" and not was_moving and direction.z > 0.5:
			_start_gait_launch(clip, "walk_start")
	if _gait_launch_left > 0.0:
		_gait_launch_left = maxf(0.0, _gait_launch_left - delta)
		_gait_phase = fposmod(_gait_phase + cadence * delta, 1.0)
		return "transition"
	var changed := selected != _playing
	_play(selected, 0.15 if CYCLE_DISTANCE.has(previous_gait) or previous_gait in ["run_start", "run_build", "walk_start"] else 0.19,
		cadence * animation.length)
	if changed:
		_player.seek(_gait_phase * animation.length, false)
	_gait_phase = fposmod(_gait_phase + cadence * delta, 1.0)
	return clip


func _start_gait_launch(gait: String, launch: String) -> void:
	if not _has_capture(launch):
		return
	_gait_launch_target = gait
	_gait_launch_left = 0.19
	_play(launch, 0.08, _player.get_animation(launch).length / _gait_launch_left, true)


func _turn_pose(speed: float, delta: float) -> bool:
	if not _captured_performance or not _grounded or _action != "idle" or speed > 2.15:
		_turn_left = 0.0
		return false
	if _turn_left > 0.0:
		_turn_left = maxf(0.0, _turn_left - delta)
		return true
	var angle := absf(_turn_intent)
	if speed > 0.65 or angle < deg_to_rad(67.0) or angle > deg_to_rad(113.0):
		return false
	var clip := "turn_l" if _turn_intent > 0.0 else "turn_r"
	if (_weapon != "hands" or _ready_left > 0.0) and _has_capture(clip + "_pivot"):
		clip += "_pivot"
	if not _has_capture(clip):
		return false
	# Start only from low speed. Let the step finish as walking speed builds,
	# while a sprint or combat action still interrupts it immediately.
	_turn_left = 0.31
	_play(clip, 0.075, _player.get_animation(clip).length / _turn_left, true)
	return true


func _update_heading(speed: float, delta: float) -> void:
	var heading := atan2(global_basis.z.x, global_basis.z.z)
	var turn := 0.0 if is_inf(_heading) else angle_difference(_heading, heading)
	_heading = heading
	if _action in ["idle", "guard"]:
		var limit := 0.67 if _turn_left > 0.0 else 0.52
		var lag := clampf(_model.rotation.y - turn, -limit, limit)
		_model.rotation.y = lag * exp((-10.0 if _turn_left > 0.0 else -15.0) * delta)
		_model.rotation.z = lerpf(_model.rotation.z, clampf(-turn * speed * 0.22, -0.15, 0.15),
			1.0 - exp(-12.0 * delta))
	else:
		_model.rotation.y *= exp(-24.0 * delta)
		_model.rotation.z *= exp(-22.0 * delta)


func _strike_pose_time(seconds: float) -> float:
	var phase := clampf(seconds / _duration, 0.0, 1.0)
	if phase < _windup_fraction:
		return _contact_start_pose * phase / _windup_fraction
	if phase < _contact_end_fraction:
		return lerpf(_contact_start_pose, 0.59, inverse_lerp(_windup_fraction, _contact_end_fraction, phase))
	return lerpf(0.59, 1.0, inverse_lerp(_contact_end_fraction, 1.0, phase))


func _ground_feet(clip: String, delta: float) -> void:
	var space := get_world_3d().direct_space_state
	var turn := absf(_model.rotation.y)
	var support := 0.22 if clip == "run" else (0.48 if clip == "walk" else 0.52)
	for index in _feet.size():
		var foot := _feet[index]
		var sole := _rig.to_global(_rig.get_bone_global_pose(foot.ball).origin)
		var phase := fposmod(_gait_phase + 0.5 * index, 1.0)
		var planted := clip in ["", "idle"] or phase < support
		if clip == "transition":
			planted = sole.y < global_position.y + foot.rest_height + (0.025 if foot.airborne else 0.048)
		var pitch := _rig.get_bone_global_pose(foot.leg.z).origin.y - _rig.get_bone_global_pose(foot.ball).origin.y
		if not planted:
			foot.airborne = true
		if not foot.anchor.is_finite() or (planted and foot.airborne):
			foot.anchor = sole
			foot.airborne = not planted
		var drift := Vector2(sole.x - foot.anchor.x, sole.z - foot.anchor.z).length()
		var mismatched := drift > (0.19 if clip in ["", "idle"] else 0.24) or (turn > 0.34 and drift > 0.14)
		if mismatched and planted:
			foot.anchor = foot.anchor.move_toward(sole, drift * 12.0 * delta)
		var lock_target := 1.0 if planted else 0.0
		foot.weight = move_toward(foot.weight, lock_target, delta * (22.0 if planted else 16.0))
		var contact := sole.lerp(foot.anchor, foot.weight)
		_sole_ray.from = Vector3(contact.x, maxf(sole.y, global_position.y) + 0.28, contact.z)
		_sole_ray.to = Vector3(contact.x, minf(sole.y, global_position.y) - 0.34, contact.z)
		var result := space.intersect_ray(_sole_ray)
		if result.is_empty() or result.normal.y < 0.65:
			continue
		var floor: Vector3 = result.position
		if _action == "pickup":
			_plant_pickup_foot(foot, floor, result.normal)
			continue
		var floor_height := floor.y + 0.011
		# A planted ball can stay at the floor while the heel rises for toe-off.
		var amount := foot.weight if absf(floor_height - sole.y) < 0.32 else 0.0
		contact.y = maxf(lerpf(sole.y, floor_height, amount), floor_height)
		if contact.distance_squared_to(sole) > 0.000001:
			var ankle := _rig.get_bone_global_pose(foot.leg.z)
			var correction := (_rig.to_local(contact) - _rig.to_local(sole)).limit_length(0.27)
			if pitch < -0.02 and foot.weight < 0.08:
				correction.y += minf(0.045, -pitch)
			_solve_chain(foot.leg, ankle.origin + correction)


func _plant_pickup_foot(foot: Foot, floor: Vector3, normal: Vector3) -> void:
	# The toe joint sits inside the shoe. Align the boot's binding pose and
	# use the actual shoe's bottom, so both heel and toe clear the surface.
	var rest := _rig.get_bone_global_rest(foot.leg.z)
	var ball_rest := _rig.get_bone_rest(foot.ball)
	var local_up := (_rig.global_basis.inverse() * normal).normalized()
	var alignment := Basis(Quaternion(Vector3.UP, local_up))
	var height := rest.origin.y - _boot_floor + 0.009
	var ankle_offset := Vector3.UP * height - (rest.basis * ball_rest.origin).slide(Vector3.UP)
	var target := _rig.to_local(floor) + alignment * ankle_offset
	var knee_pole := Vector3(foot.side * 0.26, 0.62, 1.0)
	var knee_floor := _rig.to_local(floor).y + 0.14
	_solve_chain(foot.leg, target, knee_pole, knee_floor, alignment * rest.basis)
	_rig.set_bone_pose_rotation(foot.ball, ball_rest.basis.get_rotation_quaternion())


func _solve_chain(chain: Vector3i, target: Vector3, pole_guide := Vector3.ZERO,
		minimum_joint_height := -INF, end_basis := Basis.IDENTITY) -> void:
	var first := _rig.get_bone_global_pose(chain.x)
	var second := _rig.get_bone_global_pose(chain.y)
	var end := _rig.get_bone_global_pose(chain.z)
	var upper := second.origin - first.origin
	var lower := end.origin - second.origin
	var a := upper.length()
	var b := lower.length()
	var direction := (target - first.origin).normalized()
	var original := (end.origin - first.origin).normalized()
	if direction.is_zero_approx() or original.is_zero_approx():
		return
	var constrained := not pole_guide.is_zero_approx()
	var pole := pole_guide.slide(direction).normalized() if constrained else (
		Quaternion(original, direction) * upper.slide(original).normalized())
	if pole.is_zero_approx():
		return
	var distance := clampf(first.origin.distance_to(target), absf(a - b) + 0.008, a + b - 0.005)
	var along := (a * a + distance * distance - b * b) / (2.0 * distance)
	var radius := sqrt(maxf(0.0, a * a - along * along))
	var joint_center := first.origin + direction * along
	if radius > 0.001 and joint_center.y + pole.y * radius < minimum_joint_height:
		var up := Vector3.UP.slide(direction)
		if up.length_squared() > 0.0001:
			var rise := clampf((minimum_joint_height - joint_center.y) / (radius * up.length()), -1.0, 1.0)
			var across := direction.cross(up).normalized()
			var side := -1.0 if across.dot(pole) < 0.0 else 1.0
			pole = up.normalized() * rise + across * side * sqrt(1.0 - rise * rise)
	var bend := direction * along + pole * radius
	var rotate_upper := Basis(Quaternion(upper.normalized(), bend.normalized()))
	var rotate_lower := Basis(Quaternion((rotate_upper * lower).normalized(), (direction * distance - bend).normalized()))
	var first_basis := rotate_upper * first.basis
	var second_basis := rotate_lower * rotate_upper * second.basis
	var parent := _rig.get_bone_global_pose(_rig.get_bone_parent(chain.x)).basis
	_rig.set_bone_pose_rotation(chain.x, (parent.inverse() * first_basis).get_rotation_quaternion())
	_rig.set_bone_pose_rotation(chain.y, (first_basis.inverse() * second_basis).get_rotation_quaternion())
	var terminal := end_basis if constrained else end.basis
	_rig.set_bone_pose_rotation(chain.z, (second_basis.inverse() * terminal).get_rotation_quaternion())


func _reach_for_pickup() -> void:
	if not _pickup_target.is_finite() or _duration <= 0.0:
		return
	var phase := _age / _duration
	var weight := smoothstep(0.17, 0.40, phase) * (1.0 - smoothstep(0.47, 0.68, phase))
	if weight <= 0.0:
		return
	var wrist := _rig.get_bone_global_pose(_reach_arm.z)
	var target := _rig.to_local(_pickup_target) - wrist.basis * _grip_pose.origin
	# Keep the pelvis over the supporting legs. Reach by hinging the torso
	# toward the drop and extending the arm without pushing the hips into the floor.
	var hips := _rig.get_bone_global_pose(_hips)
	var hip_parent := _rig.get_bone_global_pose(_rig.get_bone_parent(_hips)).basis
	var floor_height := _rig.to_local(global_position).y
	var hip_offset := Vector3(0.0, maxf(0.0, floor_height + 0.40 - hips.origin.y), 0.0)
	var toward := (target - hips.origin).slide(Vector3.UP).limit_length(0.12)
	hip_offset += toward * weight
	_rig.set_bone_pose_position(_hips, _rig.get_bone_pose_position(_hips) + hip_parent.inverse() * hip_offset)
	_rotate_pose_bone(_hips, Vector3.RIGHT, 0.49 * weight)
	_rotate_pose_bone(_spine, Vector3.RIGHT, 0.34 * weight)
	_rotate_pose_bone(_spine, Vector3.UP, 0.29 * weight)
	wrist = _rig.get_bone_global_pose(_reach_arm.z)
	var shoulder := _rig.get_bone_global_pose(_reach_arm.x).origin
	var elbow := _rig.get_bone_global_pose(_reach_arm.y).origin
	var handle := _rig.to_local(_pickup_target)
	var arm_length := shoulder.distance_to(elbow) + elbow.distance_to(wrist.origin)
	var reach_gap := shoulder.distance_to(handle) - arm_length - _grip_pose.origin.length() * 0.90
	# When the initial crouch leaves the hand short, hinge a little further with
	# the whole torso so the arm keeps its real length. Foot IK still owns support.
	var extra_hinge := smoothstep(0.018, 0.14, reach_gap) * weight
	if extra_hinge > 0.0:
		_rotate_pose_bone(_hips, Vector3.RIGHT, 0.30 * extra_hinge)
		_rotate_pose_bone(_spine, Vector3.RIGHT, 0.17 * extra_hinge)
		wrist = _rig.get_bone_global_pose(_reach_arm.z)
		shoulder = _rig.get_bone_global_pose(_reach_arm.x).origin
	var grip_offset := wrist.basis * _grip_pose.origin
	var reach_direction := (handle - shoulder).normalized()
	var align := Quaternion(grip_offset.normalized(), reach_direction)
	var wrist_parent := _rig.get_bone_global_pose(_reach_arm.y).basis
	var reaching_basis := Basis(Quaternion.IDENTITY.slerp(align, weight * 0.73)) * wrist.basis
	_rig.set_bone_pose_rotation(_reach_arm.z, (wrist_parent.inverse() * reaching_basis).get_rotation_quaternion())
	wrist = _rig.get_bone_global_pose(_reach_arm.z)
	target = handle - wrist.basis * _grip_pose.origin
	_solve_chain(_reach_arm, wrist.origin.lerp(target, weight))


func _reach_for_draw() -> void:
	var weight := smoothstep(0.22, HANDOFF_FRACTION, _age / _duration)
	if weight <= 0.0:
		return
	var wrist := _rig.get_bone_global_pose(_reach_arm.z)
	var target := _draw_anchor().origin - wrist.basis * _grip_pose.origin
	_solve_chain(_reach_arm, wrist.origin.lerp(target, weight))


func _draw_anchor() -> Transform3D:
	var stowed := _stowed[_draw_weapon]
	var attachment := stowed.get_parent() as BoneAttachment3D
	return _rig.get_bone_global_pose(attachment.bone_idx) * stowed.transform


func _rotate_pose_bone(bone: int, direction: Vector3, angle: float) -> void:
	var parent := _rig.get_bone_global_pose(_rig.get_bone_parent(bone)).basis
	var axis := (parent.inverse() * direction).normalized()
	_rig.set_bone_pose_rotation(bone, Quaternion(axis, angle) * _rig.get_bone_pose_rotation(bone))


func _direct_hit_pose() -> void:
	if _direction.is_zero_approx():
		return
	var phase := clampf(_age / _duration, 0.0, 1.0)
	var weight := smoothstep(0.0, 0.15, phase) * (1.0 - smoothstep(0.19, 0.78, phase))
	var spine := _rig.get_bone_pose_rotation(_spine)
	_rig.set_bone_pose_rotation(_spine, spine * Quaternion(Vector3.FORWARD, _direction.x * 0.39 * weight))


func perform(action: String, duration: float, local_direction: Vector3 = Vector3.ZERO,
		alternate := "") -> void:
	_staged_weapon = ""
	_turn_left = 0.0
	_gait_launch_left = 0.0
	_draw_weapon = ""
	_draw_transferred = false
	if action != "pickup":
		_pickup_basis_valid = false
		_pickup_transferred = false
		if is_instance_valid(_held):
			_held.transform = _grip_pose
	if action == "" or action == "idle":
		_action = "idle"
		return
	_action = "guard_hit" if action == "guard" and duration > 0.0 and _player.has_animation("guard_hit") else action
	if action in STRIKES or action in ["guard", "parry", "dodge", "hit"]:
		_ready_left = 1.45
	_windup_fraction = 0.0
	_direction = local_direction
	if action == "down":
		for piece in _wardrobe:
			piece.lod_bias = 0.38
			var part := String(piece.name).to_lower()
			if part != "base" and not part.begins_with("cloth"):
				piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_age = 0.0
	_duration = maxf(0.0, duration)
	var clip := _action if alternate.is_empty() else alternate
	if action == "dodge" and alternate.is_empty():
		if _grounded and local_direction.z > 0.75 and _has_capture("dodge_hop"):
			clip = "dodge_hop"
		elif absf(local_direction.x) > absf(local_direction.z):
			var side := "dodge_l" if local_direction.x > 0.0 else "dodge_r"
			if side == "dodge_l" and local_direction.z < -0.43 and _has_capture("dodge_l_au"):
				clip = "dodge_l_au"
			elif _has_capture(side + "_ginga"):
				clip = side + "_ginga"
			elif _player.has_animation(side):
				clip = side
		elif local_direction.z < -0.2:
			_backward_dodges += 1
			if _grounded and _weapon == "hands" and _backward_dodges % 4 == 0 and _has_capture("dodge_backflip"):
				clip = "dodge_backflip"
			elif _player.has_animation("dodge_back"):
				clip = "dodge_back"
	var armed := clip + "_" + _weapon
	if _player.has_animation(armed):
		clip = armed
	if not _player.has_animation(clip):
		_action = "idle"
		return
	var seconds := _player.get_animation(clip).length
	var playback := seconds / duration if duration > 0.001 else 1.0
	_play(clip, 0.035 if action in ["hit", "parry", "dodge"] else 0.075, playback, true)


func equip(id: String) -> void:
	if _action in ["pickup", "equip"] and _duration > 0.0 and _age < _duration * HANDOFF_FRACTION:
		_staged_weapon = id
		return
	_apply_weapon(id)


func transfer_weapon(id: String) -> void:
	_staged_weapon = ""
	_apply_weapon(id)
	if _action == "pickup" and _pickup_basis_valid and is_instance_valid(_held):
		var palm := held_transform().basis.orthonormalized().get_rotation_quaternion()
		_grip_twist = palm.inverse() * _pickup_basis.orthonormalized().get_rotation_quaternion()
		_pickup_transferred = true
		_settle_grip(0.47, 0.75)
	elif id == _draw_weapon and is_instance_valid(_held):
		# The attachment can still show the previous skeleton update during this
		# tick. Match the handle that was actually visible immediately before the swap.
		var stowed := _stowed[id]
		var wrist := _rig.get_bone_global_pose(_reach_arm.z)
		var target := _rig.to_local(stowed.global_position) - wrist.basis * _grip_pose.origin
		_solve_chain(_reach_arm, target)
		var palm := held_transform().basis.orthonormalized().get_rotation_quaternion()
		_grip_twist = palm.inverse() * stowed.global_basis.orthonormalized().get_rotation_quaternion()
		_draw_transferred = true
		_draw_transfer_phase = _age / _duration
		_settle_grip(_draw_transfer_phase, 0.80)


func _settle_grip(begin: float, end: float) -> void:
	if not is_instance_valid(_held):
		return
	var settle := smoothstep(begin, end, _age / _duration)
	_held.basis = _grip_pose.basis * Basis(_grip_twist.slerp(Quaternion.IDENTITY, settle))


func perform_attack(action: String, duration: float, windup_fraction: float, contact_end_fraction: float,
		sprint_entry := false, opponent_range := INF) -> void:
	var alternate := _attack_variant(action, sprint_entry) if _captured_performance else ""
	if CLOSE_CAPTURE_REACH.has(alternate) and opponent_range > float(CLOSE_CAPTURE_REACH[alternate]):
		alternate = ""
	perform(action, duration, Vector3.ZERO, alternate if _has_capture(alternate) else "")
	_windup_fraction = windup_fraction
	_contact_end_fraction = contact_end_fraction
	# The sweep resolves on its first reachable frame. Match that frame to
	# the captured extension at 49% of the clip.
	_contact_start_pose = 0.49 if _has_capture(_playing) else 0.42


func _attack_variant(action: String, sprint_entry: bool) -> String:
	if _weapon != "hands" or action != "light2":
		_quad_followup = false
	if _weapon == "knife" and action == "light2":
		_knife_followups += 1
		return "light2_knife_thrust" if _knife_followups % 2 == 0 else ""
	if _weapon == "baton":
		if action == "light":
			_baton_openings += 1
			return "light_baton_combo" if _baton_openings % 3 == 0 else ""
		if action == "light2":
			_baton_followups += 1
			return "light2_baton_combo" if _baton_followups % 2 == 0 else ""
		if action == "heavy":
			_baton_heavies += 1
			return "heavy_baton_smash" if _baton_heavies % 2 == 0 else ""
	if _weapon != "hands":
		return ""
	match action:
		"light":
			_unarmed_openings += 1
			if _unarmed_openings % 4 == 0:
				var index := floori(float(_unarmed_openings - 1) / 4.0)
				var chosen: String = LIGHT_VARIANTS[index % LIGHT_VARIANTS.size()]
				_quad_followup = chosen == "light_quad" and _has_capture(chosen)
				return chosen
		"light2":
			_unarmed_followups += 1
			if _quad_followup:
				_quad_followup = false
				return "light2_quad"
			if _unarmed_followups % 2 == 0:
				return "light2_elbow"
		"heavy":
			if sprint_entry and _grounded:
				var index := _running_heavies % RUNNING_HEAVIES.size()
				_running_heavies += 1
				return RUNNING_HEAVIES[index]
			var index := _unarmed_heavies % HEAVY_VARIANTS.size()
			_unarmed_heavies += 1
			return HEAVY_VARIANTS[index]
		"counter":
			var index := _unarmed_counters % COUNTER_VARIANTS.size()
			_unarmed_counters += 1
			return COUNTER_VARIANTS[index]
	return ""


func perform_equip(id: String, duration: float) -> void:
	var draw := "equip_draw" if id == "baton" else "equip_draw_underarm"
	if id == "knife" and _stowed.has(id):
		_knife_draws += 1
		if _knife_draws % 2 == 0 and _has_capture("equip_draw_knife"):
			draw = "equip_draw_knife"
	var use_draw := _stowed.has(id) and _has_capture(draw)
	perform("equip", duration, Vector3.ZERO, draw if use_draw else "")
	if use_draw:
		_draw_weapon = id


func perform_dodge(duration: float, direction: Vector3, sprint_entry: bool) -> void:
	var vault := sprint_entry and _grounded and direction.z > 0.75 and _has_capture("dodge_vault")
	perform("dodge", duration, direction, "dodge_vault" if vault else "")


func perform_block(heavy: bool) -> void:
	var block := "guard_deflect" if heavy and _weapon == "hands" and _has_capture("guard_deflect") else "guard_block"
	perform("guard", 0.23, Vector3.ZERO, block if _has_capture(block) else "")


func perform_parry(duration: float) -> void:
	perform("parry", duration, Vector3.ZERO, "parry_outward" if _has_capture("parry_outward") else "")


func perform_reaction(action: String, duration: float, direction: Vector3, severity: String,
		near_defeat := false) -> void:
	var alternate := ""
	if action == "hit" and severity == "normal":
		_normal_hits += 1
		if _normal_hits % 2 == 0 and _has_capture("hit_alt"):
			alternate = "hit_alt"
		elif (_normal_hits % 6 == 3 or absf(direction.x) > 0.55) and _has_capture("hit_flinch"):
			alternate = "hit_flinch"
	elif action == "hit" and severity == "guard_break" and _has_capture("hit_getup"):
		alternate = "hit_getup"
	elif action == "hit" and severity in ["strong", "sweep"]:
		_heavy_hits += 1
		if near_defeat and _has_capture("hit_defeated"):
			alternate = "hit_defeated"
		elif _heavy_hits % 2 == 0 and _has_capture("hit_heavy_alt"):
			alternate = "hit_heavy_alt"
		elif _has_capture("hit_heavy"):
			alternate = "hit_heavy"
	elif action == "down":
		if severity == "sweep" and _has_capture("down_sweep"):
			alternate = "down_sweep"
		elif direction.z > 0.54 and severity in ["strong", "guard_break"] and _has_capture("down_back"):
			alternate = "down_back"
		elif direction.z > 0.54 and _has_capture("down_forward"):
			alternate = "down_forward"
		elif (severity in ["strong", "guard_break", "sweep"] or absf(direction.x) > 0.55) and _has_capture("down_alt"):
			alternate = "down_alt"
	perform(action, duration, direction, alternate)


func strike_contact_bone() -> String:
	if _action not in STRIKES or not _has_capture(_playing):
		return ""
	var marker: String = _player.get_animation(_playing).get_meta("source_marker", "")
	return CAPTURED_STRIKE_BONES.get(marker, "")


func is_sweep_strike() -> bool:
	return _action == "heavy" and _playing == "heavy_sweep"


func _has_capture(clip: String) -> bool:
	return _captured_performance and not clip.is_empty() and _player.has_animation(clip) and (
		_player.get_animation(clip).has_meta("captured_performance"))


func set_locomotion_grounded(grounded: bool, turn_intent := 0.0) -> void:
	_grounded = grounded
	_turn_intent = turn_intent


func set_pickup_target(target: Vector3) -> void:
	_pickup_target = target


func set_pickup_transform(target: Transform3D) -> void:
	_pickup_target = target.origin
	_pickup_basis = target.basis
	_pickup_basis_valid = target.origin.is_finite()


func held_transform() -> Transform3D:
	var grip := _held.transform if is_instance_valid(_held) else _grip_pose
	return _rig.global_transform * _rig.get_bone_global_pose(_reach_arm.z) * grip


func _apply_weapon(id: String) -> void:
	if id == _weapon:
		return
	if _belt and _weapon != "hands" and not _stowed.has(_weapon):
		_stowed[_weapon] = _make_stowed_weapon(_weapon)
	for stored_id: String in _stowed:
		_stowed[stored_id].visible = stored_id != id
	_weapon = id
	if is_instance_valid(_held):
		_held.hide()
		_held.queue_free()
		_held = null
	if id not in ["baton", "knife"]:
		return
	_held = weapon_mesh(id)
	_grip.add_child(_held)
	_held.transform = _grip_pose


func _make_stowed_weapon(id: String) -> Node3D:
	var weapon := weapon_mesh(id)
	if id == "baton" and _baton_sheath:
		_baton_sheath.add_child(weapon)
		weapon.transform = _sheath_pose
		return weapon
	_belt.add_child(weapon)
	if id == "knife":
		var leather := _material(Color(0.105, 0.092, 0.072), 0.0, 0.89)
		_rod(weapon, 0.028, 0.021, 0.05, 0.247, leather).scale.z = 0.53
		weapon.position = Vector3(-0.205, -0.02, -0.045)
		weapon.rotation = Vector3(1.42, -0.11, -0.19)
	else:
		weapon.position = Vector3(-0.182, 0.016, -0.139)
		weapon.rotation = Vector3(1.58, 0.41, 0.04)
	return weapon


func _play(clip: String, blend: float, speed: float, restart := false) -> void:
	var animation := _player.get_animation(clip)
	if clip in ["idle", "idle_armed", "idle_ready", "idle_fight", "idle_knife", "side_l_ready"] or CYCLE_DISTANCE.has(clip) \
			or (clip.begins_with("guard_") and clip not in ["guard_deflect", "guard_block"]) \
			or (clip == "guard" and _has_capture(clip)):
		animation.loop_mode = Animation.LOOP_LINEAR
	if clip != _playing or restart:
		if restart and clip == _playing:
			_player.seek(0.0)
		_player.play(clip, blend)
		_playing = clip
	_player.speed_scale = speed


static func weapon_mesh(id: String) -> Node3D:
	var prop := Node3D.new()
	prop.name = "UtilityKnife" if id == "knife" else "WornBaton"
	var steel := _material(Color(0.31, 0.33, 0.34), 0.74, 0.43)
	var guard := _material(Color(0.14, 0.15, 0.14), 0.50, 0.53)
	var handle := _material(Color(0.10, 0.086, 0.062), 0.06, 0.88)
	if id == "knife":
		_rod(prop, 0.018, 0.016, -0.064, 0.062, handle).scale.x = 0.78
		for line: int in range(9):
			var z := -0.054 + float(line) * 0.012
			_rod(prop, 0.0182, 0.017, z, z + 0.003, guard).scale.x = 0.80
		_rod(prop, 0.027, 0.026, 0.060, 0.072, guard).scale.x = 0.58
		_rod(prop, 0.017, 0.017, -0.070, -0.062, guard).scale.x = 0.82
		var blade := MeshInstance3D.new()
		blade.name = "Beveled steel"
		blade.mesh = _knife_profile()
		blade.material_override = steel
		prop.add_child(blade)
	elif id == "baton":
		_rod(prop, 0.021, 0.017, -0.075, 0.46, steel)
		_rod(prop, 0.023, 0.022, -0.078, 0.079, handle)
		for line: int in range(8):
			var z := -0.068 + float(line) * 0.019
			_rod(prop, 0.024, 0.024, z, z + 0.006, handle)
		_rod(prop, 0.026, 0.026, -0.081, -0.069, guard)
		_rod(prop, 0.024, 0.024, 0.070, 0.087, guard)
		_rod(prop, 0.022, 0.021, 0.447, 0.464, guard)
	return prop


static func _material(color: Color, metal: float, rough: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metal
	material.roughness = rough
	return material


static func _rod(parent: Node3D, near: float, far: float, start: float, end: float, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.height = end - start
	mesh.top_radius = far
	mesh.bottom_radius = near
	mesh.radial_segments = 12
	mesh.rings = 0
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position.z = (start + end) * 0.5
	part.rotation.x = PI * 0.5
	part.material_override = material
	parent.add_child(part)
	return part


static func _knife_profile() -> ArrayMesh:
	var vertices: Array[Vector3] = [
		Vector3(-0.020, 0.0, 0.066), Vector3(0.020, 0.0, 0.066),
		Vector3(0.018, 0.0, 0.176), Vector3(-0.010, 0.0, 0.225),
		Vector3(-0.020, 0.0, 0.190), Vector3(-0.004, 0.006, 0.117),
		Vector3(-0.004, -0.006, 0.117),
	]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for index: int in range(5):
		var next := (index + 1) % 5
		for vertex: int in [index, next, 5, next, index, 6]:
			surface.add_vertex(vertices[vertex])
	surface.generate_normals()
	return surface.commit()
