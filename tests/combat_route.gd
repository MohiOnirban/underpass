extends Node
## Walks the configured shipping scene using physical keys, mouse events and GUI clicks.
## The director and actors are observed but never commanded by this driver.

const REPLAY_DEVICE := 42
const HANDOFF_ROUTES := ["encounter","equipment","edge-pickup"]

var game
var player
var route := ""
var failed := false
var checked := 0
var held := {}
var impacts := {}
var seen := {}
var origins := {}
var greatest_live := 0
var boarding_clock_start := -1.0
var gate_open_at := -1.0
var arrivals := {}
var descended := {}
var stair_contacts := 0
var later_contacts := {}
var opening_until := 0.0
var next_attack := 0.0
var evade_again := 0.0
var last_target := 0
var sidestep_until := 0.0
var recovery_strafes := 0
var phases := {}
var health_before := {}
var capture_dir := ""
var event_log: FileAccess
var capture_count := 0
var camera_samples := 0
var obstructed_samples := 0
var positions := {}
var maximum_step := 0.0
var minimum_stamina := 100.0
var minimum_separation := INF
var minimum_capsule_gap := INF
var maximum_attackers := 0
var clear_views := 0
var cropped_views := 0
var was_on_south_stair := false
var was_on_north_stair := false
var current_wave := 0
var pickup_floor_model: Node3D
var measured_equipment: Array[String] = []
var opening_hand_contacts := {}
var opponent_windups := {}
var shortest_warning := INF
var shortest_heavy_warning := INF

func _opponent_cue(kind: String, _at: Vector3, who: CharacterBody3D) -> void:
	if kind == "windup":
		opponent_windups[who.get_instance_id()] = [Engine.get_physics_frames(), who.get("action")]

# Desktop pointer motion can arrive while the app captures the mouse. Keep the
# route's generated motion independent of the desktop when recording a test.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.device != REPLAY_DEVICE:
		get_viewport().set_input_as_handled()

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or args[0] not in ["encounter","equipment","edge-pickup","camera","crossing","wall","retry","pressure","interrupted-pickup","survival","ferry-call","health"] or OS.get_environment("UNDERPASS_DATA_DIR").is_empty():
		push_error("Supply an isolated UNDERPASS_DATA_DIR and a supported combat route.")
		get_tree().quit(2)
		return
	route = args[0]
	capture_dir = OS.get_environment("UNDERPASS_COMBAT_CAPTURE_DIR")
	if not capture_dir.is_empty():
		# Keep real desktop keypresses out of unattended movie captures.
		get_window().set_flag(Window.FLAG_NO_FOCUS, true)
		DirAccess.make_dir_recursive_absolute(capture_dir)
		event_log = FileAccess.open(capture_dir.path_join("events.tsv"), FileAccess.WRITE)
		if event_log == null:
			push_error("Cannot create capture event log in " + capture_dir)
			get_tree().quit(2)
			return
		event_log.store_line("physics_tick\tprocess_frame\tgame_seconds\tevent\tplayer_position\tplayer_hp\tplayer_stamina")
	var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	if scene == null:
		push_error("The project's configured main scene did not load.")
		get_tree().quit(1)
		return
	game = scene.instantiate()
	add_child(game)
	call_deferred("_play")

func check(condition: bool, description: String) -> void:
	if failed: return
	checked += 1
	if not condition:
		failed = true
		var location := str(player.position) if is_instance_valid(player) else "title"
		push_error("FAIL %s at frame %d: %s. state=%s wave=%s player=%s interactions=%s" % [route, Engine.get_physics_frames(), description, game.state, game.wave, location, impacts])
		get_tree().quit(1)

func frames(count: int) -> void:
	for _frame in count:
		await get_tree().physics_frame

func key(code: Key, down: bool) -> void:
	if held.get(code, false) == down: return
	held[code] = down
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func mouse(button: MouseButton, down: bool) -> void:
	var id := -int(button)
	if held.get(id, false) == down: return
	held[id] = down
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = get_viewport().get_visible_rect().get_center()
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap(code: Key) -> void:
	key(code, true)
	await frames(1)
	key(code, false)
	await frames(1)

func aim_yaw(target_yaw: float, turn_limit := 0.13) -> void:
	var rotation_needed := clampf(angle_difference(player.yaw, target_yaw), -turn_limit, turn_limit)
	if absf(rotation_needed) < 0.0004: return
	var event := InputEventMouseMotion.new()
	event.device = REPLAY_DEVICE
	event.screen_relative = Vector2(-rotation_needed / (player.MOUSE_RADIANS * player.sensitivity), 0)
	event.relative = event.screen_relative
	get_viewport().push_input(event, true)

func aim(toward: Vector3) -> void:
	if toward.length_squared() > 0.001:
		aim_yaw(atan2(-toward.x, -toward.z) - player.camera.orbit_adjustment)

func movement(direction: Vector3, sprint := false) -> void:
	var local := direction.normalized().rotated(Vector3.UP, -player.yaw - player.camera.orbit_adjustment)
	key(KEY_W, local.z < -0.38)
	key(KEY_S, local.z > 0.38)
	key(KEY_A, local.x < -0.38)
	key(KEY_D, local.x > 0.38)
	key(KEY_SHIFT, sprint and direction.length_squared() > 0.01)

func gui_click(labels: Array) -> void:
	await frames(3)
	var visible_labels: Array[String] = []
	for node in game.hud.find_children("*", "Button", true, false):
		var button := node as Button
		if not button.is_visible_in_tree() or button.disabled: continue
		visible_labels.append(button.text)
		var matches := false
		for label: String in labels:
			if button.text.to_lower().contains(label): matches = true
		if not matches: continue
		var point := button.get_global_rect().get_center()
		check(get_viewport().get_visible_rect().has_point(point), "Button center is inside the viewport for " + button.text)
		if route == "retry":
			for _tab in 24:
				if button.has_focus(): break
				await tap(KEY_TAB)
			check(button.has_focus(), "Keyboard can focus " + button.text)
			await tap(KEY_ENTER)
			await frames(2)
			return
		var motion := InputEventMouseMotion.new()
		motion.device = REPLAY_DEVICE
		motion.position = point
		get_viewport().push_input(motion, true)
		for down: bool in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
			event.position = point
			event.pressed = down
			get_viewport().push_input(event, true)
			await frames(1)
		await frames(2)
		return
	check(false, "Missing visible button %s among %s" % [labels, visible_labels])

