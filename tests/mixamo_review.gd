extends "combat_route.gd"
## Staged ranges and enemy commitments isolate each clip. Player commands use gameplay input.

const Enemy := preload("res://actors/combat_enemy.gd")
const MARK := Vector3(0.0, 0.12, 8.7)
const BONES := ["pelvis", "head", "lowerarm_l", "lowerarm_r", "hand_l", "hand_r",
	"foot_l", "foot_r", "ball_l", "ball_r"]
const SOURCES := {"light": "Boxing", "light2": "Boxing", "light2_elbow": "Elbow Punch",
	"heavy": "Martelo 2", "heavy_kick": "Kicking", "heavy_roundhouse": "Roundhouse Kick",
	"counter": "Chapa-Giratoria", "light_knife": "Stable Sword Inward Slash", "light2_knife": "Stabbing",
	"light_baton": "Standing Melee Attack Horizontal", "heavy_baton": "Standing Melee Attack Downward",
	"hit": "Reaction", "hit_alt": "Taking Punch", "down": "Death From Right", "down_alt": "Dying"}
const SOURCE_MARKERS := {"RightHand": "hand_r", "LeftHand": "hand_l", "RightForeArm": "lowerarm_r",
	"LeftForeArm": "lowerarm_l", "LeftToeBase": "ball_l", "RightToeBase": "ball_r",
	"LeftLeg": "calf_l", "RightLeg": "calf_r"}

var trial := "setup"
var trace: FileAccess
var rival: CharacterBody3D
var review_camera := Camera3D.new()
var caption := Label.new()
var fallback := false
var sample_impacts: Array[Dictionary] = []


func _ready() -> void:
	route = "captured-combat"
	capture_dir = OS.get_environment("UNDERPASS_MIXAMO_REVIEW")
	fallback = "--fallback" in OS.get_cmdline_user_args()
	if capture_dir.is_empty() or OS.get_environment("UNDERPASS_DATA_DIR").is_empty():
		push_error("Supply a review directory and separate player profile.")
		get_tree().quit(2)
		return
	trace = FileAccess.open(capture_dir.path_join("poses.jsonl"), FileAccess.WRITE)
	if trace == null:
		push_error("Cannot write poses.jsonl in " + capture_dir)
		get_tree().quit(2)
		return
	if DisplayServer.get_name() != "headless":
		get_window().set_flag(Window.FLAG_NO_FOCUS, true)
	game = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	add_child(game)
	add_child(review_camera)
	var labels := CanvasLayer.new()
	add_child(labels)
	caption.position = Vector2(22, 13)
	caption.add_theme_font_size_override("font_size", 20)
	caption.add_theme_constant_override("outline_size", 5)
	labels.add_child(caption)
	study.call_deferred()


func _physics_process(_delta: float) -> void:
	pass


func study() -> void:
	await frames(8)
	await gui_click(["enter the crossing"])
	if failed: return
	player = game.player
	game.set_physics_process(false)
	game.hud.hide()
	if OS.get_environment("UNDERPASS_MIXAMO_ASSETS_ONLY") == "1":
		audit_libraries()
		finish()
		return
	player.impact.connect(record_impact)
	await stage_rival("standard", "hands", 1.03)
	await attack("boxing-right", "LMB", "light", "light", "hand_r", "hit")
	await position_pair(1.03)
	await attack("boxing-left", "LMB", "light2", "light2", "hand_l", "hit_alt")
	await position_pair(1.03)
	await attack("boxing-repeat", "LMB", "light", "light", "hand_r")
	await position_pair(1.03)
	await attack("elbow", "LMB", "light2", "light2_elbow", "lowerarm_r")
	await position_pair(1.18)
	await attack("martelo", "Q", "heavy", "heavy", "ball_l")
	await position_pair(1.10)
	await attack("kick", "Q", "heavy", "heavy_kick", "ball_l")
	await position_pair(1.10)
	await attack("roundhouse", "Q", "heavy", "heavy_roundhouse", "ball_l")
	await stage_rival("standard", "knife", 1.16)
	if failed: return
	trial = "counter-setup"
	log_event("fixture", {"name": "opponent starts a light attack"})
	check(rival.try_attack(false), "Stage an opponent commitment for the real parry")
	while not failed and rival.action == "light" and rival.attack_progress < 0.39:
		await frames(1)
	mouse(MOUSE_BUTTON_RIGHT, true)
	log_event("input", {"control": "RMB down"})
	for _tick in 19:
		if player.action == "parry": break
		await frames(1)
	mouse(MOUSE_BUTTON_RIGHT, false)
	check(player.action == "parry", "Right mouse input parries the staged opponent strike")
	await attack("chapa-counter", "LMB", "counter", "counter", "ball_l")
	await stage_rival("standard", "hands", 1.17)
	await equip_from_input(KEY_2, "knife")
	await attack("knife-inward", "LMB", "light", "light_knife", "hand_r")
	await position_pair(1.17)
	await attack("knife-follow-up", "LMB", "light2", "light2_knife", "hand_r")
	await stage_rival("heavy", "hands", 1.31)
	await equip_from_input(KEY_3, "baton")
	await attack("baton-horizontal", "LMB", "light", "light_baton", "hand_r")
	await position_pair(1.31)
	if failed: return
	rival.hp = 1.0
	await attack("baton-overhead", "Q", "heavy", "heavy_baton", "hand_r", "down_alt", 101)
	await stage_rival("standard", "hands", 1.03)
	await equip_from_input(KEY_1, "hands")
	if failed: return
	rival.hp = 1.0
	await attack("death-from-right", "LMB", "light", "light", "hand_r", "down", 101)
	if not fallback and not failed: audit_libraries()
	finish()


