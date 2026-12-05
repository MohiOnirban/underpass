extends Node
## Stages the shipping game's actors, then measures the live camera and simulation.

const OUTPUT_SIZES := {"1920x1080": Vector2i(1920, 1080), "1280x720": Vector2i(1280, 720)}
const WARMUP_USEC := 1800000
const SAMPLE_USEC := 4000000
const MIN_SAMPLES := 120
const LIVE_OPPONENTS := {"street": 0, "arena_two": 2, "arena_three": 3, "arena_late": 3}
const BODY_POSITIONS := [
	Vector3(-1.5, 0.08, -2.0), Vector3(1.8, 0.08, -3.8),
	Vector3(-2.1, 0.08, -5.2), Vector3(1.5, 0.08, -6.2),
	Vector3(-1.4, 0.08, -8.6), Vector3(2.1, 0.08, -9.8),
	Vector3(-2.5, 0.08, -11.3), Vector3(1.8, 0.08, -13.1)
]

var game
var profile := ""
var view := ""
var scale_3d := 1.0
var expected_size := Vector2i.ZERO
var scene_tick := 0
var contacts := 0
var walking := false
var guarding := false


func _ready() -> void:
	get_window().set_flag(Window.FLAG_NO_FOCUS, true)
	var args := OS.get_cmdline_user_args()
	if args.size() not in [2, 3] or args[0] not in ["high", "low"] or not args[1].is_valid_float() or OS.get_environment("UNDERPASS_DATA_DIR").is_empty():
		_abort("Use an isolated UNDERPASS_DATA_DIR and pass high|low, a 0.5–1.0 render scale and optionally 1280x720.")
		return
	profile = args[0]
	scale_3d = args[1].to_float()
	expected_size = OUTPUT_SIZES.get(args[2] if args.size() == 3 else "1920x1080", Vector2i.ZERO)
	if scale_3d < 0.5 or scale_3d > 1.0 or expected_size == Vector2i.ZERO or DisplayServer.get_name() == "headless":
		_abort("The benchmark requires a real 1920x1080 or 1280x720 window and a 0.5–1.0 render scale.")
		return
	print("COMBAT_BENCH_PROGRESS loading crossing")
	var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	if scene == null or scene.resource_path != "res://core/combat.tscn":
		_abort("The configured default scene is not the combat crossing.")
		return
	game = scene.instantiate()
	add_child(game)
	call_deferred("_measure")


func _input(event: InputEvent) -> void:
	# This workload authors only buttons and keys. Desktop pointer movement
	# would turn the camera and invalidate comparisons between render settings.
	if event is InputEventMouseMotion:
		get_viewport().set_input_as_handled()


func _abort(message: String) -> void:
	push_error(message)
	get_tree().quit(2)


func _measure() -> void:
	game.change_option("quality", profile == "high")
	game.change_option("scale", scale_3d)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var viewport := get_viewport()
	# Let the native window and its canvas stretch finish responding to startup events.
	print("COMBAT_BENCH_PROGRESS waiting for first window frames, drawable=", DisplayServer.window_can_draw())
	for frame in 12:
		await RenderingServer.frame_post_draw
	print("COMBAT_BENCH_PROGRESS reading viewport size")
	var readback := viewport.get_texture().get_image()
	var texture_size := readback.get_size() if readback != null else Vector2i.ZERO
	readback = null
	if texture_size != expected_size:
		_abort("Expected viewport readback %s, got %s (window %s, viewport %s, visible rect %s, backing scale %.2f)." % [expected_size, texture_size, DisplayServer.window_get_size(), viewport.size, viewport.get_visible_rect(), DisplayServer.screen_get_scale()])
		return
	var viewport_rid := viewport.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport_rid, true)
	for next_view in LIVE_OPPONENTS:
		print("COMBAT_BENCH_PROGRESS staging ", next_view)
		_stage(next_view)
		var started := Time.get_ticks_usec()
		while Time.get_ticks_usec() - started < WARMUP_USEC:
			await RenderingServer.frame_post_draw
		var frames: Array[float] = []
		var gpu: Array[float] = []
		var render_cpu: Array[float] = []
		var draws: Array[float] = []
		var primitives: Array[float] = []
		var action_frames := 0
		var opponents_visible := 0
		var first_contact := contacts
		started = Time.get_ticks_usec()
		var previous := started
		while previous - started < SAMPLE_USEC or frames.size() < MIN_SAMPLES:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			frames.append((now - previous) / 1000.0)
			previous = now
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport_rid))
			render_cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(viewport_rid))
			draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			primitives.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			var visible := 0
			for enemy in game.enemies:
				if enemy.hp > 0.0 and game.player.camera.is_position_in_frustum(enemy.position + Vector3.UP):
					visible += 1
			opponents_visible = maxi(opponents_visible, visible)
			if game.player.action in ["light", "light2", "heavy", "hit", "parry", "counter", "dodge"]:
				action_frames += 1
		var alive := 0
		var corpses := 0
		for enemy in game.enemies:
			if enemy.hp > 0.0:
				alive += 1
			else:
				corpses += 1
		var expected_living: int = LIVE_OPPONENTS[view]
		if game.state != "play" or alive != expected_living or opponents_visible != expected_living or (expected_living > 0 and (action_frames == 0 or contacts == first_contact)):
			_abort("The %s sample did not sustain play and visible fighting." % view)
			return
		frames.sort()
		gpu.sort()
		render_cpu.sort()
		draws.sort()
		primitives.sort()
		var gpu_median := _percentile(gpu, 0.50)
		print("COMBAT_BENCH ", JSON.stringify({
			"view": view, "quality": profile, "scale_3d": viewport.scaling_3d_scale,
			"viewport": str(texture_size), "window": str(DisplayServer.window_get_size()),
			"backing_scale": DisplayServer.screen_get_scale(),
			"msaa": int(viewport.msaa_3d), "vsync": int(DisplayServer.window_get_vsync_mode()),
			"occlusion_culling": viewport.use_occlusion_culling,
			"renderer": RenderingServer.get_current_rendering_method(),
			"driver": RenderingServer.get_current_rendering_driver_name(),
			"adapter": RenderingServer.get_video_adapter_name(),
			"godot": Engine.get_version_info().string,
			"frames": frames.size(), "seconds": (previous - started) / 1000000.0,
			"fps": snappedf(frames.size() * 1000000.0 / (previous - started), 0.1),
			"median_ms": _percentile(frames, 0.50), "p95_ms": _percentile(frames, 0.95),
			"p99_ms": _percentile(frames, 0.99), "gpu_median_ms": gpu_median if gpu_median > 0.0 else null,
			"render_cpu_median_ms": _percentile(render_cpu, 0.50),
			"draw_calls_median": _percentile(draws, 0.50), "primitives_median": _percentile(primitives, 0.50),
			"living_at_end": alive, "max_visible_living": opponents_visible, "retained_corpses": corpses,
			"items_at_end": game.items.get_child_count(), "contacts": contacts - first_contact,
			"player_action_frames": action_frames
		}))
	_set_walk(false)
	_set_guard(false)
	get_tree().quit()