func mark(label: String, still := true) -> void:
	if seen.has(label): return
	seen[label] = true
	var where := str(player.global_position) if is_instance_valid(player) else "-"
	var tick := Engine.get_physics_frames()
	var process_frame := Engine.get_process_frames()
	print("EVENT %s tick=%d process_frame=%d game=%.2f position=%s" % [label, tick, process_frame, game.elapsed, where])
	if event_log:
		event_log.store_line("%d\t%d\t%.3f\t%s\t%s\t%.1f\t%.1f" % [tick, process_frame, game.elapsed, label, where, player.hp if is_instance_valid(player) else 0.0, player.stamina if is_instance_valid(player) else 0.0])
		event_log.flush()
		if still and DisplayServer.get_name() != "headless":
			capture_count += 1
			capture_after_draw("%02d-%s.png" % [capture_count, label])

func capture_after_draw(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var frame := get_viewport().get_texture().get_image()
	check(frame != null and frame.save_png(capture_dir.path_join(filename)) == OK, "Save runtime frame " + filename)

func _impact(attacker, victim, kind: String, at: Vector3) -> void:
	if route in HANDOFF_ROUTES and attacker == player and game.wave == 1 and attacker.weapon == "hands" and kind in ["hit", "counter"]:
		_observe_hand_contact(victim, attacker.action)
	if victim == player:
		var windup: Array = opponent_windups.get(attacker.get_instance_id(), [])
		check(not windup.is_empty(), "Every enemy contact is preceded by that opponent's attack cue")
		if failed: return
		var warning := float(Engine.get_physics_frames() - int(windup[0])) / Engine.physics_ticks_per_second
		shortest_warning = minf(shortest_warning, warning)
		if windup[1] == "heavy": shortest_heavy_warning = minf(shortest_heavy_warning, warning)
		check(warning >= (0.41 if windup[1] == "heavy" else 0.25) and warning < 1.2, "An opponent signals and commits to the current attack before contact")
		opponent_windups.erase(attacker.get_instance_id())
	if route in HANDOFF_ROUTES and victim != player and victim.hp <= 0.0 and victim.weapon in ["knife", "baton"] and not measured_equipment.has(victim.weapon) and not is_instance_valid(pickup_floor_model):
		var held_model: Node3D = victim.get_node("Visual")._held
		check(is_instance_valid(held_model) and held_model.is_visible_in_tree(), "Opponent holds the weapon immediately before release")
		if failed: return
		victim.downed.connect(_observe_release.bind(held_model.global_transform, held_model.name, victim.weapon), CONNECT_ONE_SHOT)
	if route == "wall" and game.wave == 1 and victim == player and kind == "block":
		check(absf(player.position.x) > 3.2, "Guard an actual attack beside the wall")
		mark("wall-block")
	if absf(at.z) > 18.0 and absf(at.z) < 26.6:
		stair_contacts += 1
		mark("stair-fight")
	var side := "out" if attacker == player else "in"
	var label := side + "-" + kind
	impacts[label] = 1 + int(impacts.get(label, 0))
	if game.wave > 1:
		later_contacts[label] = 1 + int(later_contacts.get(label, 0))
		if side == "in" and kind in ["block", "parry", "dodge"]:
			opening_until = game.elapsed + 0.95
			mark("later-" + label)
		elif side == "out" and kind == "counter":
			mark("later-counter")
	var distance: float = attacker.global_position.distance_to(victim.global_position)
	var heavy: bool = attacker.action in ["heavy", "counter"]
	check(distance <= attacker.attack_reach(heavy) + 0.21, "Physical contact within weapon reach at %.2fm" % distance)
	check(at.is_finite() and at.distance_to(victim.global_position + Vector3.UP) < 0.77, "Contact on the victim capsule")
	var before: float = health_before.get(victim.get_instance_id(), victim.max_hp)
	if kind in ["parry", "dodge", "block"]: check(is_equal_approx(before, victim.hp), "Successful defense preserves health")
	if kind in ["hit", "counter", "guard_break", "brace"]: check(victim.hp < before, "Registered contact reduces health")
	if kind == "brace": check(victim.role == "heavy" and victim.action == "heavy", "A braced heavy continues its committed action")
	health_before[victim.get_instance_id()] = victim.hp
	mark("%s-%s-%s" % [label, attacker.weapon, attacker.role])

func _observe_hand_contact(victim, action: String) -> void:
	var feet: Vector3 = victim.global_position
	var radius: float = victim.capsule_radius
	var height: float = victim.capsule_height
	var visual: Node3D = player.get_node("Visual")
	var rig: Skeleton3D = player.find_children("*","Skeleton3D",true,false)[0]
	var strike_bone := String(visual.call("strike_contact_bone")) if visual.has_method("strike_contact_bone") else ""
	var markers := ["hand_l", "index_03_l", "middle_03_l", "hand_r", "index_03_r", "middle_03_r"]
	if strike_bone.begins_with("hand_"):
		var side := strike_bone.right(1)
		markers = [strike_bone, "index_03_" + side, "middle_03_" + side]
	elif not strike_bone.is_empty():
		markers = [strike_bone]
	# Compare the attack pose shown for this contact against the victim's capsule at impact.
	await get_tree().physics_frame
	var nearest := INF
	for marker: String in markers:
		var bone := rig.find_bone(marker)
		if bone < 0: continue
		var point := rig.to_global(rig.get_bone_global_pose(bone).origin)
		var axis := feet + Vector3.UP * clampf(point.y - feet.y, radius, height - radius)
		nearest = minf(nearest, point.distance_to(axis) - radius)
	opening_hand_contacts[action] = nearest
	print("STRIKE_CONTACT %s limb=%s skin_marker_to_capsule_m=%.3f" % [action, strike_bone if not strike_bone.is_empty() else "hands", nearest])
	if route != "encounter": check(nearest < 0.09, "Visible unarmed strike reaches the opponent capsule on contact")

func _observe_release(victim, held_transform: Transform3D, mesh_name: StringName, id: String) -> void:
	var item = game.items.get_child(-1)
	check(is_instance_valid(item) and item.kind == id, "Defeat produces the correct physical weapon")
	if failed: return
	pickup_floor_model = item.get_node(NodePath(mesh_name))
	var drop_release_gap := held_transform.origin.distance_to(pickup_floor_model.global_position)
	var drop_release_angle := rad_to_deg(held_transform.basis.orthonormalized().get_rotation_quaternion().angle_to(
		pickup_floor_model.global_basis.orthonormalized().get_rotation_quaternion()))
	check(victim.weapon == "hands" and not is_instance_valid(victim.get_node("Visual")._held), "Released weapon leaves the opponent's hand")
	print("DROP_HANDOFF %s position_gap_m=%.4f rotation_gap_deg=%.2f" % [id, drop_release_gap, drop_release_angle])
	if route != "encounter":
		check(drop_release_gap < 0.03 and drop_release_angle < 3, "The dropped weapon starts at its last held position and orientation")
		var collider: CollisionShape3D = item.find_children("*","CollisionShape3D",true,false)[0]
		var box := collider.shape as BoxShape3D
		var pieces := pickup_floor_model.find_children("*","MeshInstance3D",true,false)
		check(box != null and not pieces.is_empty(), "The physical item has a box and visible geometry")
		if failed: return
		var physical_box := AABB(-box.size * 0.5, box.size).grow(0.001)
		for piece: MeshInstance3D in pieces:
			var in_box_space: Transform3D = collider.global_transform.affine_inverse() * piece.global_transform
			check(physical_box.encloses(in_box_space * piece.get_aabb()), "The physical bounds enclose each visible weapon part")

func _observe_pickup(id: String) -> void:
	if not is_instance_valid(pickup_floor_model) or measured_equipment.has(id) or pickup_floor_model.get_parent().get("kind") != id: return
	var visual = player.get_node("Visual")
	var grip: Transform3D = visual._grip.global_transform * visual._grip_pose
	var pickup_grip_gap := grip.origin.distance_to(pickup_floor_model.global_position)
	var pickup_phase: float = player._phase_elapsed / player._duration
	print("PICKUP_HANDOFF %s palm_gap_m=%.4f phase=%.3f" % [id, pickup_grip_gap, pickup_phase])
	if route != "encounter":
		check(game.owned.count(id) == 1 and equipment_matches(id) and not pickup_floor_model.is_visible_in_tree(), "Ownership, visible palm equipment and floor copy change together")
	var floor_point := pickup_floor_model.global_position
	var floor_rotation := pickup_floor_model.global_basis.orthonormalized().get_rotation_quaternion()
	# Sample the final world transforms after Godot applies bone attachments.
	await get_tree().physics_frame
	var presented: Transform3D = visual._grip.global_transform * visual._grip_pose
	var pickup_presented_gap := presented.origin.distance_to(floor_point)
	measured_equipment.append(id)
	var held_model: Node3D = visual._held
	if is_instance_valid(held_model):
		var angle := rad_to_deg(held_model.global_basis.orthonormalized().get_rotation_quaternion().angle_to(floor_rotation))
		var gap := held_model.global_position.distance_to(floor_point)
		print("PICKUP_MODEL %s visible_handle_gap_m=%.4f rotation_gap_deg=%.2f" % [id, gap, angle])
		if route != "encounter":
			check(angle < 8.0 and gap < 0.065, "The visible model preserves its floor handle position and orientation on transfer")
	print("PICKUP_POSE %s completed_physics_step_gap_m=%.4f" % [id, pickup_presented_gap])
	if route != "encounter":
		check(pickup_grip_gap < 0.065 and pickup_presented_gap < 0.065 and pickup_phase >= 0.40 and pickup_phase <= 0.50, "The palm reaches the physical handle during the middle of the pickup")

func observe() -> void:
	if game.wave != current_wave:
		current_wave = game.wave
		mark("wave-%d" % game.wave)
	var attacking := 0
	var visible_opponents := 0
	var living := 0
	if game.wave >= 1 and boarding_clock_start < 0.0: boarding_clock_start = game.elapsed
	if game.level.gate_open and gate_open_at < 0.0:
		gate_open_at = game.elapsed
		mark("gate-open")
	for enemy in game.enemies:
		if enemy.hp > 0 and not enemy.attack_phase.is_empty(): attacking += 1
		var id: int = enemy.get_instance_id()
		if not origins.has(id):
			origins[id] = signf(enemy.position.z)
			check(absf(enemy.position.z) > 26 and enemy.position.y > 2.6, "Enemy enters at a surface stair")
			enemy.impact.connect(_impact)
			enemy.cue.connect(_opponent_cue.bind(enemy))
			mark("arrival-%s-%s" % ["south" if origins[id] > 0 else "north", enemy.role])
		if absf(enemy.position.z) < 25.4 and enemy.position.y < 2.62:
			descended[id] = origins[id]
		if absf(enemy.position.z) < 18.1 and enemy.position.y < 0.47:
			arrivals[id] = origins[id]
		if enemy.hp > 0:
			living += 1
			var separation: float = flat(enemy.position - player.position).length()
			if separation < 6.0 and player.camera.is_position_in_frustum(enemy.global_position + Vector3.UP):
				visible_opponents += 1
				if separation < 3.6: mark("approach-%s-%s" % [game.wave, enemy.role])
			if absf(enemy.position.y - player.position.y) >= 0.35: continue
			minimum_separation = minf(minimum_separation, separation)
			minimum_capsule_gap = minf(minimum_capsule_gap, separation - enemy.capsule_radius - player.capsule_radius)
	greatest_live = maxi(greatest_live, living)
	if visible_opponents >= 2: mark("two-opponents")
	maximum_attackers = maxi(maximum_attackers, attacking)
	if player.attack_phase != "": phases[player.attack_phase] = true
	if player.position.z > 19.2 and player.position.z < 25.6 and player.position.y > 0.3: was_on_south_stair = true
	if player.position.z < -19.2 and player.position.z > -25.6 and player.position.y > 0.3: was_on_north_stair = true
	minimum_stamina = minf(minimum_stamina, player.stamina)
	for fighter in game.people.get_children():
		var id: int = fighter.get_instance_id()
		health_before[id] = fighter.hp
		if positions.has(id): maximum_step = maxf(maximum_step, fighter.global_position.distance_to(positions[id]))
		positions[id] = fighter.global_position
	if Engine.get_physics_frames() % 6 == 0:
		var lens: Vector3 = player.camera.global_position
		var anchor: Vector3 = player.global_position + Vector3.UP * player.camera.PIVOT_HEIGHT
		var ray := PhysicsRayQueryParameters3D.create(anchor, lens, 1)
		if not player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): obstructed_samples += 1
		camera_samples += 1
		if player.camera.boom_distance > 3.1:
			clear_views += 1
			var feet: Vector3 = player.global_position + Vector3.UP * 0.05
			var head: Vector3 = player.global_position + Vector3.UP * player.capsule_height
			if not player.camera.is_position_in_frustum(feet) or not player.camera.is_position_in_frustum(head):
				cropped_views += 1

