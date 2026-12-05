extends Node3D

const Level = preload("res://world/combat_level.gd")
const Enemy = preload("res://actors/combat_enemy.gd")
const Drop = preload("res://core/combat_drop.gd")
const Player = preload("res://gameplay/combat_player.gd")
const HUD = preload("res://ui/combat_hud.gd")
const DEFEAT_HEAL_FRACTION := 0.20
const FERRY_SECONDS := 172.0
const CALL_POINT := Vector3(-3.80,3.05,-29.70)
const Audio = preload("res://ui/combat_audio.gd")

var level = Level.new()
var player
var hud = HUD.new()
var sound = Audio.new()
var title_camera := Camera3D.new()
var people := Node3D.new()
var items := Node3D.new()
var state := "title"
const WINDOW_MODES := ["Window","1600 × 900","1920 × 1080","Full screen","2560 × 1440","3840 × 2160"]
const WINDOW_SIZES := [Vector2i(1280,720),Vector2i(1600,900),Vector2i(1920,1080),Vector2i.ZERO,Vector2i(2560,1440),Vector2i(3840,2160)]
var options := {"camera_distance":4.65,"display":0,"fps_limit":0,"quality":true,"scale":1.0,"sensitivity":1.0,"volume":0.8}
var owned: Array[String] = ["hands"]
var enemies: Array = []
var elapsed := 0.0
var wave := 0
var ferry := preload("res://world/combat_art/ferry.gd").new()
var crossing_seconds := 0.0
var called_ferry := false
var ferry_warning := false
var boarding_warning := false
var pressure_clock := 0.0
var victories := 0
var hits := 0
var counters := 0
var run_index := 0
var status_line := ""
var message := ""
var message_left := 0.0
var closest_item: RigidBody3D
var visible_item: RigidBody3D
var item_in_sight := false
var reaching_item: RigidBody3D
var feedback := ""
var feedback_left := 0.0
var current_attacker: Node
var claim_cooldown := 0.0
var next_wave_in := -1.0
var reinforcement: Array = []
var reinforcement_delay := -1.0
var settings_return := "title"
var controls_return := "title"
var last_impact := ""
var dust: Node3D
var _quitting := false
var flash := 0.0
var _settings_file := ConfigFile.new()
var _settings_path := ""

func _ready() -> void:
	get_tree().auto_accept_quit = false
	get_window().close_requested.connect(quit_game)
	var folder := OS.get_environment("UNDERPASS_DATA_DIR")
	if folder.is_empty(): folder = "user://"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	_settings_path = folder.path_join("crossing.cfg")
	if _settings_file.load(_settings_path) == OK:
		for key in options:
			options[key] = _settings_file.get_value("options",key,options[key])
		options.camera_distance = clampf(float(options.camera_distance),Player.FollowCamera.DISTANCE_MIN,Player.FollowCamera.DISTANCE_MAX)
	add_child(level)
	add_child(preload("res://core/posters.gd").new())
	var streets := preload("res://core/streetscape.gd").new()
	streets.name = "Streetscape"
	add_child(streets)
	level.finish_streetscape(streets)
	add_child(ferry)
	if DisplayServer.get_name() != "headless":
		add_child(preload("res://core/combat_occlusion.gd").new())
		dust = preload("res://core/combat_dust.gd").new()
		add_child(dust)
	people.name = "Fighters"
	items.name = "LostEquipment"
	add_child(people)
	add_child(items)
	add_child(title_camera)
	title_camera.position = Vector3(-2.8,1.65,10.25)
	title_camera.look_at(Vector3(0.78,1.38,-6.8))
	title_camera.fov = 61.0
	title_camera.make_current()
	hud.director = self
	add_child(hud)
	add_child(sound)
	_apply_options()
	if int(options.display) != 0: _apply_window()
	_present("title")