func finish() -> void:
	if failed: return
	trace.close()
	caption.text = "Captured combat review complete"
	game.sound.stop_audio()
	await frames(26)
	print("PASS captured combat review (%s, %d checks)" % ["fallback" if fallback else "captured", checked])
	get_tree().quit()


func stage_rival(role: String, weapon: String, distance: float) -> void:
	if failed: return
	if is_instance_valid(rival):
		game.people.remove_child(rival)
		rival.queue_free()
	rival = Enemy.new()
	rival.set("role", role)
	rival.set("weapon", weapon)
	game.people.add_child(rival)
	rival.impact.connect(record_impact)
	await position_pair(distance)


func position_pair(distance: float) -> void:
	if failed: return
	player.position = MARK
	player.velocity = Vector3.ZERO
	player.yaw = 0.0
	player.reset_camera()
	player.stamina = 100.0
	rival.position = MARK + Vector3.FORWARD * distance
	rival.rotation.y = 0.0
	rival.velocity = Vector3.ZERO
	rival.hp = rival.max_hp
	review_camera.fov = 44.0
	review_camera.position = Vector3(3.3, 1.43, MARK.z + 0.63)
	review_camera.look_at(MARK + Vector3(0, 0.74, -0.52))
	review_camera.make_current()
	await frames(11)
	check(player.is_on_floor() and rival.is_on_floor(), "Both staged opponents start on the crossing floor")


func equip_from_input(code: Key, weapon: String) -> void:
	if failed: return
	trial = "select-" + weapon
	if not game.owned.has(weapon):
		game.owned.append(weapon)
		log_event("fixture", {"name": "grant inventory item", "weapon": weapon})
	log_event("input", {"control": OS.get_keycode_string(code)})
	await tap(code)
	await wait_for_idle()
	check(player.weapon == weapon and equipment_matches(weapon), "Equipment key transfers the staged " + weapon)