func _physics_process(_delta: float) -> void:
	if is_instance_valid(player) and game.state == "play" and not failed: observe()

func flat(direction: Vector3) -> Vector3:
	return Vector3(direction.x, 0.0, direction.z)

func walk(to: Vector3, radius := 0.32, sprint := false) -> void:
	for _tick in 1100:
		if failed or game.state != "play": break
		var toward := flat(to - player.position)
		if toward.length() <= radius: break
		aim(toward)
		movement(toward, sprint)
		await frames(1)
	movement(Vector3.ZERO)
	if game.state == "play": check(flat(to - player.position).length() <= radius + 0.08, "Reach " + str(to))

func wait_for_idle() -> void:
	for _tick in 95:
		if not player.is_busy(): break
		await frames(1)
	check(not player.is_busy(), "Action returns control")

func stance(id: String, code: Key) -> void:
	await tap(code)
	await frames(34)
	check(equipment_matches(id), "Hands, held model and carried equipment agree on " + id)
	mark("equip-" + id)

func equipment_matches(id: String) -> bool:
	var visual = player.get_node_or_null("Visual")
	if not visual or player.weapon != id or visual._weapon != id: return false
	if id == "hands":
		if is_instance_valid(visual._held): return false
	elif not is_instance_valid(visual._held) or not visual._held.is_visible_in_tree():
		return false
	for carried in game.owned:
		if carried == "hands" or carried == id: continue
		if not visual._stowed.has(carried) or not visual._stowed[carried].is_visible_in_tree(): return false
	return true

