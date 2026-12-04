extends Node
## Real wall-clock frame times from the packaged scene. Run separately for each renderer.
var game

func _ready() -> void:
	if OS.get_environment("UNDERPASS_DATA_DIR").is_empty():
		push_error("Set UNDERPASS_DATA_DIR for the benchmark.")
		get_tree().quit(2)
		return
	game = $Game
	call_deferred("_measure")

func _measure() -> void:
	Run.start_new()
	game.player.set_process_unhandled_input(false)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	if OS.get_environment("UNDERPASS_BENCH_LOW") == "1": Run.set_option("quality",false)
	await _view("home",Vector3(-0.52,0.02,2.75),Vector3(-3.23,1.05,0.13))
	await _view("repel",Vector3(6.4,0.03,-7.15),Vector3(12.0,1.15,-7.0))
	await _view("hatch",Vector3(0,3.12,28),Vector3(-1,3.8,14.7))
	get_tree().quit()

func _view(target: String, at: Vector3, subject: Vector3) -> void:
	for i in Run.Book.BEATS.size():
		if Run.Book.BEATS[i].id == target:
			Run.step = i
			Run.chapter = Run.Book.BEATS[i].ch
			break
	Run.lamp = target == "repel"
	Run.set_mode("play")
	Run.chapter_changed.emit(Run.chapter)
	Run.stage_changed.emit()
	Run.changed.emit()
	game.player.global_position = at
	var direction := (subject-at-Vector3.UP*1.60).normalized()
	game.player.reset_view(atan2(-direction.x,-direction.z))
	game.player.camera.rotation.x = asin(direction.y)
	for n in 90: await RenderingServer.frame_post_draw
	var samples: Array[float] = []
	var start := Time.get_ticks_usec()
	var last := start
	for n in 240:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		samples.append((now-last)/1000.0)
		last = now
	samples.sort()
	print("UNDERPASS_BENCH ", JSON.stringify({
		"view":target, "renderer": RenderingServer.get_current_rendering_method(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"adapter": RenderingServer.get_video_adapter_name(),
		"viewport": str(get_viewport().size), "quality": Run.settings.quality,
		"fps": snappedf(240000000.0/(last-start),0.1), "median_ms":samples[119],
		"p95_ms":samples[227], "p99_ms":samples[237],
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"triangles": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	}))
