extends Node
## Walks the configured shipping scene using physical keys, mouse events and GUI clicks.
## The director and actors are observed but never commanded by this driver.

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

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or args[0] not in ["encounter","crossing","wall","retry","pressure","interrupted-pickup","survival","ferry-call"] or OS.get_environment("UNDERPASS_DATA_DIR").is_empty():
		push_error("Use an isolated UNDERPASS_DATA_DIR and an encounter, crossing, wall, retry, pressure, interrupted-pickup, survival or ferry-call route.")
		get_tree().quit(2)
		return
	route = args[0]
	capture_dir = OS.get_environment("UNDERPASS_COMBAT_CAPTURE_DIR")
	if not capture_dir.is_empty():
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
	player.impact.connect(_impact)
	check(player.weapon == "hands" and game.owned == ["hands"] and player.camera.current, "Player starts unarmed in third person")
	mark("south-landing")
	await frames(16)
	if route == "retry":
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
	await frames(24)
	if DisplayServer.get_name() != "headless":
		# The movie writer advances the audio mixer during drawn frames. Let it
		# release playback references after the final audible section.
		game.sound.stop_audio()
		await frames(24)
	if failed: return
	print("PASS %s %d checks" % [route, checked])
	get_tree().quit()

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
	await walk(item.position, 1.0)
	await tap(KEY_E)
	check(is_instance_valid(item) and item.claimed and item.is_visible_in_tree() and not game.owned.has(id) and player.action == "pickup", "The real floor item stays visible and unowned as the reach begins")
	await frames(10)
	mark("reaching-" + id)
	await frames(32)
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
		if route == "crossing" and game.wave >= 6 and (player.hp < 62.0 or game.seconds_to_berth() < 31.0):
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
			if route == "encounter" and game.owned.has("knife"): break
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
	if failed or route == "encounter": return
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