func _play() -> void:
	await frames(8)
	check(game.state == "title" and game.title_camera.current, "Configured main scene opens to active title camera")
	mark("title")
	await gui_click(["begin", "enter", "start", "cross the"])
	if failed: return
	player = game.player
	check(is_instance_valid(player) and game.state == "play", "Title button starts the crossing")
	if failed: return
	if route != "health": player.impact.connect(_impact)
	if route in HANDOFF_ROUTES: player.equipped.connect(_observe_pickup)
	check(player.weapon == "hands" and game.owned == ["hands"] and player.camera.current, "Player starts unarmed in third person")
	mark("south-landing")
	await frames(16)
	if route == "health":
		health_route()
		if not failed:
			print("PASS health %d checks" % checked)
			get_tree().quit()
		return
	if route == "camera":
		await camera_distance_route()
		if not failed:
			print("PASS camera %d checks" % checked)
			get_tree().quit()
		return
	elif route == "retry":
		await retry_route()
	else:
		if route == "wall": await wall_route()
		else:
			await walk(Vector3(0.6, 0, 22.0))
			mark("south-descent")
			await walk(Vector3(0.45, 0, 5.4), 0.4, true)
		check(was_on_south_stair and player.position.y < 0.35 and game.wave == 1, "Descend south stairs and trigger the first encounter")
		if route == "survival": await survival_route()
		elif route == "ferry-call": await ferry_call_route()
		else: await challenge()
	if failed: return
	check(minimum_capsule_gap > -0.08 and is_finite(minimum_capsule_gap), "Live player and enemy capsules maintain separation")
	check(maximum_attackers <= 1 if route in ["survival","ferry-call"] else maximum_attackers == 1, "At most one enemy commits to a strike at a time")
	check(clear_views > 10 and cropped_views == 0, "Head and feet remain in view with a clear boom (%d/%d cropped)" % [cropped_views, clear_views])
	check(obstructed_samples == 0 and camera_samples > 20, "Clear follow-camera sightline (%d/%d obstructed samples)" % [obstructed_samples, camera_samples])
	check(maximum_step < 0.32, "No actor advances over 0.32m per physics tick (max %.3fm)" % maximum_step)
	print("METRICS contacts=%s arrival_sides=%s camera_samples=%d maximum_actor_step=%.3f min_player_enemy_separation=%.3f minimum_stamina=%.1f" % [impacts, arrivals.values(), camera_samples, maximum_step, minimum_separation, minimum_stamina])
	if is_finite(shortest_warning):
		print("ENEMY_WARNING shortest_seconds=%.3f shortest_heavy_seconds=%.3f" % [shortest_warning, shortest_heavy_warning])
	await frames(24)
	if DisplayServer.get_name() != "headless":
		# The movie writer advances the audio mixer during drawn frames. Let it
		# release playback references after the final audible section.
		game.sound.stop_audio()
		await frames(24)
	if failed: return
	print("PASS %s %d checks" % [route, checked])
	get_tree().quit()

func health_route() -> void:
	check(player.hp == 276.0 and player.max_hp == 276.0, "Remy starts at full health")
	game._begin_wave()
	game._begin_wave()
	for enemy in game.enemies:
		check(enemy.hp == 46.0 and enemy.max_hp * 6.0 == player.max_hp, "Every enemy starts with one sixth of Remy's health")
	var first = game.enemies[0]
	var second = game.enemies[1]
	var last = game.enemies[2]
	# Set up damage levels and invoke the same contact resolver used by a swept attack.
	player.hp = 100.0
	player._resolve_contact(first, first.global_position + Vector3.UP)
	check(is_equal_approx(player.hp, 100.0) and game.victories == 0, "A nonlethal strike does not heal")
	first.hp = 1.0
	player._resolve_contact(first, first.global_position + Vector3.UP)
	check(is_equal_approx(player.hp, 155.2) and game.victories == 1 and second.hp > 0.0, "A defeat immediately restores 20% while other enemies remain")
	check(game.message.contains("20% health restored") and game.items.get_child_count() == 1, "The heal and dropped weapon are reported together")
	player.hp = player.max_hp - 10.0
	second.hp = 1.0
	player._resolve_contact(second, second.global_position + Vector3.UP)
	check(is_equal_approx(player.hp, player.max_hp) and game.victories == 2, "Healing cannot exceed full health")
	player.hp = 100.0
	last.hp = 1.0
	player._resolve_contact(last, last.global_position + Vector3.UP)
	check(is_equal_approx(player.hp, 155.2) and game.victories == 3 and game.next_wave_in > 0.0, "Clearing a wave grants one heal and schedules the next wave")

