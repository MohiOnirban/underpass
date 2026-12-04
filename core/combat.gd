extends Node3D

const Level = preload("res://world/combat_level.gd")
const Enemy = preload("res://actors/combat_enemy.gd")
const Drop = preload("res://core/combat_drop.gd")
const Player = preload("res://gameplay/combat_player.gd")
const HUD = preload("res://ui/combat_hud.gd")
const Audio = preload("res://ui/combat_audio.gd")

var level = Level.new()
var player
var hud = HUD.new()
var sound = Audio.new()
var title_camera := Camera3D.new()
var people := Node3D.new()
var items := Node3D.new()
var state := "title"
var options := {"quality":true,"scale":1.0,"sensitivity":1.0,"volume":0.8}
var owned: Array[String] = ["hands"]
var enemies: Array = []
var elapsed := 0.0
var wave := 0
var victories := 0
var hits := 0
var counters := 0
var run_index := 0
var status_line := ""
var message := ""
var message_left := 0.0
var closest_item: RigidBody3D
var current_attacker: Node
var claim_cooldown := 0.0
var next_wave_in := -1.0
var reinforcement: Array = []
var reinforcement_delay := -1.0
var settings_return := "title"
var controls_return := "title"
var last_impact := ""
var flash := 0.0
var _settings_file := ConfigFile.new()
var _settings_path := ""

func _ready() -> void:
	var folder := OS.get_environment("UNDERPASS_DATA_DIR")
	if folder.is_empty(): folder = "user://"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	_settings_path = folder.path_join("crossing.cfg")
	if _settings_file.load(_settings_path) == OK:
		for key in options:
			options[key] = _settings_file.get_value("options",key,options[key])
	add_child(level)
	add_child(preload("res://core/posters.gd").new())
	var streets := preload("res://core/streetscape.gd").new()
	streets.name = "Streetscape"
	add_child(streets)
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
	player.downed.connect(_downed)
	player.pickup_requested.connect(take_nearby)
	player.weapon_requested.connect(choose_weapon)
	player.sensitivity = float(options.sensitivity)
	elapsed = 0.0
	wave = 0
	victories = 0
	hits = 0
	counters = 0
	flash = 0.0
	run_index += 1
	current_attacker = null
	claim_cooldown = 0.0
	closest_item = null
	reinforcement.clear()
	reinforcement_delay = -1.0
	next_wave_in = -1.0
	level.set_escape(false)
	status_line = "Reach the north ferry"
	notice("The last boat is boarding across the road.",5.0)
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
	elif state == "pause": resume_run()

func title() -> void:
	_present("title")

func change_option(key: String, value: Variant) -> void:
	if not options.has(key): return
	options[key] = value
	_settings_file.set_value("options",key,value)
	_settings_file.save(_settings_path)
	_apply_options()

func _apply_options() -> void:
	Run.settings.quality = bool(options.quality)
	Run.changed.emit()
	get_viewport().msaa_3d = Viewport.MSAA_2X if options.quality else Viewport.MSAA_DISABLED
	get_viewport().scaling_3d_scale = clampf(float(options.scale),0.5,1.0)
	if is_instance_valid(player): player.sensitivity = float(options.sensitivity)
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
	flash = maxf(0.0,flash-delta*2.1)
	claim_cooldown = maxf(0.0,claim_cooldown-delta)
	closest_item = _find_item()
	if reinforcement_delay >= 0.0:
		reinforcement_delay -= delta
		if reinforcement_delay <= 0.0:
			reinforcement_delay = -1.0
			_admit_reinforcement()
	if wave == 0 and player.position.z < 17.2:
		_begin_wave()
	elif next_wave_in >= 0:
		next_wave_in -= delta
		if next_wave_in <= 0:
			next_wave_in = -1.0
			_begin_wave()
	elif level.gate_open and player.position.z < -31.5 and player.position.y > 2.80 and absf(player.position.x) < 4.32:
		sound.play_cue("ferry",player.position)
		_present("escaped")

func _begin_wave() -> void:
	wave += 1
	var shift := -1.0 if run_index % 2 == 0 else 1.0
	match wave:
		1:
			status_line = "Survive the crossing"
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
			level.set_escape(true)
			status_line = "Escape through the north ferry gate"
			notice("The ferry gate is lifting. North stairs!",5.0)
			sound.play_cue("gate",Vector3(0,4,-30))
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
	enemy.weapon = weapon
	enemy.position = Vector3(x,3.16,27.8*side)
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
	var weapon: String = actor.get("weapon")
	if weapon != "hands":
		var item = Drop.new()
		item.kind = weapon
		var at := actor.global_position + Vector3.UP*0.65 - actor.global_basis.x*0.48
		at.x = clampf(at.x,-4.25,4.25)
		item.position = at
		item.body_entered.connect(func(_body: Node): sound.play_drop(weapon,item.global_position), CONNECT_ONE_SHOT)
		items.add_child(item)
		if actor.has_node("Visual"): actor.get_node("Visual").equip("hands")
		actor.set("weapon","hands")
		if not weapon in owned: notice("A %s landed nearby." % weapon,3.5)
	for enemy in enemies:
		if enemy.hp > 0: return
	if not reinforcement.is_empty():
		reinforcement_delay = 0.0
		return
	# Regain some composure in the opening between groups.
	if wave < 5:
		player.hp = minf(player.max_hp,player.hp+18.0)
	next_wave_in = 2.25

func _fighter_cue(kind: String, at: Vector3, source: CharacterBody3D) -> void:
	sound.play_cue(kind,at,source.get("weapon"))

func _impact(attacker: CharacterBody3D, victim: CharacterBody3D, kind: String, at: Vector3) -> void:
	sound.play_impact(kind,attacker.get("weapon"),at)
	last_impact = kind
	if victim == player and kind in ["hit","counter","guard_break"]: flash = 0.62
	if attacker == player and kind in ["hit","counter","guard_break"]: hits += 1
	if attacker == player and kind == "counter": counters += 1

func _find_item() -> RigidBody3D:
	var result: RigidBody3D
	var nearest := 2.15
	for item in items.get_children():
		if item.claimed or item.kind in owned: continue
		var distance: float = item.global_position.distance_to(player.global_position+Vector3.UP*0.3)
		if distance < nearest:
			var ray := PhysicsRayQueryParameters3D.create(player.global_position+Vector3.UP*0.9,item.global_position+Vector3.UP*0.05,1)
			if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				nearest = distance
				result = item
	return result

func take_nearby() -> void:
	if state != "play" or player.is_busy(): return
	var item = _find_item()
	if not is_instance_valid(item): return
	item.claimed = true
	owned.append(item.kind)
	player.show_pickup()
	player.set_weapon(item.kind)
	notice("%s acquired    ·    1 to put away" % item.kind.capitalize(),3.1)
	item.queue_free()
	closest_item = null

func choose_weapon(id: String) -> void:
	if state != "play": return
	if id in owned: player.set_weapon(id)
	else: notice("Find a dropped %s first." % id,1.9)

func notice(line: String, seconds: float) -> void:
	message = line
	message_left = seconds