func attack(label: String, control: String, action: String, wanted_clip: String,
		marker: String, reply := "", last_tick := 0) -> void:
	if failed: return
	trial = label
	caption.text = label.capitalize().replace("-", " ") + "   ·   " + control
	sample_impacts.clear()
	if fallback:
		if marker.begins_with("ball_"): marker = "hand_r"
		if wanted_clip == "light2_elbow": marker = "hand_l"
	var body: CharacterBody3D = player
	var visual := body.get_node("Visual") as Node3D
	var rival_visual := rival.get_node("Visual")
	var floor_y: float = body.global_position.y
	var start := Engine.get_physics_frames()
	var phases: Array[String] = []
	var played_clip := ""
	var source := ""
	var active_marker := ""
	var reaction := ""
	var reaction_source := ""
	var clip_length := 0.0
	var clip_track_count := 0
	var hit_poses: Array[Vector3] = []
	var first_marker := visual.to_local(bone_position(visual, marker))
	var excursion := 0.0
	var highest_foot := -INF
	var lowest_foot := INF
	var lowest_hand := INF
	var highest_hand := -INF
	var final_head_y := INF
	var grip_error := 0.0
	var grip_angle := 0.0
	var clip_position := -1.0
	var source_time_regressions := 0
	var planted_samples := 0
	var active_ticks := 0
	var windup_tick := 0
	var first_active_tick := 0
	var nearest_active := INF
	var marker_at_impact := INF
	var peak_world := Vector3.ZERO
	var after_pose := Vector3.ZERO
	log_event("input", {"control": control, "range": body.position.distance_to(rival.position)})
	press(control, true)
	await frames(1)
	press(control, false)
	for sample in 120:
		await frames(1)
		if failed: return
		var frame := Engine.get_physics_frames() - start
		var current := String(visual._player.current_animation)
		var joint := bone_position(visual, marker)
		var contact := strike_marker(visual, body.get("weapon"), marker)
		var feet := minf(bone_position(visual, "ball_l").y, bone_position(visual, "ball_r").y) - floor_y
		var current_head := bone_position(rival_visual, "head")
		if rival.get("action") in ["hit", "down"]:
			var victim_clip := String(rival_visual._playing)
			if reaction.is_empty():
				reaction = victim_clip
				reaction_source = capture_source(rival_visual._player.get_animation(victim_clip))
			hit_poses.append(current_head)
			final_head_y = current_head.y - floor_y
			if hit_poses.size() == 6 and reply.begins_with("hit"):
				capture_pose(label + "-recoil")
		write_pose(body, visual, frame, "attacker")
		write_pose(rival, rival_visual, frame, "target")
		if body.action != action:
			if not played_clip.is_empty() and frame >= last_tick: break
			continue
		if played_clip.is_empty():
			played_clip = current
			windup_tick = frame
			var animation: Animation = visual._player.get_animation(current)
			source = capture_source(animation)
			if visual.has_method("strike_contact_bone"):
				active_marker = String(visual.call("strike_contact_bone"))
			clip_track_count = animation.get_track_count() if animation else 0
			clip_length = animation.length if animation else 0.0
			log_event("clip", {"name": current, "source": source, "seconds": clip_length,
				"resource": animation.resource_path if animation else "", "meta": animation.get_meta_list() if animation else []})
		elif current.is_empty() and clip_position >= 0.95 * clip_length:
			# A one-shot can finish one physics step before the gameplay state resets.
			continue
		check(current == played_clip, label + " keeps the selected animation throughout its action")
		var phase: String = body.attack_phase
		if phase not in phases:
			phases.append(phase)
			if phase == "active": first_active_tick = frame
			log_event("phase", {"name": phase, "elapsed_ticks": frame})
			if phase in ["active", "recovery"]: capture_pose(label + "-" + phase)
		var time: float = visual._player.current_animation_position
		if time < clip_position - 0.001: source_time_regressions += 1
		clip_position = time
		after_pose = joint
		# The older pose was on screen when the physics event fired. Use the
		# completed pose from that physics step and the victim origin at impact.
		if not sample_impacts.is_empty() and sample_impacts[0].tick + 1 == Engine.get_physics_frames():
			var origin: Array = sample_impacts[0].victim_origin
			marker_at_impact = capsule_distance(contact, rival, Vector3(origin[0], origin[1], origin[2]))
		excursion = maxf(excursion, visual.to_local(joint).distance_to(first_marker))
		highest_foot = maxf(highest_foot, joint.y - floor_y if marker.begins_with("ball_") else feet)
		lowest_foot = minf(lowest_foot, feet)
		if feet < 0.19: planted_samples += 1
		if phase == "active":
			active_ticks += 1
			var distance := capsule_distance(contact, rival)
			if distance < nearest_active:
				nearest_active = distance
				peak_world = contact
		lowest_hand = minf(lowest_hand, bone_position(visual, "hand_r").y - floor_y)
		highest_hand = maxf(highest_hand, bone_position(visual, "hand_r").y - floor_y)
		if is_instance_valid(visual._held):
			var socket: Transform3D = visual.held_transform()
			var prop: Transform3D = visual._held.global_transform
			grip_error = maxf(grip_error, prop.origin.distance_to(socket.origin))
			grip_angle = maxf(grip_angle, rotation_error(prop, socket))
	var ending_tick := Engine.get_physics_frames() - start
	check(phases == ["windup", "active", "recovery"] and windup_tick <= 3
		and first_active_tick in range(8, 30) and active_ticks >= 3, label + " has responsive and ordered attack phases")
	check(clip_track_count >= 30 and source_time_regressions == 0 and clip_position >= 0.9 * clip_length,
		label + " advances a full, one-shot body animation")
	check(excursion > 0.12 and planted_samples >= 4, label + " moves the strike marker and places a foot")
	for foot in ["ball_l", "ball_r"]:
		var settled_height := bone_position(visual, foot).y - floor_y
		check(settled_height >= -0.04 and settled_height < 0.12, label + " returns both feet toward the floor")
	check(grip_error < 0.012 and grip_angle < 0.06, label + " keeps the held mesh aligned with the posed wrist socket")
	check(sample_impacts.size() == 1 and sample_impacts[0].kind in ["hit", "counter"]
		and sample_impacts[0].phase == "active", label + " lands exactly one gameplay impact during the active phase")
	if not fallback:
		check(clip_id(played_clip) == wanted_clip, "%s used %s, expected %s" % [label, played_clip, wanted_clip])
		check(source == SOURCES[wanted_clip], "%s plays the expected captured source, got %s" % [label, source])
		check(active_marker == marker, "%s reports active marker %s, expected %s" % [label, active_marker, marker])
		check(nearest_active < 0.09, "%s visible strike stays %.3f m from the target capsule" % [label, nearest_active])
		check(marker_at_impact < 0.09, "%s visible strike is %.3f m from the capsule on the impact tick" % [label, marker_at_impact])
		check(lowest_foot >= -0.04, "%s toe marker stays within floor tolerance (%.3f m)" % [label, lowest_foot])
		if not reply.is_empty():
			check(clip_id(reaction) == reply, "%s used victim animation %s, expected %s" % [label, reaction, reply])
			check(reaction_source == SOURCES[reply], "%s uses the expected captured reaction, got %s" % [label, reaction_source])
		if marker.begins_with("ball_"):
			check(highest_foot > 0.52, label + " has a visibly airborne striking foot")
		if label == "baton-overhead":
			check(highest_hand - lowest_hand > 0.38, "Overhead baton action visibly lifts and lowers the wrist")
	if reply.begins_with("down"):
		check(hit_poses.size() >= 16 and rival.hp <= 0.0 and final_head_y < 0.55,
			"Lethal impact leaves the head low on the floor")
		if hit_poses.size() >= 16:
			check(hit_poses[-1].distance_to(hit_poses[-12]) < 0.025, "The final fall pose remains in place")
		await capture_pose(label + "-down-held")
	elif not reply.is_empty() and not hit_poses.is_empty():
		check(hit_poses[0].distance_to(hit_poses.back()) > 0.08, label + " moves the target's head during recoil")
	var result := {"clip": played_clip, "source": source, "reply": reaction, "reply_source": reaction_source,
		"marker": marker, "runtime_marker": active_marker, "local_marker_excursion_m": excursion,
		"highest_foot_m": highest_foot, "lowest_foot_m": lowest_foot, "grip_error_m": grip_error,
		"grip_error_rad": grip_angle, "windup_tick": windup_tick, "first_active_tick": first_active_tick,
		"active_ticks": active_ticks, "ending_tick": ending_tick,
		"nearest_active_marker_m": nearest_active, "marker_at_impact_m": marker_at_impact,
		"closest_marker": xyz(peak_world), "last_marker": xyz(after_pose)}
	if reply.begins_with("down"): result["final_head_m"] = final_head_y
	log_event("report", result)
	print("MIXAMO %s %s" % [label, JSON.stringify(result)])
	trace.flush()