func nearest_enemy():
	var nearest = null
	var best := INF
	for enemy in game.enemies:
		if enemy.hp <= 0: continue
		var distance: float = player.position.distance_squared_to(enemy.position)
		if distance < best:
			best = distance
			nearest = enemy
	return nearest

func first_drop():
	for item in game.items.get_children():
		if not item.claimed and item.kind not in game.owned: return item
	return null

func acquire(item) -> void:
	var id: String = item.kind
	var owner_count: int = game.owned.size()
	await wait_for_idle()
	if not is_instance_valid(item):
		check(false, "Dropped item disappeared before acquisition")
		return
	# Give the actual rigid body time to fall before pressing E.
	await frames(16)
	check(item.position.y > player.position.y - 0.25 and item.position.y < player.position.y + 0.78, "Dropped item lands at a reachable height")
	mark("dropped-" + id)
	var start: Vector3
	if route == "edge-pickup":
		var away := flat(player.position - item.handle_position()).normalized()
		await walk(item.handle_position() + away * 1.26, 0.06)
		await frames(14)
		start = player.global_position
		var distance := flat(item.handle_position() - start).length()
		print("EDGE_REACH starting_distance_m=%.3f" % distance)
		check(distance > 1.12 and distance < 1.40 and game.closest_item == item, "The floor prompt is available outside standing arm's reach")
	else:
		await walk(item.position, 1.0)
	await tap(KEY_E)
	check(is_instance_valid(item) and item.claimed and item.is_visible_in_tree() and not game.owned.has(id) and player.action == "pickup", "The real floor item stays visible and unowned as the reach begins")
	await frames(10)
	mark("reaching-" + id)
	await frames(32)
	if route == "edge-pickup":
		for _tick in 35:
			if game.owned.has(id): break
			await frames(1)
		var approach := flat(player.global_position - start).length()
		print("EDGE_REACH approach_m=%.3f" % approach)
		check(approach > 0.24 and approach < 0.95, "The civilian physically steps toward the handle before acquiring it")
	check(game.owned.size() == owner_count + 1 and game.owned.has(id) and player.weapon == id, "E picks up and equips one " + id)
	check(not is_instance_valid(item) and equipment_matches(id), "Floor item is replaced by the held model")
	mark("holding-" + id)
	await tap(KEY_E)
	check(game.owned.size() == owner_count + 1, "Repeated E leaves inventory unique")
	if id == "knife":
		await stance("hands", KEY_1)
		await stance("knife", KEY_2)
	elif id == "baton" and route == "wall" and nearest_enemy() == null:
		await stance("hands", KEY_1)
		await stance("baton", KEY_3)

func interrupt_pickup(item) -> void:
	await wait_for_idle()
	await walk(item.position, 0.65)
	mouse(MOUSE_BUTTON_RIGHT, false)
	for _tick in 1300:
		var attacker = game.current_attacker
		if is_instance_valid(attacker) and attacker.attack_phase == "windup" and attacker.attack_progress > 0.29: break
		await frames(1)
	check(game.wave == 2 and is_instance_valid(game.current_attacker), "Second-wave opponent reaches the dropped first knife")
	if failed: return
	await tap(KEY_E)
	check(item.claimed and player.action == "pickup" and not game.owned.has("knife"), "Begin reaching while an opponent is winding up")
	var before: float = player.hp
	for _tick in 30:
		if player.hp < before: break
		await frames(1)
	await frames(2)
	check(player.hp < before and item.is_inside_tree() and item.is_visible_in_tree() and not item.claimed and player.weapon == "hands" and not game.owned.has("knife"), "A real hit interrupts pickup and releases an unowned floor item")
	if failed: return
	mark("interrupted-reach")
	await wait_for_idle()
	await tap(KEY_E)
	await frames(42)
	check(game.owned == ["hands","knife"] and not is_instance_valid(item) and equipment_matches("knife"), "Retrying the interrupted reach transfers exactly one knife")
	mark("recovered-knife")

