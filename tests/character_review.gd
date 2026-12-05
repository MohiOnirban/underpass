extends "combat_route.gd"
## Review cameras in the running crossing. Gameplay stills retain the player's normal lens and HUD.

var review_camera: Camera3D

func _ready() -> void:
	capture_dir = OS.get_environment("UNDERPASS_CHARACTER_REVIEW")
	if capture_dir.is_empty() or OS.get_environment("UNDERPASS_DATA_DIR").is_empty():
		push_error("Supply separate output and profile directories for a character review")
		get_tree().quit(2)
		return
	if DirAccess.make_dir_recursive_absolute(capture_dir) != OK:
		get_tree().quit(2)
		return
	get_window().set_flag(Window.FLAG_NO_FOCUS, true)
	game = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	add_child(game)
	review_camera = Camera3D.new()
	review_camera.near = 0.025
	add_child(review_camera)
	study.call_deferred()

func _physics_process(_delta: float) -> void:
	pass

func study() -> void:
	await frames(8)
	await gui_click(["enter the crossing"])
	if failed: return
	player = game.player
	await frames(22)
	await still("01-gameplay-street")
	await portrait("02-daylight-front", 0.0, 0.74, 0.035, true)
	await portrait("03-daylight-quarter", 0.58, 0.78, 0.035, true)
	await portrait("04-daylight-profile", 1.35, 0.82, 0.035, true)
	await portrait("05-outfit-front", 0.15, 3.10, 0.97, false)
	await portrait("06-outfit-back", 2.89, 3.10, 0.97, false)
	restore_player_camera()
	key(KEY_S, true)
	await frames(32)
	key(KEY_S, false)
	await frames(18)
	await portrait("06b-street-facing-daylight", 0.28, 0.82, 0.035, true)
	await portrait("06c-jacket-facing-daylight", 0.44, 1.35, 1.26, false)
	var street_mark: Transform3D = player.global_transform
	restore_player_camera()
	key(KEY_W, true)
	for tick in 580:
		if player.global_position.z < 15.5: break
		aim_yaw(0)
		await frames(1)
	await frames(17)
	await still("07-gameplay-walk")
	key(KEY_SHIFT, true)
	await frames(29)
	await still("08-gameplay-run")
	key(KEY_SHIFT, false)
	key(KEY_W, false)
	await frames(23)
	await portrait("09-passage-quarter", -0.61, 0.86, 0.04, true)
	for role in ["standard", "heavy"]:
		await opponent_stills(role, street_mark)
	restore_player_camera()
	if not failed:
		print("PASS native character appearance")
		get_tree().quit()

func opponent_stills(role: String, mark_on_street: Transform3D) -> void:
	# Stage both shipped actors on the same daylight mark. The combat film
	# independently records their normal entrances, movement and reactions.
	game._spawn(1, role, "baton" if role == "heavy" else "knife", 0.0)
	var subject: CharacterBody3D = game.enemies.back()
	subject.global_transform = mark_on_street
	subject.set("active", false)
	var visual := subject.get_node("Visual")
	for tick in 24:
		visual.motion(0.0, 1.0 / 60.0)
	await portrait(role + "-face", 0.28, 0.82, 0.035, true, subject)
	await portrait(role + "-outfit", 0.36, 3.30, 0.99, false, subject)
	await portrait(role + "-back", 2.87, 3.30, 0.99, false, subject)
	subject.hide()

func portrait(filename: String, yaw_offset: float, distance: float, rise: float, close: bool, subject: CharacterBody3D = null) -> void:
	game.hud.visible = false
	if subject == null:
		subject = player
	var skeleton := subject.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var forward := Vector3(subject.global_basis.z.x, 0, subject.global_basis.z.z).normalized()
	var eye := skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("head")).origin)
	var target: Vector3 = eye + Vector3.UP * rise if close else subject.global_position + Vector3.UP * rise
	review_camera.fov = 35.0 if close else 39.0
	review_camera.global_position = target + forward.rotated(Vector3.UP, yaw_offset) * distance + Vector3.UP * (0.025 if close else 0.06)
	review_camera.look_at(target, Vector3.UP)
	review_camera.make_current()
	await frames(4)
	await still(filename)

func restore_player_camera() -> void:
	player.camera.make_current()
	game.hud.visible = true

func still(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var pixels := get_viewport().get_texture().get_image()
	check(pixels != null and pixels.save_jpg(capture_dir.path_join(filename + ".jpg"), 0.94) == OK,
		"Save the rendered scene " + filename)