func start_run() -> void:
	for node in people.get_children():
		people.remove_child(node)
		node.queue_free()
	for node in items.get_children():
		items.remove_child(node)
		node.queue_free()
	enemies.clear()
	owned.assign(["hands"])
	player = Player.new()
	player.name = "Civilian"
	player.position = Vector3(0.66,3.16,27.65)
	player.rotation.y = PI
	people.add_child(player)
	player.impact.connect(_impact)
	player.cue.connect(_fighter_cue.bind(player))
	player.equipped.connect(_finish_pickup)
	player.downed.connect(_downed)
	player.pickup_requested.connect(take_nearby)
	player.camera_distance_requested.connect(func(metres: float): change_option("camera_distance",metres))
	player.camera.preferred_distance = float(options.camera_distance)
	player.weapon_requested.connect(choose_weapon)
	player.sensitivity = float(options.sensitivity)
	elapsed = 0.0
	wave = 0
	crossing_seconds = 0.0
	pressure_clock = 0.0
	called_ferry = false
	ferry_warning = false
	boarding_warning = false
	ferry.set_approach(0.0)
	victories = 0
	hits = 0
	counters = 0
	flash = 0.0
	run_index += 1
	current_attacker = null
	claim_cooldown = 0.0
	closest_item = null
	visible_item = null
	reaching_item = null
	feedback_left = 0.0
	reinforcement.clear()
	reinforcement_delay = -1.0
	next_wave_in = -1.0
	level.set_escape(false)
	status_line = "Reach the north ferry"
	notice("The last ferry is coming in. The north stairs lead to the quay.",5.0)
	player.camera.make_current()
	_present("play")
	sound.play_cue("ferry",Vector3(0,5,-30))

func _present(next: String) -> void:
	state = next
	var playing := state == "play"
	if is_instance_valid(player):
		player.active = playing
		player.set_controlled(playing)
	for enemy in enemies:
		if is_instance_valid(enemy): enemy.active = playing and enemy.hp > 0
	for item in items.get_children(): item.freeze = not playing
	level.set_process(playing)
	if state == "title": title_camera.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if playing else Input.MOUSE_MODE_VISIBLE
	hud.show_state(state)
	sound.set_scene(state,wave)

func quit_game() -> void:
	if _quitting: return
	_quitting = true
	_present("quitting")
	hud.blackout()
	sound.stop_audio()
	# CoreAudio still owns buffers that were submitted by the previous mix.
	# Let the device return them before tearing down the streams and bus.
	await get_tree().create_timer(0.45,true,false,true).timeout
	get_tree().quit()

func pause_run() -> void:
	if state == "play": _present("pause")

func resume_run() -> void:
	if state == "pause": _present("play")

func open_settings() -> void:
	settings_return = state
	_present("settings")

func open_controls() -> void:
	controls_return = state
	_present("controls")

func go_back() -> void:
	if state == "settings": _present(settings_return)
	elif state == "controls": _present(controls_return)
	elif state == "credits": title()
	elif state == "pause": resume_run()

func open_credits() -> void:
	_present("credits")

func title() -> void:
	_present("title")

func change_option(key: String, value: Variant) -> void:
	if not options.has(key): return
	if key == "camera_distance":
		value = clampf(float(value),Player.FollowCamera.DISTANCE_MIN,Player.FollowCamera.DISTANCE_MAX)
	options[key] = value
	_settings_file.set_value("options",key,value)
	_settings_file.save(_settings_path)
	_apply_options()
	if key == "display": _apply_window()

func _apply_window() -> void:
	if DisplayServer.get_name() == "headless": return
	var preset := clampi(int(options.display),0,WINDOW_MODES.size()-1)
	var window := get_window()
	if preset == 3:
		window.mode = Window.MODE_FULLSCREEN
		return
	window.mode = Window.MODE_WINDOWED
	var bounds := DisplayServer.screen_get_usable_rect(window.current_screen)
	var requested: Vector2i = WINDOW_SIZES[preset]
	window.size = requested.min(bounds.size)
	window.position = bounds.position+(bounds.size-window.size)/2