func challenge() -> void:
	var dodge_shown := false
	var closest := INF
	for tick in 21000:
		if failed: return
		if game.state != "play" or game.level.gate_open: break
		if route == "crossing" and game.wave >= 6 and (player.hp < player.max_hp * 0.62 or game.seconds_to_berth() < 31.0):
			mark("withdraw-to-ferry")
			mouse(MOUSE_BUTTON_RIGHT, false)
			await evade_until_berth(true)
			break
		var enemy = nearest_enemy()
		if game.wave > 1 and route != "pressure" and is_instance_valid(game.current_attacker):
			var threat = game.current_attacker
			if threat.hp > 0 and player.position.distance_to(threat.position) < 3.5:
				enemy = threat
		var item = first_drop()
		if route == "interrupted-pickup" and item != null:
			await interrupt_pickup(item)
			return
		if item and (enemy == null or player.position.distance_to(enemy.position) > 4.3):
			movement(Vector3.ZERO)
			mouse(MOUSE_BUTTON_RIGHT, false)
			await acquire(item)
			if (route in ["encounter","edge-pickup"] and game.owned.has("knife")) or (route == "equipment" and game.owned.has("baton")): break
			continue
		if enemy == null:
			if game.level.gate_open: break
			movement(Vector3.ZERO)
			await frames(1)
			continue
		var toward := flat(enemy.position - player.position)
		var distance := toward.length()
		closest = minf(closest, distance)
		aim(toward)
		if game.wave == 1 and not dodge_shown and distance < 5.1 and distance > 2.8:
			movement(Vector3.ZERO)
			await tap(KEY_SPACE)
			check(player.action == "dodge", "Space starts a physical dodge")
			mark("dodge")
			dodge_shown = true
		if game.wave > 1 and route != "pressure":
			await read_opponent(enemy, toward, distance)
		elif route == "wall" and game.wave == 1 and not impacts.has("in-hit"):
			movement(Vector3.ZERO)
			mouse(MOUSE_BUTTON_RIGHT, false)
		elif game.wave == 1 and not impacts.has("in-block"):
			movement(toward if distance > 2.0 and distance < 5 and route != "wall" else Vector3.ZERO)
			mouse(MOUSE_BUTTON_RIGHT, distance < 4.7)
		elif game.wave == 1 and not impacts.has("in-parry"):
			movement(toward if distance > 1.31 else Vector3.ZERO)
			var guard_now: bool = enemy.attack_phase in ["windup", "active"] and enemy.attack_progress >= (0.40 if enemy.action == "heavy" else 0.38)
			mouse(MOUSE_BUTTON_RIGHT, guard_now)
		else:
			mouse(MOUSE_BUTTON_RIGHT, false)
			var reach: float = player.attack_reach(false)
			movement(toward if distance > reach - 0.29 else Vector3.ZERO)
			if distance < reach + 0.01 and (not player.is_busy() or player.action == "parry") and player.stamina >= 11:
				if not seen.has("heavy-input") and impacts.has("out-counter") and player.stamina >= 26:
					await tap(KEY_Q)
					check(player.action == "heavy", "Q begins a heavy strike")
					mark("heavy-input")
				else:
					await light_strike()
		if enemy.attack_phase == "windup" and distance < 2.3: mark("windup-" + str(enemy.role))
		await frames(1)
	movement(Vector3.ZERO)
	mouse(MOUSE_BUTTON_RIGHT, false)
	check(closest < 1.55 and game.victories > 0 and game.owned.has("knife"), "Defeat the first opponent and collect their knife")
	check(impacts.has("in-parry") and impacts.has("in-block") and impacts.has("out-counter"), "Register distinct block, parry and counter events")
	check(phases.has("windup") and phases.has("active") and phases.has("recovery") and minimum_stamina < 90.0, "Attack phases and stamina expenditure occur")
	if route in HANDOFF_ROUTES:
		check(measured_equipment == (["knife", "baton"] if route == "equipment" else ["knife"]), "Measure release and acquisition for each required model")
		check(opening_hand_contacts.has("counter") and opening_hand_contacts.has("heavy"), "Observe the active limbs for the opening counter and heavy strike")
		return
	if failed: return
	if route == "pressure":
		print("PRESSURE comparison state=%s wave=%d victories=%d health=%.1f game_seconds=%.2f later_contacts=%s" % [game.state, game.wave, game.victories, player.hp, game.elapsed, later_contacts])
		if game.state == "defeat": return
	check(game.level.gate_open and game.state == "play" and game.wave >= 5 and game.victories >= 12 and game.owned.has("baton"), "Clear escalating waves and own both floor weapons; closest was %.2f" % closest)
	if failed: return
	check(arrivals.values().has(1.0) and arrivals.values().has(-1.0), "Enemies reach the tunnel floor from each entrance")
	check(origins.size() > 12 and descended.size() >= 12, "Additional opponents enter after the five scheduled groups")
	check(greatest_live <= 3, "The sustained encounter admits at most three live opponents")
	check(seen.has("two-opponents") and seen.has("wave-5"), "Overlapping opponents and the final wave appear in play")
	if route == "wall": check(stair_contacts > 0, "Register strikes on an actual stair approach")
	if route != "pressure":
		check(later_contacts.has("in-parry") and later_contacts.has("out-counter") and recovery_strafes > 0, "Read windups, reposition and counter during escalation")
		print("ESCALATION defense=%s lateral_recoveries=%d health=%.1f" % [later_contacts, recovery_strafes, player.hp])
	await board_ferry()

func board_ferry() -> void:
	await frames(1)
	check(boarding_clock_start >= 0.0 and gate_open_at - boarding_clock_start >= 171.9, "The unassisted ferry berth follows the encounter clock")
	if failed: return
	# When a reserve is between the civilian and the staircase, pass on its free side.
	var lane := 0.2
	var threat = nearest_enemy()
	if is_instance_valid(threat) and threat.position.z < player.position.z and player.position.distance_to(threat.position) < 4.0:
		lane = -2.2 if threat.position.x >= player.position.x else 2.2
	if player.position.z > -20.6: await walk(Vector3(lane, 0, -20.6), 0.4, true)
	mark("north-ascent")
	await walk(Vector3(0.0, 3, -37.6), 0.28, true)
	check(game.state == "escaped" and was_on_north_stair and player.position.y > 2.8 and player.position.z < -36.5 and absf(player.position.x) < 0.7, "Walk through the open ferry gate and board from the north platform")
	var ferry = game.ferry
	check(is_instance_valid(ferry), "The north quay ferry is present in the shipping scene")
	if failed: return
	var surface := PhysicsRayQueryParameters3D.create(player.position + Vector3.UP * 0.22, player.position - Vector3.UP * 0.32, 1)
	var contact: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(surface)
	check(not contact.is_empty() and ferry.is_ancestor_of(contact.collider) and not ferry._boarding_surface.disabled and ferry._landing_barrier.disabled, "The player stands on the lowered gangway after its barrier opens")
	mark("escaped")
	var alive := 0
	for enemy in game.enemies:
		if enemy.hp > 0.0: alive += 1
	check(origins.size() == game.victories + alive, "All admitted opponents accounted for at boarding")
	print("BOARDING admitted=%d descended=%d tunnel_floor=%d downed=%d alive=%d max_live=%d berth=%.2f escape=%.2f health=%.1f" % [origins.size(), descended.size(), arrivals.size(), game.victories, alive, greatest_live, gate_open_at, game.elapsed, player.hp])

func ferry_call_route() -> void:
	await walk(Vector3(-2.7, 0, -24.5), 0.40, true)
	await walk(Vector3(-3.55, 3.05, -29.35), 0.35, true)
	check(game.at_call_point(), "The north landing call panel is reachable on foot")
	var before: float = game.seconds_to_berth()
	await tap(KEY_E)
	check(game.called_ferry and absf(before - game.seconds_to_berth() - 16.0 - 2.0 / Engine.physics_ticks_per_second) < 0.002, "E calls the ferry and advances its berth by 16 seconds")
	before = game.seconds_to_berth()
	await tap(KEY_E)
	check(absf(before - game.seconds_to_berth() - 2.0 / Engine.physics_ticks_per_second) < 0.002, "A repeated call keeps the same ferry schedule")
	mark("called-ferry")

func survival_route() -> void:
	var laps := await evade_until_berth()
	check(game.state == "play" and game.level.gate_open and laps >= 2, "Stay mobile until the scheduled ferry berth")
	check(game.owned == ["hands"] and game.victories == 0 and not impacts.has("out-hit") and not impacts.has("out-counter"), "Reach boarding unarmed without attacking an opponent")
	if failed: return
	await board_ferry()
	check(is_instance_valid(nearest_enemy()), "Reach the ferry with live opposition still in the passage")
	print("SURVIVAL completed_laps=%d incoming=%s" % [laps, impacts])