func press(control: String, down: bool) -> void:
	if control == "LMB":
		mouse(MOUSE_BUTTON_LEFT, down)
	else:
		key(KEY_Q, down)


func record_impact(attacker, victim, kind: String, at: Vector3) -> void:
	var detail := {"kind": kind, "role": attacker.role, "action": attacker.action,
		"phase": attacker.attack_phase, "progress": attacker.attack_progress,
		"victim_health": victim.hp, "victim_origin": xyz(victim.global_position), "position": xyz(at)}
	sample_impacts.append(detail)
	log_event("impact", detail)


func write_pose(actor: CharacterBody3D, visual: Node3D, elapsed: int, side: String) -> void:
	var pose := {}
	for bone: String in BONES:
		pose[bone] = xyz(bone_position(visual, bone))
	var socket = null
	var tip = null
	if is_instance_valid(visual._held):
		var grip: Transform3D = visual.held_transform()
		socket = xyz(grip.origin)
		tip = xyz(strike_marker(visual, actor.get("weapon"), "hand_r"))
	log_event("pose", {"elapsed_tick": elapsed, "side": side, "role": actor.get("role"),
		"clip": String(visual._player.current_animation),
		"clip_seconds": visual._player.current_animation_position if visual._player.is_playing() else null,
		"action": actor.get("action"), "phase": actor.get("attack_phase"), "root": xyz(actor.global_position),
		"bones": pose, "socket": socket, "prop_tip": tip})