func _apply_options() -> void:
	Engine.max_fps = int(options.fps_limit)
	Run.settings.quality = bool(options.quality)
	Run.changed.emit()
	get_viewport().msaa_3d = Viewport.MSAA_2X if options.quality else Viewport.MSAA_DISABLED
	get_viewport().mesh_lod_threshold = 1.0 if options.quality else 3.0
	get_viewport().scaling_3d_scale = clampf(float(options.scale),0.5,1.0)
	if is_instance_valid(player):
		player.sensitivity = float(options.sensitivity)
		player.camera.preferred_distance = float(options.camera_distance)
	sound.master_gain(float(options.volume))

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if state == "play": pause_run()
		else: go_back()
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and state == "play" and not OS.has_environment("UNDERPASS_DATA_DIR"):
		pause_run()

func _physics_process(delta: float) -> void:
	if state != "play": return
	elapsed += delta
	message_left = maxf(0.0,message_left-delta)
	feedback_left = maxf(0.0,feedback_left-delta)
	if is_instance_valid(reaching_item) and player.action != "pickup":
		reaching_item.claimed = false
		reaching_item = null
	flash = maxf(0.0,flash-delta*2.1)
	claim_cooldown = maxf(0.0,claim_cooldown-delta)
	visible_item = _find_item(4.0)
	closest_item = visible_item if is_instance_valid(visible_item) and _item_distance(visible_item) < 1.42 else null
	item_in_sight = false
	if is_instance_valid(visible_item):
		var ray := PhysicsRayQueryParameters3D.create(player.camera.global_position,visible_item.handle_position()+Vector3.UP*0.05,1)
		item_in_sight = get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	if is_instance_valid(reaching_item):
		player.update_pickup_target(reaching_item.handle_position())
		player.get_node("Visual").set_pickup_transform(reaching_item.handle_transform())
	if reinforcement_delay >= 0.0:
		reinforcement_delay -= delta
		if reinforcement_delay <= 0.0:
			reinforcement_delay = -1.0
			_admit_reinforcement()
	if wave == 0 and player.position.z < 17.2:
		_begin_wave()
	elif next_wave_in >= 0 and not level.gate_open:
		next_wave_in -= delta
		if next_wave_in <= 0:
			next_wave_in = -1.0
			_begin_wave()
	elif level.gate_open and player.position.z < -36.5 and player.position.y > 2.80 and absf(player.position.x) < 2.2:
		sound.play_cue("ferry",player.position)
		_present("escaped")
	if wave > 0 and state == "play" and not level.gate_open:
		_update_boarding(delta)

func seconds_to_berth() -> float:
	return maxf(0.0,FERRY_SECONDS-crossing_seconds - (16.0 if called_ferry else 0.0))

func at_call_point() -> bool:
	return is_instance_valid(player) and not called_ferry and not level.gate_open and wave > 0 and player.position.distance_to(CALL_POINT) < 1.76

func _update_boarding(delta: float) -> void:
	crossing_seconds += delta
	pressure_clock += delta
	var remaining := seconds_to_berth()
	ferry.set_approach(1.0 - remaining/FERRY_SECONDS)
	if not ferry_warning and remaining < 58.0:
		ferry_warning = true
		notice("A second horn. The ferry is turning into the quay.",4.3)
		sound.play_cue("ferry",Vector3(-7,5,-43))
	if not boarding_warning and remaining < 20.0:
		boarding_warning = true
		status_line = "Move toward the north ferry gate"
		notice("Boarding lights at the north stairs. Get ready to move.",4.8)
		sound.play_cue("arrival",Vector3(0,4,-32))
	if remaining <= 0:
		level.set_escape(true)
		reinforcement.clear()
		reinforcement_delay = -1.0
		next_wave_in = -1.0
		status_line = "Board the ferry through the north gate"
		notice("The gangway is down. You can leave now.",5.0)
		sound.play_cue("gate",Vector3(0,4,-30))
	elif pressure_clock > 33.0 and next_wave_in < 0.0 and reinforcement.is_empty():
		# Holding one opponent at a distance does not keep the opposite entrance quiet.
		pressure_clock = 0.0
		var living := 0
		for enemy in enemies:
			if enemy.hp > 0: living += 1
		if living > 0 and living < 3:
			var side := 1 if player.position.z < 4.0 else -1
			_spawn(side,"standard","baton",1.15)
			notice("Another set of boots on the %s stairs." % ("south" if side > 0 else "north"),2.7)