func evade_until_berth(can_dodge := false) -> int:
	# A moving civilian uses the open floor lanes and sprints only when pursued.
	var lane := 2.85 if can_dodge else 3.20
	var bend := 25.0 if can_dodge else 25.7
	var turn := 26.5 if can_dodge else 28.0
	var lap := [Vector3(lane, 0, bend), Vector3(-lane, 0, turn),
		Vector3(-lane, 0, -bend), Vector3(lane, 0, -turn)]
	var waypoint := 0
	var laps := 0
	var resting := false
	for tick in 21000:
		if failed or game.state != "play" or game.level.gate_open: break
		var toward := flat(lap[waypoint] - player.position)
		if toward.length() < 0.65:
			waypoint = (waypoint + 1) % lap.size()
			if waypoint == 0: laps += 1
			continue
		var nearest = nearest_enemy()
		var pressured: bool = is_instance_valid(nearest) and player.position.distance_to(nearest.position) < (9.0 if can_dodge else 14.0)
		if player.stamina < (34.0 if can_dodge else 25.0): resting = true
		if player.stamina > (65.0 if can_dodge else 61.0): resting = false
		aim(toward)
		movement(toward, pressured and not resting)
		var threat = game.current_attacker
		if can_dodge and is_instance_valid(threat) and threat.attack_phase == "windup" and threat.attack_progress > 0.32 and player.position.distance_to(threat.position) < 2.4 and not player.is_busy() and player.stamina > 23.0:
			await tap(KEY_SPACE)
			mark("evade-pursuit")
		await frames(1)
	movement(Vector3.ZERO)
	return laps

func read_opponent(enemy, toward: Vector3, distance: float) -> void:
	var now: float = game.elapsed
	var target_id: int = enemy.get_instance_id()
	var side := toward.normalized().cross(Vector3.UP)
	if game.victories % 2 == 0: side = -side
	if target_id != last_target:
		last_target = target_id
		next_attack = now + 0.42
	var threat: bool = enemy.attack_phase in ["windup", "active"] and distance < enemy.attack_reach(true) + 0.52
	if threat:
		var late: bool = enemy.attack_progress >= (0.40 if enemy.action == "heavy" else 0.38)
		if enemy.role == "heavy" and late and now >= evade_again and player.stamina > 35 and not player.is_busy():
			mouse(MOUSE_BUTTON_RIGHT, false)
			movement(side)
			await tap(KEY_SPACE)
			evade_again = now + 8.5
			sidestep_until = now + 0.48
			opening_until = now + 1.4
			mark("evade-heavy")
		else:
			movement(Vector3.ZERO)
			mouse(MOUSE_BUTTON_RIGHT, late or (game.victories % 4 == 0 and not later_contacts.has("in-block")))
		return
	mouse(MOUSE_BUTTON_RIGHT, false)
	var reach: float = player.attack_reach(false)
	if player.action == "parry":
		movement(toward if distance > reach - 0.05 else Vector3.ZERO)
		await light_strike()
		return
	if now < sidestep_until:
		movement(side)
		return
	if distance > reach - 0.18:
		var approach := toward.normalized()
		if distance < 3.5 and enemy.action == "guard": approach = (approach + side * 0.62).normalized()
		movement(approach)
		return
	movement(Vector3.ZERO)
	if player.is_busy() or now < next_attack: return
	if player.stamina < 32.0:
		movement((side - toward.normalized() * 0.65).normalized())
		return
	if enemy.action == "guard" or enemy.attack_phase == "recovery" or now < opening_until:
		if player.stamina >= 39 and (enemy.action == "guard" or enemy.role == "heavy"):
			await tap(KEY_Q)
			mark("armed-heavy")
		else:
			await light_strike()
		next_attack = now + 0.52
		opening_until = 0.0
	elif now > next_attack + 0.88:
		await light_strike()
		next_attack = now + 0.45
		sidestep_until = now + 0.66
		recovery_strafes += 1
	else:
		movement(side * 0.65)

func light_strike() -> void:
	mouse(MOUSE_BUTTON_LEFT, true)
	await frames(1)
	mouse(MOUSE_BUTTON_LEFT, false)

func scroll(button: MouseButton, count: int) -> void:
	for _click in count:
		mouse(button, true)
		mouse(button, false)
	await frames(80)

func camera_distance_route() -> void:
	check(game.options.has("camera_distance"), "The shipping game exposes follow distance")
	if failed: return
	var camera: Camera3D = player.camera
	var start_distance: float = game.options.camera_distance
	await scroll(MOUSE_BUTTON_WHEEL_UP, 20)
	var close_boom: float = player.camera.boom_distance
	check(is_equal_approx(game.options.camera_distance, player.camera.DISTANCE_MIN), "Wheel up reaches the nearest setting")
	await scroll(MOUSE_BUTTON_WHEEL_DOWN, 40)
	var far_boom: float = player.camera.boom_distance
	check(is_equal_approx(game.options.camera_distance, player.camera.DISTANCE_MAX) and far_boom - close_boom > 1.5, "Wheel down increases the real camera distance and stops at its limit")
	var saved := ConfigFile.new()
	var path := OS.get_environment("UNDERPASS_DATA_DIR").path_join("crossing.cfg")
	check(saved.load(path) == OK and is_equal_approx(saved.get_value("options","camera_distance",0.0), game.options.camera_distance), "The chosen distance is stored in this isolated profile")
	await walk(Vector3(0.65, 0, 14.6), 0.28, true)
	await walk(Vector3(4.10, 0, 14.6), 0.20)
	var motion := InputEventMouseMotion.new()
	motion.device = REPLAY_DEVICE
	motion.screen_relative.y = -450
	motion.relative = motion.screen_relative
	get_viewport().push_input(motion, true)
	var sphere := SphereShape3D.new()
	sphere.radius = 0.10
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = sphere
	probe.collision_mask = 1
	var closest := INF
	var lowest := INF
	var tight_samples := 0
	var blocked := 0
	for tick in 145:
		aim_yaw(PI * 0.5 if tick < 85 else 0.0)
		await frames(1)
		probe.transform.origin = camera.global_position
		if not player.get_world_3d().direct_space_state.intersect_shape(probe, 1).is_empty(): blocked += 1
		closest = minf(closest, player.camera.boom_distance)
		lowest = minf(lowest, camera.global_position.y - player.global_position.y)
		if player.camera.boom_distance < 2.7: tight_samples += 1
	check(tight_samples > 12 and closest < 2.5 and lowest < 0.9, "The low orbit physically compresses beside the wall")
	check(blocked == 0 and camera_samples > 50 and obstructed_samples == 0, "The lens volume and player sightline stay clear through the low orbit")
	print("CAMERA_ZOOM default=%.2f close_boom=%.3f far_boom=%.3f wall_min=%.3f lowest=%.3f tight_ticks=%d lens_overlaps=%d rays_blocked=%d/%d" % [start_distance,close_boom,far_boom,closest,lowest,tight_samples,blocked,obstructed_samples,camera_samples])

