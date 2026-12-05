extends "combat_route.gd"
## Input-only traversal study, usable without changes against the previous PCK.
## Samples the moving rig and collision geometry after each physics step.

var phase := "settle"
var trace: FileAccess
var rig: Skeleton3D
var probes: Array[int] = []
var trace_ticks := 0
var blocked_lens := 0
var clipping := 0
var wide_samples := 0
var cropped := 0
var near_wall := INF
var max_height := 0.0
var ground_height := INF
var probe_shape := PhysicsShapeQueryParameters3D.new()

func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		get_window().set_flag(Window.FLAG_NO_FOCUS, true)
	var folder := OS.get_environment("UNDERPASS_DATA_DIR")
	if folder.is_empty():
		push_error("Supply an isolated UNDERPASS_DATA_DIR for this study.")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	trace = FileAccess.open(folder.path_join("motion.csv"), FileAccess.WRITE)
	trace.store_line("tick,phase,speed,turn,x,y,z,face_x,face_z,lens_x,lens_y,lens_z,boom,foot_l_x,foot_l_y,foot_l_z,foot_r_x,foot_r_y,foot_r_z,hand_l_x,hand_l_y,hand_l_z,hand_r_x,hand_r_y,hand_r_z")
	var sphere := SphereShape3D.new()
	sphere.radius = 0.079
	probe_shape.shape = sphere
	probe_shape.collision_mask = 1
	game = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	add_child(game)
	call_deferred("study")

func study() -> void:
	await frames(8)
	await gui_click(["enter the crossing"])
	if failed: return
	player = game.player
	rig = player.find_children("*", "Skeleton3D", true, false)[0]
	for bone in ["foot_l", "foot_r", "hand_l", "hand_r"]:
		var id := rig.find_bone(bone)
		check(id >= 0, "Tracked bone " + bone)
		probes.append(id)
	await frames(16)
	phase = "descend"
	key(KEY_W, true)
	for _tick in 550:
		if player.position.z < 15.6: break
		aim_yaw(0)
		await frames(1)
	check(player.position.y < 0.2,"Begin the walk comparison on the flat passage floor")
	phase = "walk"
	await frames(119)
	phase = "run"
	key(KEY_SHIFT, true)
	await frames(82)
	phase = "stop"
	key(KEY_W, false)
	key(KEY_SHIFT, false)
	await frames(30)
	phase = "turn_right"
	key(KEY_D, true)
	await frames(56)
	phase = "reverse"
	key(KEY_D, false)
	key(KEY_A, true)
	for _tick in 320:
		if player.position.x < -3.8: break
		await frames(1)
	key(KEY_A, false)
	phase = "wall_orbit"
	for _tick in 74:
		aim_yaw(-PI / 2.0,0.07)
		await frames(1)
	phase = "high_pitch"
	pitch_input(340.0)
	await frames(40)
	phase = "recover"
	pitch_input(-250.0)
	for _tick in 50:
		aim_yaw(0,0.07)
		await frames(1)
	if game.options.has("camera_distance"):
		phase = "adjust_distance"
		var base: float = game.options.camera_distance
		var camera: Camera3D = player.camera
		game.change_option("camera_distance",3.5)
		await frames(35)
		var short_boom: float = camera.boom_distance
		game.change_option("camera_distance",5.9)
		await frames(60)
		check(camera.boom_distance > short_boom + 1.1, "Distance setting changes the physical boom in play")
		game.change_option("camera_distance",base)
	check(game.state == "play" and trace_ticks > 700, "Study traversed the real passage in play")
	check(max_height - ground_height > 2.8, "Traversed stairs and reached level floor")
	check(clipping == 0 and blocked_lens == 0, "Camera lens sphere and line of sight stay clear")
	check(wide_samples > 300 and cropped == 0, "Head and soles remain visible when there is room")
	print("MOTION_STUDY ticks=%d wide=%d cropped=%d lens_overlaps=%d blocked=%d closest_boom=%.3f" % [trace_ticks,wide_samples,cropped,clipping,blocked_lens,near_wall])
	trace.close()
	phase = "finished"
	game.sound.stop_audio()
	await frames(35)
	if not failed:
		print("PASS motion study")
		get_tree().quit()

func pitch_input(amount: float) -> void:
	var event := InputEventMouseMotion.new()
	event.device = REPLAY_DEVICE
	event.screen_relative.y = amount
	event.relative = event.screen_relative
	get_viewport().push_input(event,true)

func frames(count: int) -> void:
	for _tick in count:
		await get_tree().physics_frame
		# macOS can clear synthetic holds on native window focus changes. The
		# recorded route still owns those holds and replays their key-down events.
		for code: Key in held:
			if code > 0 and held[code] and not Input.is_physical_key_pressed(code):
				held[code] = false
				key(code, true)

func _physics_process(_delta: float) -> void:
	if phase == "finished" or not is_instance_valid(rig) or probes.size() != 4: return
	var cam: Camera3D = player.camera
	var feet: Vector3 = player.global_position
	var lens := cam.global_position
	var space := player.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
	probe_shape.transform = Transform3D(Basis.IDENTITY,lens)
	if not space.intersect_shape(probe_shape,1).is_empty(): clipping += 1
	var pivot := feet + Vector3.UP * float(cam.PIVOT_HEIGHT)
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(pivot,lens,1)).is_empty(): blocked_lens += 1
	if cam.boom_distance > 3.1:
		wide_samples += 1
		if not cam.is_position_in_frustum(feet+Vector3.UP*0.04) or not cam.is_position_in_frustum(feet+Vector3.UP*player.capsule_height): cropped += 1
	near_wall = minf(near_wall,cam.boom_distance)
	max_height = maxf(max_height,feet.y)
	ground_height = minf(ground_height,feet.y)
	var front: Vector3 = player.global_basis.z
	var row: Array = [trace_ticks,phase,Vector2(player.velocity.x,player.velocity.z).length(),player.rotation.y,feet.x,feet.y,feet.z,front.x,front.z,lens.x,lens.y,lens.z,cam.boom_distance]
	for index in probes:
		var bone := rig.to_global(rig.get_bone_global_pose(index).origin)
		row.append_array([bone.x,bone.y,bone.z])
	trace.store_csv_line(PackedStringArray(row))
	trace_ticks += 1