func _begin_wave() -> void:
	wave += 1
	pressure_clock = 0.0
	var shift := -1.0 if run_index % 2 == 0 else 1.0
	match wave:
		1:
			status_line = "Hold for the north ferry"
			notice("Footsteps on the north stairs.",3.4)
			_spawn(-1,"standard","knife",-0.48)
		2:
			status_line = "Hold the passage"
			notice("The south stair door slams behind you.",3.7)
			_spawn(1,"heavy","baton",0.95*shift)
			_spawn(1,"standard","hands",-1.5*shift)
		3:
			status_line = "Break through the cordon"
			notice("Boots on both staircases.",3.6)
			_spawn(-1,"standard","baton",0.85*shift)
			_spawn(1,"standard","knife",-0.80*shift)
			_queue_arrival(-1,"heavy","hands",-1.37*shift,8.0)
		4:
			status_line = "Hold until the boarding signal"
			notice("The last ferry sounds its horn.",3.9)
			sound.play_cue("ferry",Vector3(0,5,-33))
			_spawn(1,"heavy","baton",-0.72*shift)
			_spawn(-1,"standard","knife",0.64*shift)
			_queue_arrival(1,"standard","hands",1.35*shift,8.0)
		5:
			status_line = "Clear the north ferry approach"
			notice("The gate crew are at the north landing.",3.9)
			_spawn(-1,"heavy","baton",-1.33*shift)
			_spawn(1,"standard","baton",-1.04*shift)
			_queue_arrival(-1,"standard","knife",1.22*shift,7.0)
		_:
			if not boarding_warning: status_line = "Stay alive at the north quay"
			var side := 1 if wave % 2 == 0 else -1
			_spawn(side,"standard","knife" if side > 0 else "baton",1.14*shift)
			_spawn(-side,"heavy" if wave % 3 == 0 else "standard","baton",-0.82*shift)
			if not boarding_warning: notice("Footsteps carry from the stairwells.",2.7)
	sound.set_scene(state,wave)

func _queue_arrival(side: int, role: String, weapon: String, x: float, delay: float) -> void:
	reinforcement = [side,role,weapon,x]
	reinforcement_delay = delay

func _admit_reinforcement() -> void:
	if reinforcement.is_empty(): return
	_spawn(reinforcement[0],reinforcement[1],reinforcement[2],reinforcement[3])
	reinforcement.clear()

func _spawn(side: int, role: String, weapon: String, x: float) -> void:
	var enemy = Enemy.new()
	enemy.role = role
	enemy.seasoned = wave > 1
	enemy.weapon = weapon
	var entry := Vector3(x,3.16,27.8*side)
	if entry.distance_squared_to(player.position) < 16.0:
		# Arrivals enter from the free side of the landing when the player holds the stair top.
		entry.z = 29.65*side
		entry.x = -3.35 if player.position.x >= 0.0 else 3.35
	enemy.position = entry
	enemy.player = player
	enemy.director = self
	enemies.append(enemy)
	people.add_child(enemy)
	enemy.impact.connect(_impact)
	enemy.cue.connect(_fighter_cue.bind(enemy))
	enemy.downed.connect(_downed)
	sound.play_cue("arrival",enemy.position)

func claim_attack(enemy: Node) -> bool:
	if state != "play" or claim_cooldown > 0.0: return false
	if is_instance_valid(current_attacker) and current_attacker != enemy: return false
	current_attacker = enemy
	return true

func release_attack(enemy: Node) -> void:
	if current_attacker == enemy:
		current_attacker = null
		claim_cooldown = 0.25

