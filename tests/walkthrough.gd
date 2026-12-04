extends Node
## Drives the shipping scene. Aiming is deterministic; walking and interactions
## use Godot input events and the production player and physics world.
const MAIN := "res://core/main.tscn"
const GRID := preload("res://core/grid.gd")
var game
var player
var route := ""
var checked := 0
var failed := false
var chapters: Array[int] = []
var sounds: Dictionary = {}
var lines_seen := 0
var words_seen := 0
var transcript: Array[Dictionary] = []
var mimic_events: Array[Dictionary] = []
var real_calls: Dictionary = {}
var knock_sources: Dictionary = {}
var started: int
var distance_walked := 0.0

func _ready() -> void:
	started = Time.get_ticks_msec()
	var args := OS.get_cmdline_user_args()
	if OS.get_environment("UNDERPASS_DATA_DIR").is_empty() or args.size() != 1:
		push_error("Use tests/run.sh to provide an isolated profile and route")
		get_tree().quit(2)
		return
	route = args[0]
	assert(route in ["apart","together","persistence","lean-rescue","legacy"])
	var packed := load(MAIN) as PackedScene
	game = packed.instantiate()
	add_child(game)
	player = game.player
	Run.chapter_changed.connect(func(ch:int):
		chapters.append(ch)
		verify_disk_checkpoint.call_deferred(ch)
		print("Chapter %d at physics frame %d" % [ch,Engine.get_physics_frames()]))
	Run.sound.connect(track_sound)
	Run.line.connect(func(who:String, words:String):
		if words != "":
			transcript.append({"chapter":Run.chapter,"target":Run.target(),"speaker":who,
				"words":words,"frame":Engine.get_physics_frames()})
			lines_seen += 1
			words_seen += words.split(" ",false).size())
	call_deferred("_walkthrough")

func verify_disk_checkpoint(ch: int) -> void:
	const ENTRY_STEPS := [0,3,7,8,12,16,19]
	const ENTRY_ANCHORS := ["start","hatch","table","table","switch","cover","winch"]
	var slot := ConfigFile.new()
	var path := OS.get_environment("UNDERPASS_DATA_DIR").path_join("chapter.cfg")
	verify(slot.load(path) == OK,"Chapter checkpoint exists on disk")
	verify(slot.get_value("run","version",-1) == 1 and slot.get_value("run","chapter",-1) == ch,"Compatible checkpoint version and chapter")
	verify(slot.get_value("run","step",-1) == ENTRY_STEPS[ch-1] and slot.get_value("run","anchor","") == ENTRY_ANCHORS[ch-1],"Original chapter start index and anchor")

func track_sound(cue: String, source: Vector3) -> void:
	sounds[cue] = 1 + int(sounds.get(cue,0))
	if cue == "three_knocks": knock_sources[Run.chapter] = source
	if cue == "ivo_call" or (Run.chapter == 7 and cue == "voice" and Run.speaker == "Ivo at the lifting gear"):
		real_calls[Run.chapter] = source
		verify(source.is_finite() and source.distance_to(actor("ivo").global_position) < 2,"Real call is spatialized at the living courier")
	if cue == "mimic":
		var audio := game.interface.get_node("PassageSound") as Node
		var routed := false
		for spatial: AudioStreamPlayer3D in audio.spatial_pool:
			if spatial.stream == audio.clips.get("mimic") and spatial.global_position.is_equal_approx(source): routed = true
		verify(routed,"Echo is routed to its world-space emitter")
		mimic_events.append({"chapter":Run.chapter,"source":source,"ivo":actor("ivo").global_position,
			"shade":actor("shade").global_position,"frame":Engine.get_physics_frames()})

func line_contains(ch: int, fragment: String, who: String = "") -> bool:
	for entry in transcript:
		if entry.chapter == ch and (who.is_empty() or entry.speaker == who) and str(entry.words).to_lower().contains(fragment.to_lower()):
			return true
	return false

func verify(ok: bool, description: String) -> void:
	if failed: return
	checked += 1
	if not ok:
		failed = true
		push_error("FAIL %s | chapter %d/%s/%s | %s | player %s" % [route,Run.chapter,Run.target(),Run.mode,description,player.position])
		get_tree().quit(1)

func frames(n: int) -> void:
	for _i in n: await get_tree().physics_frame

func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap(code: Key) -> void:
	key(code, true)
	await frames(2)
	key(code, false)
	await frames(1)

