extends Node
## Developer photography route. Uses the shipping scene, actual UI and renderer.
## Chapter and camera placement are staged. Progression is tested separately.
var directory := ""
var game

func _ready() -> void:
	directory = OS.get_environment("UNDERPASS_CAPTURE_DIR")
	if directory.is_empty() or OS.get_environment("UNDERPASS_DATA_DIR").is_empty():
		push_error("Set isolated UNDERPASS_DATA_DIR and UNDERPASS_CAPTURE_DIR.")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(directory)
	game = $Game
	call_deferred("_shoot")

func _shoot() -> void:
	await _settle(16)
	await _frame("01-title")
	Run.start_new()
	await _settle(14)
	await _frame("02-arrival")
	_stage(3,"home")
	_place(Vector3(2.5,0.02,4.8),Vector3(-2.4,1.27,-1.8))
	await _settle(32)
	await _frame("03-shelter")
	Run.act("board")
	Run.board_move(0)
	await _settle(4)
	await _frame("04-table")
	Run.close_board()
	_stage(4,"repel")
	Run.lamp = true
	Run.changed.emit()
	var p: Vector3 = game.level.anchor("shade")
	_place(Vector3(6.4,0.03,-7.15),p + Vector3.UP * 1.25)
	await _settle(7)
	await _frame("05-maintenance")
	await _captured_input()
	_stage(6,"winch")
	Run.flags.arm = true
	Run.flags.stabilize = true
	Run.remaining = 86
	_place(Vector3(-1.4,0.02,-10.6),Vector3(1.0,1.05,-16.7))
	await _settle(18)
	await _frame("06-north-gate")
	print("Captured six integrated viewport frames to ",directory)
	get_tree().quit()

func _stage(ch: int, id: String) -> void:
	for i in range(Run.Book.BEATS.size()):
		var beat: Dictionary = Run.Book.BEATS[i]
		if beat.ch == ch and beat.id == id:
			Run.chapter = ch
			Run.step = i
			Run.speaker = ""
			Run.words = ""
			Run.set_mode("play")
			Run.chapter_changed.emit(ch)
			Run.stage_changed.emit()
			Run.changed.emit()
			return

func _place(at: Vector3, subject: Vector3) -> void:
	game.player.global_position = at
	var direction: Vector3 = (subject - (at + Vector3.UP * 1.6)).normalized()
	game.player.reset_view(atan2(-direction.x,-direction.z))
	game.player.camera.rotation.x = asin(direction.y)
	game.player.camera.current = true

func _settle(frames: int) -> void:
	for i in range(frames): await get_tree().physics_frame

func _frame(stem: String) -> void:
	await RenderingServer.frame_post_draw
	var photo := get_viewport().get_texture().get_image()
	var result := photo.save_png(directory.path_join(stem+".png"))
	if result != OK:
		push_error("Capture failed: "+stem)
		get_tree().quit(2)

func _captured_input() -> void:
	_stage(5,"defend")
	Run.flags.arm = true
	Run.inventory.ammo = 4
	_place(Vector3(-1,0.04,-9),Vector3(0,1.28,-14.1))
	await _settle(8)
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		push_error("Graphical capture did not engage mouse capture.")
		get_tree().quit(3)
		return
	var yaw: float = game.player.rotation.y
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(9,0)
	motion.screen_relative = motion.relative
	get_viewport().push_input(motion, true)
	await _settle(2)
	var btn := InputEventMouseButton.new()
	btn.position = get_viewport().get_visible_rect().size * 0.5
	btn.global_position = btn.position
	btn.button_index = MOUSE_BUTTON_LEFT
	btn.pressed = true
	get_viewport().push_input(btn, true)
	await _settle(3)
	btn = btn.duplicate()
	btn.pressed = false
	get_viewport().push_input(btn, true)
	if is_equal_approx(yaw,game.player.rotation.y) or int(Run.inventory.ammo) != 3:
		push_error("Captured input failed: yaw %.4f → %.4f, ammo %d, mode %s, input %d." % [yaw,game.player.rotation.y,Run.inventory.ammo,Run.mode,Input.mouse_mode])
		get_tree().quit(3)
		return
	print("Graphical input passed: captured mouse motion rotated the camera and a left click spent one round.")