func bone_position(visual: Node3D, bone: String) -> Vector3:
	var rig: Skeleton3D = visual._rig
	return rig.to_global(rig.get_bone_global_pose(rig.find_bone(bone)).origin)


func strike_marker(visual: Node3D, weapon: String, name: String) -> Vector3:
	if weapon == "baton": return visual.held_transform() * Vector3(0.0, 0.0, 0.464)
	if weapon == "knife": return visual.held_transform() * Vector3(-0.010, 0.0, 0.225)
	if name.begins_with("hand_"): return bone_position(visual, "middle_03_" + name.right(1))
	return bone_position(visual, name)


func capsule_distance(point: Vector3, actor: CharacterBody3D, feet := Vector3.INF) -> float:
	var origin := feet if feet.is_finite() else actor.global_position
	var radius: float = actor.get("capsule_radius")
	var height: float = actor.get("capsule_height")
	var axis := origin + Vector3.UP * clampf(point.y - origin.y, radius, height - radius)
	return point.distance_to(axis) - radius


func rotation_error(first: Transform3D, second: Transform3D) -> float:
	return first.basis.orthonormalized().get_rotation_quaternion().angle_to(
		second.basis.orthonormalized().get_rotation_quaternion())


func xyz(point: Vector3) -> Array[float]:
	return [point.x, point.y, point.z]


func clip_id(clip: String) -> String:
	return clip.get_slice("/", clip.get_slice_count("/") - 1)


func capture_source(animation: Animation) -> String:
	if animation == null or not animation.has_meta("captured_performance"): return ""
	var value := String(animation.get_meta("mixamo_source", "")).get_file()
	return value.trim_suffix(".fbx")


func log_event(event: String, detail: Dictionary) -> void:
	detail.merge({"trial": trial, "tick": Engine.get_physics_frames(), "event": event})
	trace.store_line(JSON.stringify(detail))


