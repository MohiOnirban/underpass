extends "res://tests/combat_route.gd"
## Compare lateral poses on the flat crossing using the physical guard and movement inputs.

var rig: Skeleton3D
var visual: Node3D
var trace: FileAccess
var segment := ""
var tick := 0
var points: Array[int] = []

func _ready() -> void:
	var folder := OS.get_environment("UNDERPASS_DATA_DIR")
	if folder.is_empty():
		push_error("Supply isolated UNDERPASS_DATA_DIR for the strafe study.")
		get_tree().quit(2)
		return
	game = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	add_child(game)
	call_deferred("study")

func study() -> void:
	await frames(8)
	await gui_click(["enter the crossing"])
	if failed: return
	player = game.player
	rig = player.find_children("*", "Skeleton3D", true, false)[0]
	visual = player._visual
	for name in ["foot_l", "foot_r", "ball_l", "ball_r", "calf_l", "calf_r", "pelvis"]:
		points.append(rig.find_bone(name))
	DirAccess.make_dir_recursive_absolute(OS.get_environment("UNDERPASS_DATA_DIR"))
	trace = FileAccess.open(OS.get_environment("UNDERPASS_DATA_DIR").path_join("strafe.csv"), FileAccess.WRITE)
	check(trace != null and not points.has(-1), "The comparison trace and all seven probe bones are available")
	if failed: return
	trace.store_line("tick,segment,clip,phase,speed,root_x,root_z,ankle_l_x,ankle_l_y,ankle_l_z,ankle_r_x,ankle_r_y,ankle_r_z,ball_l_x,ball_l_y,ball_l_z,ball_r_x,ball_r_y,ball_r_z,knee_l_x,knee_l_y,knee_l_z,knee_r_x,knee_r_y,knee_r_z,hip_x,hip_y,hip_z,spread,floor")
	await frames(16)
	key(KEY_W, true)
	for _step in 550:
		if player.position.z < 15.6: break
		await frames(1)
	key(KEY_W, false)
	await frames(20)
	check(player.position.y < 0.2, "Clear the stairs")
	mouse(MOUSE_BUTTON_RIGHT, true)
	await frames(24)
	if failed: return
	var start: float = player.position.x
	segment = "right"
	key(KEY_D, true)
	await frames(115)
	check(player.position.x - start > 2.5, "Guard right translated")
	if failed: return
	segment = "left"
	key(KEY_D, false)
	key(KEY_A, true)
	await frames(226)
	check(player.position.x - start < -2.5, "Guard left translated")
	if failed: return
	segment = "return"
	key(KEY_A, false)
	key(KEY_D, true)
	await frames(111)
	segment = "stop"
	key(KEY_D, false)
	await frames(18)
	mouse(MOUSE_BUTTON_RIGHT, false)
	await frames(25)
	check(player.action == "idle", "Guard releases to idle")
	if failed: return
	segment = ""
	trace.close()
	game.sound.stop_audio()
	await frames(35)
	print("PASS guarded lateral motion")
	get_tree().quit()

func _physics_process(_delta: float) -> void:
	if segment.is_empty(): return
	var row: Array = [tick, segment, visual._playing, visual._gait_phase,
		Vector2(player.velocity.x, player.velocity.z).length(), player.position.x, player.position.z]
	for bone in points:
		var origin := rig.to_global(rig.get_bone_global_pose(bone).origin)
		row.append_array([origin.x, origin.y, origin.z])
	var feet := rig.get_bone_global_pose(points[0]).origin - rig.get_bone_global_pose(points[1]).origin
	row.append_array([feet.x, player.position.y])
	trace.store_csv_line(PackedStringArray(row))
	tick += 1