func click_at(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	get_viewport().push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.position = point
		event.pressed = down
		get_viewport().push_input(event, true)
		await frames(1)

func buttons() -> Array[Button]:
	var result: Array[Button] = []
	for node in game.find_children("*","Button",true,false):
		if node.is_visible_in_tree() and not node.disabled:
			result.append(node)
	return result

func find_button(part: String) -> Button:
	for b in buttons():
		if b.text.to_lower().contains(part.to_lower()): return b
	return null

func press(part: String) -> void:
	var b := find_button(part)
	if not b:
		var labels: Array[String] = []
		for item in buttons(): labels.append(item.text)
		verify(false,"Missing button '%s' in %s" % [part,labels])
		return
	b.pressed.emit()
	await frames(2)

func read_dialogue() -> void:
	var count := 0
	while Run.mode == "dialogue" and count < 25:
		verify(not Run.words.is_empty() and not Run.speaker.is_empty()
			and game.interface.subtitles.is_visible_in_tree(),"Speaker and subtitle present")
		await tap(KEY_SPACE)
		count += 1
	verify(Run.mode != "dialogue","Space advances every dialogue line")

func aim(at: Vector3) -> void:
	var direction: Vector3 = (at - player.camera.global_position).normalized()
	player.rotation.y = atan2(-direction.x,-direction.z)
	player.camera.rotation.x = asin(direction.y)

func walk(destination: Vector3, radius := 0.28) -> void:
	var nav: RID = player.get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(nav, player.global_position, destination, true)
	verify(not path.is_empty(),"Navigation path to "+str(destination))
	if failed: return
	var points: Array[Vector3] = []
	for p in path: points.append(p)
	points.append(destination)
	key(KEY_W,true)
	var budget := 1200
	for point in points:
		var tolerance := radius if point == destination else 0.38
		while budget > 0 and Run.mode == "play":
			var offset: Vector3 = point - player.global_position
			if Vector2(offset.x,offset.z).length() <= tolerance: break
			player.rotation.y = atan2(-offset.x,-offset.z)
			player.camera.rotation.x = 0.0
			var previous: Vector3 = player.global_position
			await frames(1)
			distance_walked += previous.distance_to(player.global_position)
			budget -= 1
		if budget == 0: break
	key(KEY_W,false)
	await frames(5)
	verify(budget > 0,"Collision walk to %s via %s" % [destination,path])

func actor(id: String) -> Node3D:
	return get_tree().get_first_node_in_group(id) as Node3D

func station(id: String) -> void:
	if id in ["mara","ivo"]:
		var companion := actor(id)
		verify(is_instance_valid(companion) and companion.is_visible_in_tree(),"Visible "+id)
		if failed: return
		var toward: Vector3 = player.global_position - companion.global_position
		toward.y = 0
		if toward.length() > 1.9:
			await walk(companion.global_position + toward.normalized() * 1.25)
		aim(companion.global_position + Vector3.UP * 1.05)
	elif id == "ball":
		var football: Node3D = game.ball
		await walk(football.global_position + Vector3(0,0,1.30))
		aim(football.global_position)
	else:
		await walk(game.level.anchor(id))
		aim(game.level.station_target(id))
	await frames(2)
	var hit: Node = player._interaction_node()
	var seen := str(hit.get_meta("action_id")) if hit != null else "(nothing)"
	verify(seen == id,"Reach and first ray hit for "+id+" (hit "+seen+")")
	verify(Run.look_prompt != "","Action prompt for "+id)
	if not failed: await tap(KEY_E)

func beat(id: String) -> void:
	verify(Run.mode == "play" and Run.target() == id,"Expected beat "+id)
	await station(id)
	await read_dialogue()

func finished() -> void:
	if failed: return
	print("PASS %s | %d checks | %d displayed lines (%d words) | %.1f m walked | %d physics frames | %.2f s wall" %
		[route,checked,lines_seen,words_seen,distance_walked,Engine.get_physics_frames(),(Time.get_ticks_msec()-started)/1000.0])
	get_tree().quit()

func _walkthrough() -> void:
	await frames(5)
	verify(game.player.camera != null and Run.mode == "menu", "Shipping scene and main menu")
	if route == "together":
		verify_title()
		var sign_text: Array[String] = []
		for sign_label in game.level.find_children("*","Label3D",true,false):
			if sign_label.is_visible_in_tree(): sign_text.append(sign_label.text.strip_edges())
		verify(sign_text.has("14    UNDERPASS") and sign_text.has("14    NORTH STAIR"),"Both street entrances carry the revised Passage 14 signs")
	var audio: Node = game.interface.get_node("PassageSound")
	verify(audio.room_beds.size() == 3 and audio.spatial_pool.size() > 0,"Soundscape builds ambience and spatial emitters")
	for cue in ["step","sprint","kick","return","select","door","pickup","shot","threat","shade","hum","alarm","hit","knock","board","voice","rumble","mimic","ivo_call","three_knocks"]:
		var clip := audio.clips.get(cue) as AudioStreamWAV
		verify(clip != null and clip.get_length() > 0.01,"Generated cue "+cue)
	if route in ["persistence","lean-rescue","legacy"]:
		verify(Run.has_save(),"Slot restored in new engine process")
		if route != "legacy":
			verify(is_equal_approx(float(Run.settings.volume),0.4) and is_equal_approx(float(Run.settings.sensitivity),1.45),"Options persisted across process")
		await press("continue")
		await read_dialogue()
		verify(Run.chapter == 7 and Run.target() == "mara","Continue replays chapter seven entry")
		verify(player.position.distance_to(game.level.anchor("winch")) < 0.7,"Continue restores checkpoint location")
		verify(not Run.flags.get("identified_ivo",false) and not Run.flags.get("rescue",false),"Chapter entry grants no premature identification")
		if route == "lean-rescue" or route == "legacy":
			if route == "lean-rescue":
				for flag in ["prepare","gift","spare","pass_return"]:
					verify(not Run.flags.get(flag,false),"Rescue without optional "+flag)
			await final_choice(true)
			check_ending(true)
		finished()
		return
	await menu_settings()
	await press("new game")
	if find_button("Start a new game"): await press("Start a new game")
	await read_dialogue()
	verify(chapters == [1] and Run.has_save(),"New game creates a checkpoint")
	verify(not game.level.get_node("PedestrianPassage/OccupiedShelter").visible,"Shelter starts empty")
	var initial: Vector3 = player.position
	aim(game.level.station_target("hatch"))
	await tap(KEY_E)
	verify(Run.target() == "hatch" and Run.mode == "play","Distant E cannot operate hatch")
	player.rotation.y = 0
	key(KEY_W,true)
	key(KEY_SHIFT,true)
	await frames(160)
	key(KEY_SHIFT,false)
	key(KEY_W,false)
	await frames(5)
	verify(initial.z-player.position.z > 9.0 and player.position.z > 17.56,"Sprint down stairs; standing capsule stopped at frame")
	verify(sounds.get("sprint",0) > 0,"Sprint emits spatial footfalls")
	aim(game.level.station_target("hatch"))
	var obstructed: Dictionary = player._ray(3.0, 1 | 2 | 8)
	verify(obstructed.has("collider") and obstructed.collider.collision_layer == 1 and player.camera.global_position.distance_to(game.level.station_target("hatch")) < 3.0, "Solid frame occludes within-reach hatch")
	await tap(KEY_E)
	verify(Run.target() == "hatch" and Run.mode == "play","Frame blocks E aimed at latch through geometry")
	player.rotation.y = 0
	key(KEY_C,true)
	key(KEY_W,true)
	await frames(61)
	key(KEY_W,false)
	key(KEY_C,false)
	await frames(10)
	verify(player.position.z < 17.15 and player.position.y < 0.2 and not player.crouched,"Crouched capsule clears frame and stands inside")
	await beat("hatch")
	verify(Run.target() == "lamp_on", "Flashlight tutorial")
	await tap(KEY_F)
	await read_dialogue()
	verify(Run.lamp and Run.target() == "radio", "F activates torch and advances")
	await tap(KEY_R)
	verify(Run.inventory.cell == 0 and Run.power > 99,"R consumes cell and charges lamp")
	await tap(KEY_ESCAPE)
	verify(Run.mode == "pause","Escape pauses")
	await press("resume")
	await station("radio")
	await press("Listen to this frequency")
	verify(Run.mode == "panel","Wrong frequency keeps radio open")
	for n in game.find_children("*","HSlider",true,false):
		if n.is_visible_in_tree(): n.value = 8
	await press("Listen to this frequency")
	await read_dialogue()
	verify(Run.chapter == 2,"Tuned ferry notice advances arrival")
	if route == "together":
		await station("ivo")
		await read_dialogue()
		verify(Run.target() == "mara" and Run.flags.get("early_ivo",false),"Meet Ivo first")
		await station("pantry")
		await read_dialogue()
		verify(Run.target() == "mara" and Run.flags.get("early_pantry",false),"Collect pears before speaking with Mara")
		verify(Run.look_prompt == "","Collected shelf no longer offers a tin")
		await tap(KEY_E)
		verify(Run.mode == "play" and Run.inventory.food == 2,"Repeated pantry input cannot award extra food")
		await beat("mara")
		verify(Run.target() == "table","Both completed arrival beats skipped")
	else:
		await beat("mara")
		await beat("ivo")
		await beat("pantry")
	verify(Run.inventory.food == 2,"Pantry contains two tins")
	await beat("table")
	verify(real_calls.has(2),"Meal emits real Ivo signature at his location")
	verify(line_contains(2,"Here by the light.","Ivo"),"Ivo teaches the exact sound before chapter four")
	verify(Run.inventory.food == 1 and Run.chapter == 3,"Shared meal consumes a tin")
	verify(line_contains(2,"three piles","Passage") and line_contains(3,"sit a little longer","Ivo") and line_contains(3,"Put your foot up","Mara"),"Shared biscuits, disagreement and care reach the player")
	verify(game.level.get_node("PedestrianPassage/OccupiedShelter").visible,"Home furnishings appear")
	await home()
	await darkness()
	await combat()
	await escape()
	verify(chapters.has(1) and chapters.has(2) and chapters.has(3) and chapters.has(4)
		and chapters.has(5) and chapters.has(6) and chapters.has(7),"All seven chapter signals")
	check_ending(route == "together")
	verify(actor("mara").visible and actor("ivo").visible == (route == "together"),"Ending companions match choice")
	verify(Run.has_save(),"Last chapter remains resumable after ending")
	verify(not sounds.has("kick") if route == "apart" else sounds.has("kick"),"Football optionality")
	await press("credits")
	verify(Run.mode == "credits","Ending opens credits")
	await press("Back")
	await press("Return to title")
	verify(Run.mode == "menu","Return to title")
	if route == "together": verify_title()
	finished()

func verify_title() -> void:
	verify(get_viewport().get_camera_3d() == game.vista and game.level.get_node("PedestrianPassage/OccupiedShelter").is_visible_in_tree(),"Title looks into the occupied shelter")
	for visitor in ["mara","ivo"]:
		var person := actor(visitor)
		var motion := person.find_child("AnimationPlayer",true,false) as AnimationPlayer
		var body := person.find_child("Body",true,false) as MeshInstance3D
		verify(person.is_visible_in_tree() and motion != null and motion.current_animation.begins_with("sit"),"Seated title performance for "+visitor)
		verify(body != null and body.skin != null and body.skin.get_bind_count() > 20 and body.find_blend_shape_by_name("mouth_open") >= 0,"Bound face and body for "+visitor)
	verify(not actor("shade").is_visible_in_tree() and not actor("human").is_visible_in_tree(),"Title clears both encounter actors")

func verify_portrait(visitor: String) -> void:
	var camera := get_viewport().get_camera_3d()
	var face := actor(visitor).global_position + Vector3.UP * 1.14
	var on_screen := camera.unproject_position(face)
	var rows := game.get_node("Handwork").get("rows") as Control
	verify(Run.mode == "panel" and Run.panel_id == visitor and camera == game.vista,"World E selects the portrait camera for "+visitor)
	verify(camera.is_position_in_frustum(face) and get_viewport().get_visible_rect().has_point(on_screen) and on_screen.x < rows.get_global_rect().position.x,"Portrait face visible beside the dialogue for "+visitor)

func menu_settings() -> void:
	await press("settings")
	verify(Run.mode == "settings","Title settings")
	var v := 0
	for n in game.find_children("*","HSlider",true,false):
		if n.is_visible_in_tree():
			n.value = 0.40 if n.max_value <= 1.0 else 1.45
			v += 1
	verify(v == 2 and is_equal_approx(float(Run.settings.volume),0.40) and is_equal_approx(float(Run.settings.sensitivity),1.45),"Volume and sensitivity sliders")
	var old_quality: bool = Run.settings.quality
	var old_captions: bool = Run.settings.captions
	for b in buttons():
		if b is CheckButton or b is CheckBox:
			b.button_pressed = not b.button_pressed
	verify(Run.settings.quality != old_quality and Run.settings.captions != old_captions,"Graphics and caption controls")
	await tap(KEY_ESCAPE)
	verify(Run.mode == "menu","Settings closes to title")
	
func home() -> void:
	await station("mara")
	verify(find_button("first watch") == null,"Watch unavailable before distinct connections")
	if route == "together":
		await press("Step away")
		await company_extras()
		await station("mara")
		verify(find_button("first watch") != null,"Extra conversations unlock watch")
	await press("Sit with her")
	await read_dialogue()
	var connections := 3 if route == "together" else 1
	verify(Run.home_connections() == connections,"Sitting with Mara counts once")
	await station("bench")
	await read_dialogue()
	verify(Run.home_connections() == connections,"Repeat conversation does not double count")
	await station("board")
	verify(Run.mode == "board","World board launches game")
	await tap(KEY_ESCAPE)
	verify(Run.mode == "play" and Run.home_connections() == connections,"Unfinished board does not count")
	await station("board")
	await play_board()
	verify(Run.board_games == 1 and Run.home_connections() == (3 if route == "together" else 2),"Completed table games grant one shared connection")
	if route == "together":
		await station("crates")
		await read_dialogue()
		await station("locker")
		await read_dialogue()
		await station("ivo")
		await press("delivery route")
		await read_dialogue()
		await station("ivo")
		await press("last tin")
		await read_dialogue()
		verify(Run.flags.get("gift",false) and Run.inventory.food == 0 and Run.inventory.cell == 1,"Supplies and gift effects")
		var count := Run.home_connections()
		var origin: Vector3 = game.ball.global_position
		await station("ball")
		var max_travel := 0.0
		for i in 300:
			max_travel = maxf(max_travel,origin.distance_to(game.ball.global_position))
			if Run.flags.get("pass_return",false): break
			await frames(1)
		verify(max_travel > 0.5 and Run.flags.get("pass_return",false) and sounds.get("return",0) > 0,"Physical ball returned by Ivo")
		verify(Run.home_connections() == count,"Football does not gate watch")
		await read_dialogue()
	verify(line_contains(3,"kettle","Mara"),"Mara explains her last conversation with her daughter")
	if route == "apart": verify(line_contains(3,"cheated","Ivo"),"Ivo recalls his brother at the board")
	verify(Run.chapter == 3 and Run.target() == "home","Evening persists until player volunteers")
	await station("mara")
	await press("first watch")
	await read_dialogue()
	verify(Run.chapter == 4,"Watch transitions to maintenance")

func panel_contains(fragment: String) -> bool:
	for label in game.get_node("Handwork").find_children("*","Label",true,false):
		if label.is_visible_in_tree() and label.text.contains(fragment): return true
	return false

func company_extras() -> void:
	# Read both answers to all four optional conversation openers.
	var topics := {
		"mara": [
			["watch on her wrist","give it back","come and fetch","time did it stop","Twenty past four"],
			["lower streets","doors like","sticks in rain","buy the sofa","carry it out"],
		],
		"ivo": [
			["younger brother","these days","burnt pancake","ride with you","bell off my bike"],
			["taken the ferry","other one","The bike","from the water","hanging shirts"],
		],
	}
	for visitor: String in ["mara","ivo"]:
		await station(visitor)
		verify_portrait(visitor)
		var initial := Run.home_connections()
		for topic: Array in topics[visitor]:
			for response in [1,3]:
				await press(topic[0])
				await press(topic[response])
				verify(Run.home_connections() == initial+1,"One conversation credit per companion")
				verify(panel_contains(topic[response+1]),"Branch displays chosen response: "+str(topic[response]))
				await press("Back to "+visitor)
		if visitor == "mara": await press("Step away")
	var before := Run.home_connections()
	await press("Play Last Washer")
	verify_pile(9)
	# The headless display is square. Letterbox it at the project's 16:9
	# content size to exercise a live resize while the washer panel is open.
	var window := get_window()
	var initial_aspect := window.content_scale_aspect
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	await frames(3)
	verify(is_equal_approx(get_viewport().get_visible_rect().size.aspect(),16.0/9.0),"Washer view at the shipping aspect ratio")
	verify_pile(9)
	window.content_scale_aspect = initial_aspect
	await frames(3)
	verify(panel_contains("9 left."),"Last Washer starts with nine pieces")
	await press("Take one washer")
	verify_pile(6)
	verify(panel_contains("6 left."),"Ivo takes a legal reply")
	await press("Take one washer")
	verify_pile(4)
	verify(panel_contains("4 left."),"Second player and companion turns")
	await press("Take one washer")
	verify_pile(2)
	verify(panel_contains("2 left."),"Two pieces remain")
	await press("Take two washers")
	verify_pile(0)
	verify(panel_contains("You take the last one") and find_button("Take one washer") == null,"Player takes last piece and loses")
	verify(Run.home_connections() == before+1,"Last Washer earns a board connection")
	await press("Play again")
	verify_pile(9)
	for i in 4: await press("Take one washer")
	verify(panel_contains("Ivo takes the last one"),"Companion takes last piece and loses rematch")
	verify(Run.home_connections() == before+1,"Washer rematch grants no duplicate connection")
	await press("Back to Ivo")
	verify_portrait("ivo")
	await press("Step away")
	verify(get_viewport().get_camera_3d() == player.camera,"Stepping away restores first person")
	verify(Run.mode == "play" and Run.target() == "home","Company menus return to shelter")
	
func verify_pile(expected: int) -> void:
	var camera := get_viewport().get_camera_3d()
	var plate: Control = game.get_node("Handwork").rows.get_parent()
	var count := 0
	for token: MeshInstance3D in game.tabletop.tokens:
		if token.is_visible_in_tree():
			count += 1
			var bounds := token.get_aabb()
			var visible_piece := token.mesh != null
			for corner in 8:
				var at := token.to_global(bounds.get_endpoint(corner))
				var point := camera.unproject_position(at)
				if not camera.is_position_in_frustum(at) or plate.get_global_rect().has_point(point):
					visible_piece = false
			verify(visible_piece,"Whole washer visible beside the game instructions")
	verify(count == expected,"Physical washer pile displays "+str(expected))

func play_board() -> void:
	var table: Node3D = game.tabletop
	var camera := get_viewport().get_camera_3d()
	var cells: Array = game.interface.board_cells
	var board := game.level.find_child("Board_ThreeInARow",true,false) as Node3D
	verify(board != null and board.is_visible_in_tree() and board.global_position.distance_to(table.cell_center(4)) < 0.015
		and cells.size() == 9 and table.tokens.size() == 9 and camera == game.vista,"Nine clickable squares centered on the physical board")
	if failed: return
	for index in cells.size():
		var center := camera.unproject_position(table.cell_center(index))
		var hits: Array[int] = []
		for other in cells.size():
			if cells[other]._has_point(center - cells[other].global_position):
				hits.append(other)
		verify(hits == [index],"Projected square uniquely contains its physical center "+str(index+1))
	for _turn in 5:
		var index := Run.board.find("")
		verify(index >= 0 and not cells[index].disabled,"Board has an empty, enabled square")
		if failed: return
		var before := Run.board.count("")
		await click_at(camera.unproject_position(table.cell_center(index)))
		verify(Run.board[index] == "X" and Run.board.count("") < before,"Mouse click places washer in selected square")
		var mark_meshes := {}
		for i in 9:
			var token: MeshInstance3D = table.tokens[i]
			verify(token.is_visible_in_tree() == (Run.board[i] != ""),"Physical piece visibility matches square "+str(i+1))
			if token.visible:
				verify(token.mesh != null and token.global_position.distance_to(table.cell_center(i)) < 0.025,"Piece on its marked square "+str(i+1))
				mark_meshes[Run.board[i]] = token.mesh
		if mark_meshes.size() == 2: verify(mark_meshes.X != mark_meshes.O,"Player washers and companion rings use different meshes")
		var snapshot := Run.board.duplicate()
		await tap((KEY_1 + Run.board.find("X")) as Key)
		verify(Run.board == snapshot,"Occupied board cell ignores keyboard retry")
		if Run.board_finished: break
		verify(Run.board.count("X") == Run.board.count("O"),"Companion replies once per legal turn")
	verify(Run.board_finished and GRID.result(Run.board) == Run.board_winner,"Board reaches legal terminal result")
	await tap(KEY_ESCAPE)
	await read_dialogue()

func darkness() -> void:
	await beat("switch")
	if route == "together": await inspect_paper("register","CollectionRegister",["PASSAGE 14","Temporary holding for the dead.","Eight received","Eight transferred","TRANSFER COMPLETE"])
	if Run.lamp: await tap(KEY_F)
	await beat("fuse")
	verify(line_contains(4,"Eight received","Collection register") and line_contains(4,"Eight collected","Collection register"),"Spoken collection count agrees with physical register")
	verify(Run.target() == "repel" and not Run.lamp,"Supernatural encounter begins in darkness")
	var shade := actor("shade")
	verify(is_instance_valid(shade) and shade.is_visible_in_tree(),"Shade present")
	if failed: return
	var before := Run.health
	for i in 540:
		if Run.health < before: break
		await frames(1)
	verify(Run.health < before and Run.mode == "play","Shade damages exposed player in dark")
	var dressings := int(Run.inventory.dressings)
	await tap(KEY_H)
	verify(Run.health > before-1 and Run.inventory.dressings == dressings-1,"Dressing treats damage")
	await tap(KEY_F)
	for i in 420:
		if Run.mode != "play": break
		aim(shade.global_position + Vector3.UP * 1.00)
		await frames(1)
	verify(Run.mode == "dialogue","Aiming beam repels shade")
	verify_mimic(4)
	await read_dialogue()
	await beat("ivo")
	verify(Run.chapter == 5,"Maintenance encounter completed")

func inspect_paper(id: String, node_name: String, fragments: Array) -> void:
	var original_step := Run.step
	var prop: Node3D = game.level.find_child(node_name,true,false)
	verify(prop != null and prop.is_visible_in_tree(),"Diegetic document is present: "+node_name)
	if failed: return
	var physical_text := ""
	for l in prop.find_children("*","Label3D",true,false):
		if l.is_visible_in_tree(): physical_text += l.text + " "
	await station(id)
	verify(Run.mode == "panel" and Run.panel_id == id,"Within-reach document opens")
	for fragment: String in fragments:
		verify(physical_text.contains(fragment) and panel_contains(fragment),"World and close-up show "+fragment)
	await press("Step away")
	verify(Run.mode == "play" and Run.step == original_step,"Optional document leaves original objective intact")

func combat() -> void:
	verify(game.level.get_node("PedestrianPassage/CrisisDamage").visible,"Crisis damage appears")
	if route == "together": await inspect_paper("order","NorthClosureOrder",["PASSAGE 14","collection rooms","ferry cordon","Occupants on register: none","three civilians reported","proceed with closure"])
	await beat("locker")
	verify(Run.inventory.ammo == 6,"Limited ammunition issued")
	await station("cover")
	verify(Run.target() == "cover" and Run.mode == "play","Standing does not hide at cover")
	key(KEY_C,true)
	await frames(22)
	aim(game.level.station_target("cover"))
	await tap(KEY_E)
	await read_dialogue()
	verify(Run.target() == "defend","Crouched cover enters encounter")
	verify(line_contains(5,"contain","Handset") and line_contains(5,"cordon","Handset") and line_contains(5,"three people","Intruder"),"Closure joins containment, cordon and reported civilians")
	key(KEY_C,false)
	await frames(15)
	await handle_intruders()
	await read_dialogue()
	await beat("mara")

func escape() -> void:
	verify(game.level.get_node("PedestrianPassage/FreshBarricade").visible,"Seal closes chapter-six route")
	var entry := Run.remaining
	var expected := 165.0 if route == "together" else 100.0
	verify(absf(entry-expected) < 1.0,"Earlier resource decisions set %d-second seal timer (observed %.2f)" % [expected,entry])
	await tap(KEY_ESCAPE)
	var paused := Run.remaining
	await frames(120)
	verify(is_equal_approx(paused,Run.remaining),"Seal timer pauses in pause menu")
	await tap(KEY_ESCAPE)
	await station("brace")
	var reading := Run.remaining
	await frames(100)
	verify(Run.mode == "dialogue" and is_equal_approx(reading,Run.remaining),"Seal timer pauses for reading")
	await read_dialogue()
	await station("fuse")
	await press("Test the work light")
	verify(Run.mode == "panel","Wrong selectors rejected")
	var at := Run.remaining
	await frames(90)
	verify(at-Run.remaining > 1.4,"Seal runs during mechanical panel")
	if route == "apart":
		for i in ceili(Run.remaining*60.0)+5:
			if Run.mode == "dead": break
			await frames(1)
		verify(Run.mode == "dead" and Run.remaining == 0,"Seal deadline causes death inside panel")
		await press("Retry this chapter")
		await read_dialogue()
		verify(Run.chapter == 6 and Run.target() == "brace" and Run.remaining > 99,"Retry restores fresh chapter clock and first task")
		await beat("brace")
		await station("fuse")
	for b in buttons():
		if b.text.contains("↓"):
			b.pressed.emit()
			b.pressed.emit()
	await press("Test the work light")
	await read_dialogue()
	await station("winch")
	await press("Pull the handle")
	verify(Run.mode == "panel" and Run.target() == "winch","Slack pull cannot finish lift")
	for i in 3:
		if route == "apart":
			await press("guide your hands")
			await frames(72)
		else:
			var gauge := game.get_node("Handwork").gauge as ProgressBar
			for tick in 240:
				if gauge.value >= 0.62: break
				await frames(1)
			verify(gauge.value >= 0.62,"Tension reaches pull window")
			await press("Pull the handle")
	verify(Run.mode == "dialogue","Three ratchet catches open the gate")
	await read_dialogue()
	verify(not game.level.get_node("PedestrianPassage/FreshBarricade").visible,"Winch clears barricade for north stairs")
	await final_choice(route == "together")

func final_choice(rescue: bool) -> void:
	await beat("mara")
	await station("exit")
	verify(Run.mode == "panel" and Run.ending == "","Final choice requested at north surface")
	verify(panel_contains("Ivo is still holding the gear below") and panel_contains("gate will close"),"Unrescued exit explains the consequence and requires confirmation")
	verify(real_calls.has(7),"Ivo calls from the lifting gear")

	if rescue:
		await press("Turn back for Ivo")
		if route == "lean-rescue": await empty_and_crank()
		if Run.lamp: await tap(KEY_F)
		await walk(Vector3(3.5,0,-7.0))
		await frames(100)
		verify_mimic(7)
		var real_ivo := actor("ivo")
		var shade := actor("shade")
		verify(real_ivo.is_visible_in_tree() and shade.is_visible_in_tree(),"Real Ivo and decoy are separate visible actors")
		verify(game.alternate.visible and game.alternate.position.distance_to(real_ivo.global_position) < game.alternate.position.distance_to(shade.global_position),"Rescue waypoint leads toward the real Ivo")
		var health_before := Run.health
		aim(shade.global_position + Vector3.UP * 1.3)
		await tap(KEY_F)
		for i in 220:
			if not shade.is_visible_in_tree(): break
			aim(shade.global_position + Vector3.UP * 1.3)
			await frames(1)
		verify(not shade.is_visible_in_tree() and Run.health == health_before,"Sustained light disperses final decoy")
		verify(not Run.flags.get("identified_ivo",false) and not Run.flags.get("rescue",false),"Decoy light cannot identify or rescue Ivo")
		if Run.lamp: await tap(KEY_F)
		await station("brace")
		verify(not Run.flags.get("identified_ivo",false) and not Run.flags.get("rescue",false),"Brace in darkness cannot free Ivo")
		aim(player.camera.global_position + Vector3(0,0,4))
		await tap(KEY_F)
		await frames(85)
		verify(not Run.flags.get("identified_ivo",false),"Light facing away from Ivo cannot identify him")
		aim(real_ivo.global_position + Vector3.UP * 1.24)
		await frames(85)
		verify(Run.flags.get("identified_ivo",false) and not Run.flags.get("rescue",false),"Lighting the real visible courier identifies him before operating the brace")
		await station("brace")
		await read_dialogue()
		verify(Run.flags.get("rescue",false),"Timber wedge frees identified Ivo")
		await station("exit")
	else:
		await press("Take Mara")
	await read_dialogue()

func empty_and_crank() -> void:
	if not Run.lamp: await tap(KEY_F)
	for i in 1800:
		if Run.power < 97: break
		await frames(1)
	await tap(KEY_R)
	verify(Run.inventory.cell == 0 and Run.power > 99,"Last mandatory cell fitted")
	var clock_before := Run.remaining
	for i in 30000:
		if not Run.lamp: break
		await frames(1)
	verify(not Run.lamp and Run.power == 0 and Run.mode == "play","Final rescue remains open after complete power depletion")
	verify(is_equal_approx(clock_before,Run.remaining),"Chapter seven has no continuing seal deadline")
	await tap(KEY_R)
	verify(Run.inventory.cell == 0 and Run.power > 0,"Hand crank restores light without a spare cell")

func verify_mimic(ch: int) -> void:
	var observed := false
	for ev in mimic_events:
		if ev.chapter != ch: continue
		observed = true
		verify(ev.source != Vector3.INF and ev.source.distance_to(ev.shade) < 2.5,"Mimic cue comes from figure in chapter "+str(ch))
		verify(ev.source.distance_to(ev.ivo) > 3.0,"Mimic has a different origin from real Ivo")
		var captioned := false
		for entry in transcript:
			if entry.chapter == ch and absi(entry.frame - ev.frame) <= 3 and str(entry.words).to_lower().contains("by the light") and entry.speaker != "Ivo":
				captioned = true
		verify(captioned,"Creature repeats learned phrase with source-labelled caption")
	verify(observed,"Spatial creature repeat in chapter "+str(ch))

func check_ending(rescue: bool) -> void:
	var count := "Three." if rescue else "Two."
	var answers: Array[String] = []
	for entry in transcript:
		if entry.chapter == 7 and entry.speaker == "Mara":
			answers.append(entry.words)
	verify(answers.has(count),"Mara gives the exact final headcount")
	if not rescue:
		verify(answers.has("Thre—") and answers.find("Thre—") < answers.find("Two."),"Interrupted count precedes the correction")
		verify(knock_sources.has(7) and knock_sources[7].is_finite(),"Three faint final knocks have a source below the exit")
	verify(Run.mode == "ending" and Run.ending == ("together" if rescue else "apart"),"Appropriate ending screen")
	verify(line_contains(7,"State the number of people travelling in your party.","Radio"),"Radio repeats its headcount question")
	if route in ["together","apart"]:
		for ch in [1,4]:
			verify(knock_sources.has(ch) and knock_sources[ch].is_finite(),"Three-knock pattern has a spatial source in chapter "+str(ch))

func handle_intruders() -> void:
	var enemy := actor("human")
	verify(is_instance_valid(enemy) and enemy.is_visible_in_tree(),"Human encounter active")
	if failed: return
	var ammo_before := int(Run.inventory.ammo)
	var health_before := Run.health
	if route == "apart":
		key(KEY_C,true)
		if Run.lamp: await tap(KEY_F)
		for i in 520:
			if Run.mode != "play": break
			await frames(1)
		key(KEY_C,false)
		verify(Run.mode == "dialogue" and Run.health == health_before and Run.inventory.ammo == ammo_before,"Crouched dark cover resolves patrol without wounds or shooting")
		return
	for i in 300:
		if Run.health < health_before: break
		await frames(1)
	verify(Run.health < health_before,"Exposed player detected and hurt by patrol")
	await tap(KEY_H)
	verify(Run.health == health_before,"Dressing treats patrol wound")
	# The headless driver cannot capture the mouse. Invoke the same fire routine
	# used by a captured click, which spends a cartridge and raycasts the level.
	player.camera.rotation.x = 1.45
	player._fire()
	player._fire()
	verify(Run.inventory.ammo == ammo_before-1,"Shot misses into ceiling; cooldown blocks second click")
	await frames(26)
	aim(enemy.global_position + Vector3.UP)
	player._fire()
	verify(Run.mode == "play","One direct hit has not ended patrol encounter")
	await frames(26)
	aim(enemy.global_position + Vector3.UP)
	player._fire()
	for i in 150:
		if Run.mode != "play": break
		await frames(1)
	verify(Run.inventory.ammo == ammo_before-3 and Run.mode == "dialogue","Two aimed hits drive off intruder")