func capture_pose(filename: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	check(image != null and image.save_jpg(capture_dir.path_join(filename + ".jpg"), 0.93) == OK,
		"Save native still " + filename)


func audit_libraries() -> void:
	# Direct evaluation of the installed clips on the runtime rigs. The input
	# trials above exercise gameplay timing, state selection and hit resolution.
	var manifest_dir := OS.get_environment("UNDERPASS_MIXAMO_MANIFEST_DIR")
	var audited := 0
	var unique_sources := {}
	for role in ["civilian", "standard", "heavy"]:
		trial = "asset-audit-" + role
		var subject := Enemy.new()
		subject.role = role
		game.people.add_child(subject)
		subject.set_physics_process(false)
		var visual := subject.get_node("Visual") as Node3D
		var rig: Skeleton3D = visual._rig
		var animation_player: AnimationPlayer = visual._player
		var clips: Array[String] = []
		for id in animation_player.get_animation_list():
			var source := capture_source(animation_player.get_animation(id))
			if not source.is_empty():
				clips.append(id)
				unique_sources[source] = true
		check(rig.get_bone_count() == 53 and clips.size() >= SOURCES.size(), role + " loads the captured library on its 53-joint rig")
		var manifest := {}
		if not manifest_dir.is_empty():
			var path := manifest_dir.path_join(role + "-clips.json")
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
			check(parsed is Dictionary, "Read capture manifest " + path)
			if parsed is Dictionary:
				manifest = parsed
				var expected := manifest.keys()
				expected.sort()
				clips.sort()
				check(expected == clips, role + " installs every capture in the supplied manifest")
		for id in clips:
			audit_clip(role, visual, id, manifest.get(id, {}))
			if failed: break
			audited += 1
		game.people.remove_child(subject)
		subject.queue_free()
		if failed: break
	log_event("asset-audit-summary", {"variants": audited, "unique_sources": unique_sources.size(),
		"manifest": not manifest_dir.is_empty()})
	if not failed: print("PASS installed capture libraries (%d role variants across %d source clips)" % [audited, unique_sources.size()])


func audit_clip(role: String, visual: Node3D, id: String, manifest: Dictionary) -> void:
	var rig: Skeleton3D = visual._rig
	var mixer: AnimationPlayer = visual._player
	var clip := mixer.get_animation(id)
	var label := role + "/" + id
	for field: String in ["mixamo_source", "mixamo_peak", "source_marker"]:
		check(clip.has_meta(field), label + " declares " + field)
	for field: String in manifest:
		var value = clip.get_meta(field) if clip.has_meta(field) else null
		check(value == manifest[field], label + " preserves source " + field)
	var animation_root := mixer.get_node(mixer.root_node)
	var valid_paths := true
	for track in clip.get_track_count():
		var path := clip.track_get_path(track)
		valid_paths = (valid_paths and clip.track_get_key_count(track) > 0
			and animation_root.get_node_or_null(NodePath(path.get_concatenated_names())) == rig
			and path.get_subname_count() == 1 and rig.find_bone(path.get_subname(0)) >= 0)
	check(valid_paths and clip.length > 0.0 and clip.get_track_count() >= 30, label + " has playable tracks on the shipped rig")
	if failed: return
	var weapon := "hands"
	if id.contains("_knife"): weapon = "knife"
	if id.contains("_baton"): weapon = "baton"
	visual.equip(weapon)
	mixer.stop()
	rig.reset_bone_poses()
	if mixer.has_animation("RESET"):
		mixer.play("RESET", 0.0)
		mixer.seek(0.0, true)
	var reference: Array[Transform3D] = []
	for bone in rig.get_bone_count(): reference.append(rig.get_bone_global_pose(bone))
	mixer.play(id, 0.0)
	var source_marker := String(clip.get_meta("source_marker"))
	var marker: String = SOURCE_MARKERS.get(source_marker, "")
	check(source_marker.is_empty() or not marker.is_empty(), label + " has a recognized source strike marker")
	var pelvis := rig.find_bone("pelvis")
	var first := Vector3.ZERO
	var previous := Vector3.ZERO
	var planar := 0.0
	var step := 0.0
	var changed := 0.0
	var motion := 0.0
	var first_bones: Array[Vector3] = []
	var toes := INF
	var head_y := INF
	var reach := -INF
	var reach_side := 0.0
	var tip_facing = null
	var finite := true
	var samples := maxi(20, ceili(clip.length * 30.0))
	for frame in samples + 1:
		var phase := float(frame) / samples
		mixer.seek(phase * clip.length, true)
		for bone in rig.get_bone_count():
			var pose := rig.get_bone_global_pose(bone)
			finite = finite and pose.is_finite() and pose.basis.determinant() > 0.0
			changed = maxf(changed, pose.origin.distance_to(reference[bone].origin))
			if frame == 0: first_bones.append(pose.origin)
			else: motion = maxf(motion, pose.origin.distance_to(first_bones[bone]))
		var position := rig.get_bone_global_pose(pelvis).origin
		if frame == 0:
			first = position
		else:
			step = maxf(step, position.distance_to(previous))
		previous = position
		planar = maxf(planar, Vector2(position.x - first.x, position.z - first.z).length())
		for side in ["ball_l", "ball_r"]:
			toes = minf(toes, visual.to_local(bone_position(visual, side)).y)
		head_y = visual.to_local(bone_position(visual, "head")).y
		if not marker.is_empty() and phase >= 0.42 and phase <= 0.59:
			var hit_point := strike_marker(visual, weapon, marker)
			var local := visual.to_local(hit_point)
			if local.z > reach:
				reach = local.z
				reach_side = local.x
				if weapon != "hands":
					var origin: Vector3 = visual.held_transform().origin
					tip_facing = (hit_point - origin).normalized().dot(visual.global_basis.z.normalized())
	var result := {"role": role, "clip": id, "source": capture_source(clip), "samples": samples + 1,
		"root_planar_m": planar, "largest_pelvis_step_m": step, "min_toe_height_m": toes,
		"end_head_height_m": head_y, "max_bone_change_from_rest_m": changed, "max_bone_motion_m": motion,
		"strike_marker": marker, "forward_reach_m": reach if is_finite(reach) else null,
		"side_at_max_reach_m": reach_side if is_finite(reach) else null, "tip_forward_dot": tip_facing}
	log_event("asset-audit", result)
	check(finite and changed > 0.025 and motion > 0.015, label + " moves finite, non-inverted bones away from rest")
	check(planar < 0.75 and step < 0.28, "%s pelvis travel stays bounded (%.3f/%.3f m)" % [label, planar, step])
	check(toes > -0.16, "%s toe markers do not invert below the floor (%.3f m)" % [label, toes])
	if id.begins_with("down"):
		check(head_y < 0.60, "%s holds a low endpoint (%.3f m)" % [label, head_y])