func wall_route() -> void:
	await walk(Vector3(0.65, 0, 14.6))
	await walk(Vector3(4.15, 0, 14.6), 0.20)
	for _tick in 55:
		aim_yaw(PI / 2.0)
		movement(Vector3.RIGHT, true)
		await frames(1)
	movement(Vector3.ZERO)
	check(player.position.x > 4.13 and player.position.x <= 4.52, "Sprinting into the east wall stops inside the passage")
	check(player.camera.boom_distance < player.camera.BOOM_LENGTH * 0.78, "The wall brings the camera in to %.2fm" % player.camera.boom_distance)
	mark("wall-camera")
	var near_length: float = player.camera.boom_distance
	var furniture_contacts := 0
	for _tick in 130:
		aim_yaw(0)
		movement(Vector3.FORWARD, true)
		await frames(1)
		for index in player.get_slide_collision_count():
			var contact: KinematicCollision3D = player.get_slide_collision(index)
			var collider := contact.get_collider() as StaticBody3D
			if collider and absf(contact.get_normal().y) < 0.5 and collider.global_position.x > 3.5 and collider.global_position.z > 9.0 and collider.global_position.z < 13.0:
				furniture_contacts += 1
	movement(Vector3.ZERO)
	check(furniture_contacts > 0, "Sprint meets a solid seat or luggage along the wall")
	mark("prop-contact")
	for _tick in 45:
		aim_yaw(0)
		movement(Vector3.LEFT)
		await frames(1)
	movement(Vector3.ZERO)
	await frames(15)
	check(player.camera.boom_distance > near_length + 0.5, "The camera extends when the wall clears")
	mark("wall-recovery")
	await walk(Vector3(4.0, 0, 14.3), 0.23)

func retry_route() -> void:
	await tap(KEY_3)
	await frames(28)
	check(player.weapon == "hands" and game.owned == ["hands"], "Cannot equip the unowned baton")
	await tap(KEY_E)
	check(game.owned == ["hands"], "Empty-hand pickup cannot invent equipment")
	mouse(MOUSE_BUTTON_LEFT, true)
	await frames(1)
	mouse(MOUSE_BUTTON_LEFT, false)
	await frames(36)
	check(impacts.is_empty() and player.stamina < 100, "Out-of-range swing spends stamina without contact")
	await walk(Vector3(0.6, 0, 14.2), 0.35, true)
	var enemy = nearest_enemy()
	check(is_instance_valid(enemy), "First opponent spawns before pause")
	await tap(KEY_ESCAPE)
	check(game.state == "pause", "Escape opens pause")
	var stopped_at: Vector3 = enemy.position
	var stopped_time: float = game.elapsed
	var stopped_hp: float = player.hp
	await frames(65)
	check(enemy.position.is_equal_approx(stopped_at) and is_equal_approx(game.elapsed, stopped_time) and player.hp == stopped_hp, "Pause freezes opponents, player health and encounter time")
	mark("pause")
	await gui_click(["controls"])
	check(game.state == "controls" and game.hud.deck.text.contains("Guard"), "Paused Controls lists the guard input")
	await tap(KEY_ESCAPE)
	await gui_click(["settings"])
	check(game.state == "settings", "Open paused settings")
	var original_quality: bool = game.options.quality
	await gui_click(["lighting"])
	check(game.options.quality != original_quality, "Lighting button changes the active profile")
	await gui_click(["lighting"])
	check(game.options.quality == original_quality, "Restore the starting lighting profile")
	var old_cap: int = game.options.fps_limit
	await gui_click(["frame limit"])
	check(game.options.fps_limit != old_cap and Engine.max_fps == game.options.fps_limit, "Frame limit applies to the engine")
	await gui_click(["frame limit"])
	await gui_click(["frame limit"])
	check(Engine.max_fps == old_cap, "Restore the original frame limit")
	var scale_start: float = game.options.scale
	var first_slider := game.hud.actions.find_children("*", "HSlider", true, false)[0] as HSlider
	for _tab in 24:
		if first_slider.has_focus(): break
		await tap(KEY_TAB)
	check(first_slider.has_focus(), "Keyboard can reach the render-scale slider")
	await tap(KEY_LEFT if scale_start > 0.55 else KEY_RIGHT)
	check(not is_equal_approx(game.options.scale, scale_start) and is_equal_approx(game.options.scale, get_viewport().scaling_3d_scale), "Render-scale slider changes the actual viewport")
	await tap(KEY_RIGHT if scale_start > 0.55 else KEY_LEFT)
	await tap(KEY_ESCAPE)
	check(game.state == "pause" and is_equal_approx(game.options.scale, scale_start), "Return from settings with restored render scale")
	await tap(KEY_ESCAPE)
	check(game.state == "play", "Escape resumes combat")
	for _tick in 3500:
		if failed or game.state != "play": break
		await frames(1)
	check(game.state == "defeat" and player.hp == 0.0 and impacts.has("in-hit"), "Enemy attacks exhaust actual health and open defeat")
	mark("defeat")
	var old_player: int = player.get_instance_id()
	player = null
	await gui_click(["retry", "try again", "restart", "again"])
	player = game.player
	check(game.state == "play" and player.get_instance_id() != old_player and player.hp == player.max_hp and player.weapon == "hands" and game.enemies.is_empty() and game.wave == 0 and game.items.get_child_count() == 0 and game.owned == ["hands"], "Defeat button starts a fresh unarmed run on the landing")
	check(player.position.z > 26.0 and player.is_inside_tree(), "Retry restores the physical entry point")
	mark("retry")
