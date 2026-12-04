extends Node
## Developer photography route. Uses the shipping scene, actual UI and renderer.
## Chapter and camera placement are staged. Progression is tested separately.
var directory := ""
var game
var recorder := AudioEffectRecord.new()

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
	# Staged photos ignore physical mouse movement. The input check temporarily restores normal dispatch.
	game.player.set_process_unhandled_input(false)
	recorder.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(0,recorder)
	recorder.set_recording_active(true)
	await _settle(16)
	await _frame("01-title")
	Run.start_new()
	await _settle(14)
	await _frame("02-arrival")
	_stage(3,"home")
	_place(Vector3(-0.52,0.02,2.75),Vector3(-3.23,1.05,0.13))
	await _settle(32)
	await _frame("03-shelter")
	Run.act("board")
	await _settle(5)
	var square: Vector2 = game.vista.unproject_position(game.tabletop.cell_center(0))
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.position = square
		click.global_position = square
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		get_viewport().push_input(click,true)
		await _settle(1)
	if Run.board[0] != "X" or Run.board.count("O") != 1:
		push_error("Mouse did not hit the first world-space square.")
		get_tree().quit(5)
		return
	print("Table input passed: a projected mouse click placed the first washer and Ivo answered.")
	await _settle(4)
	await _frame("04-table")
	Run.close_board()
	Run.act("mara")
	await _settle(8)
	await _frame("09-conversation")
	if Run.mode == "panel": Run.leave_panel()
	_stage(4,"repel")
	Run.lamp = true
	Run.changed.emit()
	var p: Vector3 = game.level.anchor("shade")
	_place(Vector3(6.4,0.03,-7.15),p + Vector3.UP * 1.25)
	await _settle(7)
	await _frame("05-maintenance")
	await _captured_input()
	game.player.set_process_unhandled_input(false)
	_stage(6,"winch")
	Run.flags.arm = true
	Run.flags.stabilize = true
	Run.remaining = 86
	_place(Vector3(-1.4,0.02,-10.6),Vector3(1.0,1.05,-16.7))
	await _settle(18)
	await _frame("06-north-gate")
	_stage(4,"fuse")
	_place(Vector3(12.72,0.02,-7.80),game.level.station_target("register"))
	Run.lamp = true
	Run.changed.emit()
	await _settle(15)
	game.player.camera.look_at(game.level.station_target("register"))
	await _frame("07-collection-register")
	_stage(7,"exit")
	game.cast.call("_reset_to_checkpoint")
	_place(Vector3(5.80,0.01,-6.94),game.cast.ivo.global_position + Vector3.UP * 1.10)
	await _settle(15)
	game.player.camera.look_at(game.cast.ivo.global_position + Vector3.UP * 1.35)
	await _frame("08-return")
	if not _measure_audio():
		get_tree().quit(4)
		return
	print("Captured ten integrated viewport frames to ",directory)
	get_tree().quit()

func _measure_audio() -> bool:
	recorder.set_recording_active(false)
	var mix := recorder.get_recording()
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	if mix == null or mix.data.size() < 4096:
		push_error("Game mix recording did not contain enough samples.")
		return false
	var pcm: PackedByteArray = mix.data
	var peak := 0.0
	var squares := 0.0
	var channels := 2 if mix.stereo else 1
	# Analyze every eighth stereo frame to keep evidence capture fast.
	var count := 0
	for offset in range(0,pcm.size()-channels*2+1,channels*16):
		for channel in range(channels):
			var value := float(pcm.decode_s16(offset+channel*2))/32768.0
			peak = maxf(peak,absf(value))
			squares += value*value
			count += 1
	print("Recorded game output: %d Hz, %d channels, %.2f seconds, peak %.4f, RMS %.5f." % [mix.mix_rate, channels, mix.get_length(), peak, sqrt(squares/float(count))])
	if peak < 0.002:
		push_error("Master audio mix was silent during the graphical run.")
		return false
	return true

func _stage(ch: int, id: String) -> void:
	for i in range(Run.Book.BEATS.size()):
		var beat: Dictionary = Run.Book.BEATS[i]
		if beat.ch == ch and beat.id == id:
			Run.chapter = ch
			Run.step = i
			game.interface.sound_caption_time = 0.0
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
	game.player.set_process_unhandled_input(true)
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
	await _frame("10-defense")
	btn = btn.duplicate()
	btn.pressed = false
	get_viewport().push_input(btn, true)
	if is_equal_approx(yaw,game.player.rotation.y) or int(Run.inventory.ammo) != 3:
		push_error("Captured input failed: yaw %.4f → %.4f, ammo %d, mode %s, input %d." % [yaw,game.player.rotation.y,Run.inventory.ammo,Run.mode,Input.mouse_mode])
		get_tree().quit(3)
		return
	print("Graphical input passed: captured mouse motion rotated the camera and a left click spent one round.")