func _downed(actor: CharacterBody3D) -> void:
	if actor == player:
		_present("defeat")
		return
	release_attack(actor)
	victories += 1
	var result_notice := ""
	var recovered: float = minf(player.max_hp * DEFEAT_HEAL_FRACTION, player.max_hp - player.hp)
	if player.hp > 0.0 and recovered > 0.0:
		player.hp += recovered
		var percent := roundi(100.0 * recovered / player.max_hp)
		result_notice = "%d%% health restored." % percent if percent > 0 else "Health restored."
	var weapon: String = actor.get("weapon")
	if weapon != "hands":
		var item = Drop.new()
		item.kind = weapon
		var visual = actor.get_node("Visual")
		var torso := actor.global_position + Vector3.UP*0.98
		var grip: Transform3D = visual.held_transform()
		item.position = grip.origin
		item.body_entered.connect(func(_body: Node): sound.play_drop(weapon,item.global_position), CONNECT_ONE_SHOT)
		items.add_child(item)
		item.release_from(grip,actor.velocity,torso)
		visual.equip("hands")
		actor.set("weapon","hands")
		if not weapon in owned:
			var drop_notice := "A %s landed nearby." % weapon
			result_notice = drop_notice if result_notice.is_empty() else result_notice + "  " + drop_notice
	if not result_notice.is_empty(): notice(result_notice, 3.5)
	for enemy in enemies:
		if enemy.hp > 0: return
	if level.gate_open: return
	if not reinforcement.is_empty():
		reinforcement_delay = 0.0
		return
	next_wave_in = 2.25

func _fighter_cue(kind: String, at: Vector3, source: CharacterBody3D) -> void:
	if dust and kind == "dodge" and source.is_on_floor():
		dust.emit_at(source.global_position+Vector3.UP*0.05,-source.global_basis.z)
	sound.play_cue(kind,at,source.handling_weapon() if kind in ["pickup","equip"] else str(source.get("weapon")))

func _impact(attacker: CharacterBody3D, victim: CharacterBody3D, kind: String, at: Vector3) -> void:
	var weight := 1.0 if attacker.action in ["counter","heavy"] and kind != "dodge" else 0.0
	sound.play_impact("block" if kind == "brace" else kind,attacker.get("weapon"),at,weight)
	if dust and weight > 0.0 and kind in ["hit","counter","guard_break","brace"]:
		dust.emit_at(at,attacker.global_position.direction_to(victim.global_position))
	if kind in ["counter","parry","guard_break","brace"]:
		feedback = {"counter":"Counter","parry":"Parry   ·   strike now","guard_break":"Guard broken","brace":"Braced   ·   try a heavy strike"}[kind]
		feedback_left = 0.76
	player.camera.impact_response(at,1.0 if kind in ["counter","guard_break"] else 0.5)
	last_impact = kind
	if victim == player and kind in ["hit","counter","guard_break"]: flash = 0.62
	if attacker == player and kind in ["hit","counter","guard_break"]: hits += 1
	if attacker == player and kind == "counter": counters += 1

func _item_distance(item: RigidBody3D) -> float:
	return item.handle_position().distance_to(player.global_position+Vector3.UP*0.28)

func _find_item(radius := 1.42) -> RigidBody3D:
	var result: RigidBody3D
	var nearest := radius
	for item in items.get_children():
		if item.claimed or item.kind in owned: continue
		var distance := _item_distance(item)
		if distance < nearest:
			var ray := PhysicsRayQueryParameters3D.create(player.global_position+Vector3.UP*0.9,item.handle_position()+Vector3.UP*0.05,1)
			if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				nearest = distance
				result = item
	return result

func take_nearby() -> void:
	if state != "play" or player.is_busy(): return
	var item = _find_item()
	if not is_instance_valid(item):
		if at_call_point():
			called_ferry = true
			player.face_toward(CALL_POINT)
			player.show_pickup()
			notice("The wheelhouse answers. They will take the near berth.",4.3)
			sound.play_cue("ferry",Vector3(-11,5,-42))
		return
	item.claimed = true
	reaching_item = item
	player.show_pickup(item.kind,item.handle_position())
	closest_item = null

func _finish_pickup(id: String) -> void:
	if not is_instance_valid(reaching_item) or reaching_item.kind != id: return
	owned.append(id)
	notice("%s acquired    ·    1 to put away" % id.capitalize(),3.1)
	reaching_item.hide()
	reaching_item.queue_free()
	reaching_item = null

func choose_weapon(id: String) -> void:
	if state != "play": return
	if id in owned: player.set_weapon(id)
	else: notice("Find a dropped %s first." % id,1.9)

func notice(line: String, seconds: float) -> void:
	message = line
	message_left = seconds