func _percentile(values: Array[float], fraction: float) -> float:
	return snappedf(values[ceili(values.size() * fraction) - 1], 0.01)


func _stage(next_view: String) -> void:
	_set_walk(false)
	_set_guard(false)
	game.start_run()
	view = next_view
	scene_tick = 0
	contacts = 0
	game.player.impact.connect(_count_contact)
	if view == "street":
		return
	game.player.position = Vector3(0.4, 0.08, 0.2)
	game.player.reset_camera()
	# Keep the fixed-duration workload alive while real attacks, contacts and reactions run.
	game.player.hp = 600.0
	game.player.max_hp = 600.0
	game.wave = 5 if view == "arena_late" else 3
	game.sound.set_scene("play", game.wave)
	if view == "arena_late":
		game.crossing_seconds = game.FERRY_SECONDS - 24.0
		for index in BODY_POSITIONS.size():
			var role := "heavy" if index % 3 == 0 else "standard"
			var enemy = _spawn(role, "baton" if role == "heavy" else "knife", BODY_POSITIONS[index])
			enemy._receive_strike(game.player, 1000.0, true, true)
			enemy.downed.emit(enemy)
		game.next_wave_in = -1.0
	var enemy = _spawn("standard", "knife", Vector3(0.16, 0.08, -1.8))
	enemy.hp = 500.0
	enemy = _spawn("heavy", "baton", Vector3(-1.2, 0.08, -3.1))
	enemy.hp = 500.0
	if view != "arena_two":
		enemy = _spawn("standard", "hands", Vector3(1.45, 0.08, -3.1))
		enemy.hp = 500.0


func _spawn(role: String, weapon: String, where: Vector3):
	game._spawn(-1, role, weapon, where.x)
	var enemy = game.enemies.back()
	enemy.position = where
	enemy.face_toward(game.player.position)
	enemy.impact.connect(_count_contact)
	return enemy


func _count_contact(_attacker, _victim, _kind: String, _at: Vector3) -> void:
	contacts += 1


func _physics_process(_delta: float) -> void:
	if view.is_empty() or game.state != "play":
		return
	scene_tick += 1
	if view == "street":
		_set_walk(scene_tick >= 105 and scene_tick < 143)
		return
	var phase := scene_tick % 118
	_set_guard(phase >= 68 and phase < 97)
	if phase == 27:
		_pulse_key(KEY_Q)
	elif phase == 54 or phase == 113:
		_mouse(MOUSE_BUTTON_LEFT, true)
		_mouse(MOUSE_BUTTON_LEFT, false)


func _set_walk(held: bool) -> void:
	if walking != held:
		walking = held
		_key(KEY_W, held)


func _set_guard(held: bool) -> void:
	if guarding != held:
		guarding = held
		_mouse(MOUSE_BUTTON_RIGHT, held)


func _pulse_key(code: Key) -> void:
	_key(code, true)
	_key(code, false)


func _key(code: Key, held: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = held
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _mouse(button: MouseButton, held: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = get_viewport().get_visible_rect().get_center()
	event.pressed = held
	Input.parse_input_event(event)
	Input.flush_buffered_events()
