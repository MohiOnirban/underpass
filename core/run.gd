extends Node
## Persistent chapter director. A beat commits when its last line has been read.

signal changed()
signal mode_changed()
signal chapter_changed(chapter: int)
signal stage_changed()
signal line(speaker: String, words: String)
signal sound(cue: String, at: Vector3)
signal interaction(id: String)
signal restored()
signal board_updated()

const Book = preload("res://story/book.gd")
const Grid = preload("res://core/grid.gd")
const TITLES := ["The Arrival", "The Strangers", "A Temporary Home", "Something in the Darkness", "The Discovery", "Trapped", "The Escape"]
const CHECKPOINTS := {1:"start", 2:"hatch", 3:"table", 4:"table", 5:"switch", 6:"cover", 7:"winch"}
const OPTIONS := {"sensitivity": 1.0, "volume": 0.75, "quality": true, "captions": true}
var mode := "menu"
var chapter := 1
var step := 0
var flags: Dictionary = {}
var inventory: Dictionary = {}
var health := 100.0
var power := 80.0
var lamp := false
var remaining := 0.0
var ending := ""
var settings: Dictionary = OPTIONS.duplicate()
var look_prompt := ""
var speaker := ""
var words := ""
var board: Array = []
var board_status := ""
var board_finished := false
var board_winner := ""
var board_games := 0
var settings_return := "menu"
var _queue: Array = []
var _after := ""
var _subtitle_left := 0.0
var _second := 0.0
var _next_shot := 0.0
var _crank_ready := 0.0
var _checkpoint_anchor := "start"
var _profile := ""
var panel_id := ""

func _ready() -> void:
	_profile = OS.get_environment("UNDERPASS_DATA_DIR")
	if _profile.is_empty():
		_profile = ProjectSettings.globalize_path("user://")
	DirAccess.make_dir_recursive_absolute(_profile)
	var options := ConfigFile.new()
	if options.load(_profile.path_join("settings.cfg")) == OK:
		for key in OPTIONS:
			var stored: Variant = options.get_value("options", key, OPTIONS[key])
			if typeof(stored) == typeof(OPTIONS[key]):
				settings[key] = stored
	_reset_resources()
	_apply_settings()

func _reset_resources() -> void:
	inventory = {"food": 0, "cell": 1, "ammo": 0, "dressings": 1}
	health = 100.0
	power = 80.0
	lamp = false
	_next_shot = 0.0
	_crank_ready = 0.0
	remaining = 0.0
	flags = {}
	ending = ""
	board_games = 0
	_queue.clear()
	_after = ""
	speaker = ""
	words = ""
	look_prompt = ""

func chapter_title() -> String:
	return TITLES[clampi(chapter - 1, 0, TITLES.size() - 1)]

func _beat() -> Dictionary:
	return Book.BEATS[step]

func target() -> String:
	return str(_beat().id)

func objective() -> String:
	if target() == "home" and home_connections() >= 2:
		return "Stay as long as you like. Speak to Mara to take the first watch."
	if target() == "exit" and flags.get("rescue", false):
		return "Take the north stairs with Ivo and Mara."
	return str(_beat().objective)

func set_mode(value: String) -> void:
	if mode == value:
		return
	if value == "settings":
		settings_return = mode
	mode = value
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if mode == "play" else Input.MOUSE_MODE_VISIBLE
	mode_changed.emit()
	changed.emit()

func to_menu() -> void:
	_queue.clear()
	_after = ""
	words = ""
	look_prompt = ""
	set_mode("menu")

func start_new() -> void:
	_reset_resources()
	step = 0
	chapter = 1
	_checkpoint_anchor = "start"
	set_mode("play")
	restored.emit()
	chapter_changed.emit(chapter)
	stage_changed.emit()
	_save()
	_intro()

func _intro() -> void:
	var passage: Array = _beat().get("intro", [])
	if passage.size() > 0:
		_dialogue(passage, "")

func _enter_step() -> void:
	step += 1
	if step >= Book.BEATS.size():
		step = Book.BEATS.size() - 1
		_finish()
		return
	while _beat().ch == 2 and flags.get("early_" + str(_beat().id), false):
		step += 1
	var next_chapter := int(_beat().ch)
	if next_chapter != chapter:
		chapter = next_chapter
		_checkpoint_anchor = str(CHECKPOINTS[chapter])
		if chapter == 6:
			remaining = 100.0 + (35.0 if flags.get("gift", false) else 0.0) + (12.0 if flags.get("spare", false) else 0.0) + (18.0 if flags.get("prepare", false) else 0.0)
		chapter_changed.emit(chapter)
		_save()
	stage_changed.emit()
	changed.emit()
	_intro()
	if target() == "lamp_on" and lamp:
		act("lamp_on")

func _dialogue(lines: Array, after: String) -> void:
	_queue = lines.duplicate(true)
	_after = after
	if _queue.is_empty():
		_end_dialogue()
		return
	set_mode("dialogue")
	_next_line()

func _next_line() -> void:
	var pair: Array = _queue.pop_front()
	say(str(pair[0]), str(pair[1]))
	var cue := str(pair[2]) if pair.size() > 2 else "voice"
	var at := Vector3.INF
	if cue == "ivo_call":
		var ivo := get_tree().get_first_node_in_group("ivo") as Node3D
		if ivo: at = ivo.global_position + Vector3.UP * 1.55
	elif cue == "three_knocks":
		var passage := get_tree().get_first_node_in_group("passage")
		if passage:
			var source := "hatch" if chapter == 1 else ("shade" if chapter == 4 else "winch")
			at = Vector3(passage.call("anchor", source)) + Vector3.UP
	sfx(cue, at)

func advance_dialogue() -> void:
	if mode != "dialogue":
		return
	if _queue.is_empty():
		_end_dialogue()
	else:
		_next_line()

func _end_dialogue() -> void:
	var action := _after
	_after = ""
	words = ""
	speaker = ""
	line.emit("", "")
	set_mode("play")
	if action == "step":
		_enter_step()
	elif action == "finish":
		set_mode("ending")

func say(who: String, text: String) -> void:
	speaker = who
	words = text
	_subtitle_left = clampf(2.1 + text.length() * 0.055, 3.0, 9.0)
	line.emit(who, text)

func sfx(cue: String, at: Vector3 = Vector3.INF) -> void:
	sound.emit(cue, at)

func _optional(id: String) -> Dictionary:
	for entry: Dictionary in Book.OPTIONALS.get(id, []):
		if chapter < int(entry.from) or chapter > int(entry.to):
			continue
		if flags.get("read_%s_%s" % [id, entry.from], false):
			continue
		if entry.get("effect", "") == "gift" and int(inventory.food) < 1:
			continue
		return entry
	return {}

func home_connections() -> int:
	var count := 0
	if flags.get("bench",false) or flags.get("conversation_mara",false): count += 1
	if flags.get("story_ivo",false) or flags.get("conversation_ivo",false): count += 1
	for key in ["board_done","gift"]:
		if flags.get(key, false): count += 1
	return count

func _activity(id: String) -> Dictionary:
	for entry: Dictionary in Book.HOME_ACTIVITIES:
		if str(entry.id) == id: return entry
	return {}

func prompt_for(id: String) -> String:
	if mode != "play": return ""
	if id == "register": return "Read the night register"
	if id == "order" and chapter >= 5: return "Read the closure order"
	if chapter == 2 and _can_meet_early(id):
		return str(_arrival_activity(id).prompt)
	if id == target(): return str(_beat().prompt)
	if chapter == 3:
		match id:
			"board": return "Play noughts and crosses with Ivo"
			"ball": return "Kick the old football"
			"mara": return "Sit a moment with Mara / talk about the watch"
			"ivo": return "Sit with Ivo"
			"bench": return "Sit beside the lamp"
			"crates":
				if not flags.get("prepare",false): return "Make room on the shelves"
	if chapter == 7 and target() == "exit" and id in ["brace","ivo"] and not flags.get("rescue", false):
		return "Wedge the timber for Ivo" if id == "brace" else "Help Ivo free his hand"
	var extra := _optional(id)
	return "" if extra.is_empty() else str(extra.prompt)

func act(id: String) -> void:
	if mode != "play" or id.is_empty(): return
	if id == "register" or (id == "order" and chapter >= 5):
		open_panel(id)
		return
	if chapter == 3 and _home_action(id): return
	if chapter == 2 and _can_meet_early(id):
		var arrival := _arrival_activity(id)
		flags["early_" + id] = true
		_apply_effect(str(arrival.get("effect","")))
		interaction.emit(id)
		var dialogue: Array = arrival.lines.duplicate(true)
		if id == "ivo" and target() == "mara":
			dialogue.push_front(["Mara","Easy on that ankle. You can let go of my arm now."])
		_dialogue(dialogue,"")
		return
	if id == target() and id != "home":
		if (chapter == 1 and id == "radio") or (chapter == 6 and id in ["fuse","winch"]) or (id == "exit" and not flags.get("rescue",false)):
			open_panel(id)
			return
		if id == "cover":
			var p := get_tree().get_first_node_in_group("player")
			if p and not bool(p.get("crouched")):
				say("Mara", "Get low, beside me. Hold C or Ctrl.")
				return
		_complete_beat()
		return
	if chapter == 7 and target() == "exit" and id in ["brace","ivo"] and not flags.get("rescue", false):
		if not lamp:
			say("Ivo", "Light, please. I need to see where my fingers are. [F]")
			return
		var cast := get_tree().get_first_node_in_group("cast")
		if not flags.get("identified_ivo",false) and (cast == null or not cast.call("try_identify_ivo")):
			say("At the brace", "Aim the light at the courier's red cap. Wait for him to answer.")
			return
		flags.rescue = true
		interaction.emit("brace")
		sfx("clear")
		_dialogue(Book.RESCUE_LINES, "")
		return
	var extra := _optional(id)
	if not extra.is_empty(): _read_optional(id, extra)

func _read_optional(id: String, extra: Dictionary) -> void:
	flags["read_%s_%s" % [id, extra.from]] = true
	_apply_effect(str(extra.get("effect", "")))
	interaction.emit(id)
	_dialogue(extra.lines, "")

func _arrival_activity(id: String) -> Dictionary:
	for beat: Dictionary in Book.BEATS:
		if beat.ch == 2 and beat.id == id: return beat
	return {}

func _can_meet_early(id: String) -> bool:
	if id not in ["ivo","pantry"] or target() == id or flags.get("early_" + id,false): return false
	if id == "ivo": return target() == "mara"
	return target() in ["mara","ivo"]

func _complete_beat() -> void:
	var id := target()
	sfx(_cue_for(id))
	_apply_effect(str(_beat().get("effect", "")))
	interaction.emit(id)
	_dialogue(_beat().lines, "step")

func open_panel(id: String) -> void:
	panel_id = id
	set_mode("panel")

func leave_panel() -> void:
	if mode != "panel": return
	panel_id = ""
	set_mode("play")

func finish_panel(id: String) -> void:
	if mode != "panel" or panel_id != id or id != target(): return
	leave_panel()
	_complete_beat()

func _home_action(id: String) -> bool:
	match id:
		"mara", "ivo":
			open_panel(id)
		"board":
			_open_board()
		"pass_return":
			sfx("return")
			if not flags.get("pass_return", false):
				flags.pass_return = true
				_dialogue(_activity(id).lines, "")
		"board_done", "bench", "crates":
			if flags.get(id,false) and id != "bench": return true
			flags[id] = true
			var activity := _activity(id)
			_apply_effect(str(activity.get("effect","")))
			interaction.emit(id)
			_dialogue(activity.lines, "")
		_:
			return false
	return true

func visit(choice: String) -> void:
	if mode != "panel" or chapter != 3 or panel_id not in ["ivo","mara"]: return
	var visitor := panel_id
	leave_panel()
	if visitor == "mara" and choice == "watch" and home_connections() >= 2:
		_dialogue(_activity("mara").lines, "step")
	elif visitor == "mara" and choice == "bench":
		act("bench")
	elif visitor == "ivo" and choice == "gift":
		var gift := _optional("ivo")
		if not gift.is_empty(): _read_optional("ivo",gift)
	elif visitor == "ivo" and choice == "board":
		_open_board()
	elif visitor == "ivo" and choice == "story":
		flags.story_ivo = true
		_dialogue([["Ivo","I deliver soup to a man who lives on the sixth floor. He always asks me to time how long it takes to get up the stairs."],["You","What's your record?"],["Ivo","Six minutes. His wife's record was four. I could do it in three, but he likes hearing that she was faster."],["Ivo","Last Thursday the soup was cold. He didn't even touch it. Said he just fancied a race."]], "")

func _cue_for(id: String) -> String:
	match id:
		"hatch", "exit", "winch", "brace": return "door"
		"pantry", "crates", "locker", "fuse": return "pickup"
		"board_done": return "board"
		"pass_return": return "return"
		"repel": return "shade"
	return "click"

func _apply_effect(effect: String) -> void:
	if effect.is_empty():
		return
	flags[effect] = true
	match effect:
		"food": inventory.food += 2
		"share", "gift": inventory.food = maxi(int(inventory.food) - 1, 0)
		"prepare": inventory.dressings += 1
		"rest": health = minf(100.0, health + 30)
		"spare", "cell": inventory.cell += 1
		"arm":
			inventory.ammo = 6
			inventory.dressings += 1
		"stabilize": power = maxf(35.0, power)
	changed.emit()

func _finish() -> void:
	ending = "together" if flags.get("rescue", false) else "apart"
	sfx("clear")
	_dialogue(Book.ENDING_LINES[ending], "finish")

func toggle_lamp() -> void:
	if mode != "play": return
	if power <= 0.0 and not lamp:
		say("Torch", "No charge. Press R to fit a cell or wind the dynamo.")
		return
	lamp = not lamp
	sfx("click")
	changed.emit()
	if lamp: act("lamp_on")

func use_cell() -> void:
	if mode != "play": return
	if power >= 98.0:
		say("Torch", "Already fully charged.")
		return
	if int(inventory.cell) > 0:
		inventory.cell -= 1
		power = 100.0
		say("Torch", "Fresh cell fitted.")
	elif _crank_ready <= 0.0:
		power = minf(100.0, power + 20.0)
		_crank_ready = 8.0
		say("Torch", "The hand crank puts a little light back in the beam.")
	else:
		say("Torch", "Let the dynamo settle a moment.")
	sfx("click")
	changed.emit()

func heal() -> void:
	if mode != "play": return
	if health < 100 and int(inventory.dressings) > 0:
		inventory.dressings -= 1
		health = minf(100, health + 50)
		say("Dressing", "You wrap the cut. The bleeding stops.")
		sfx("pickup")
	elif health >= 100:
		say("Dressing", "You can save the dressing.")
	else:
		say("Dressing", "None left.")
	changed.emit()

func shoot() -> bool:
	if mode != "play" or not flags.get("arm", false) or _next_shot > 0.0 or chapter != 5: return false
	_next_shot = 0.38
	if int(inventory.ammo) == 0:
		sfx("click")
		say("Mara", "Stay out of sight. We'll outlast them.")
		return false
	inventory.ammo -= 1
	sfx("shot")
	changed.emit()
	return true

func hurt(amount: float) -> void:
	if mode != "play" or amount <= 0.0: return
	health = maxf(0.0, health - amount)
	sfx("hit")
	changed.emit()
	if health <= 0.0:
		say("Checkpoint", "The passage goes dark.")
		set_mode("dead")

func _process(delta: float) -> void:
	if mode == "panel" and chapter == 6:
		_tick_seal(delta)
		return
	if mode != "play": return
	_next_shot = maxf(0, _next_shot - delta)
	_crank_ready = maxf(0, _crank_ready - delta)
	if lamp:
		power = maxf(0.0, power - delta * 0.21)
		if power <= 0.0:
			lamp = false
			say("Torch", "The cell has gone flat. Press R.")
	if chapter == 6: _tick_seal(delta)
	if _subtitle_left > 0.0:
		_subtitle_left -= delta
		if _subtitle_left <= 0.0:
			words = ""
			speaker = ""
			line.emit("", "")
	_second += delta
	if _second >= 0.5:
		_second = 0.0
		changed.emit()

func _tick_seal(delta: float) -> void:
	remaining = maxf(0.0, remaining - delta)
	if remaining <= 0.0:
		say("The north stair", "The seal has set. Try again from the chapter checkpoint.")
		set_mode("dead")

func _open_board() -> void:
	board = ["", "", "", "", "", "", "", "", ""]
	board_finished = false
	board_winner = ""
	board_status = "Your move. Place a washer in any empty square."
	set_mode("board")
	board_updated.emit()

func board_move(index: int) -> void:
	if mode != "board" or board_finished or index < 0 or index >= 9 or board[index] != "":
		return
	board[index] = "X"
	sfx("board")
	if Grid.result(board) == "":
		var reply: int = Grid.reply(board, board_games)
		if reply >= 0: board[reply] = "O"
	board_winner = Grid.result(board)
	board_finished = not board_winner.is_empty()
	if board_finished:
		board_games += 1
		board_status = {"X":"Three washers. You win.", "O":"Ivo has a line. He wins.", "draw":"A draw. Every square has an owner."}[board_winner]
	board_updated.emit()
	changed.emit()

func close_board() -> void:
	if mode != "board": return
	set_mode("play")
	if board_finished and chapter == 3: act("board_done")

func set_option(key: String, value: Variant) -> void:
	if not OPTIONS.has(key): return
	match key:
		"sensitivity": settings[key] = clampf(float(value), 0.2, 3.0)
		"volume": settings[key] = clampf(float(value), 0.0, 1.0)
		_: settings[key] = bool(value)
	_apply_settings()
	var config := ConfigFile.new()
	for label in settings: config.set_value("options", label, settings[label])
	config.save(_profile.path_join("settings.cfg"))
	changed.emit()

func _apply_settings() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, float(settings.volume))))
	AudioServer.set_bus_mute(0, float(settings.volume) <= 0.0)
	get_viewport().msaa_3d = Viewport.MSAA_2X if settings.quality else Viewport.MSAA_DISABLED
	get_viewport().scaling_3d_scale = 1.0 if settings.quality else 0.78

func _save() -> void:
	var data := ConfigFile.new()
	var record := {"version":1, "step":step, "chapter":chapter, "health":maxf(health, 65), "power":maxf(power, 25), "lamp":lamp, "flags":flags, "inventory":inventory, "remaining":remaining, "anchor":_checkpoint_anchor, "games":board_games}
	for key in record: data.set_value("run", key, record[key])
	var path := _profile.path_join("chapter.cfg")
	if data.save(path + ".tmp") == OK:
		DirAccess.rename_absolute(path + ".tmp", path)

func _read_save() -> Dictionary:
	var data := ConfigFile.new()
	if data.load(_profile.path_join("chapter.cfg")) != OK: return {}
	if data.get_value("run","version",0) != 1: return {}
	var record := {}
	for key in ["step","chapter","health","power","lamp","flags","inventory","remaining","anchor","games"]:
		if not data.has_section_key("run", key): return {}
		record[key] = data.get_value("run",key)
	if typeof(record.step) != TYPE_INT or record.step < 0 or record.step >= Book.BEATS.size(): return {}
	if typeof(record.chapter) != TYPE_INT or Book.BEATS[record.step].ch != record.chapter: return {}
	if typeof(record.flags) != TYPE_DICTIONARY or typeof(record.inventory) != TYPE_DICTIONARY: return {}
	if typeof(record.lamp) != TYPE_BOOL or typeof(record.games) != TYPE_INT or record.games < 0: return {}
	if typeof(record.anchor) != TYPE_STRING or record.anchor != CHECKPOINTS[record.chapter]: return {}
	for key in ["health","power","remaining"]:
		if typeof(record[key]) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(record[key])): return {}
	if record.health <= 0 or record.health > 100 or record.power < 0 or record.power > 100: return {}
	if record.remaining < 0 or record.remaining > 165 or (record.chapter == 6 and record.remaining <= 0): return {}
	for key in ["food","cell","ammo","dressings"]:
		if typeof(record.inventory.get(key)) != TYPE_INT or record.inventory[key] < 0: return {}
	for key in record.flags:
		if typeof(key) not in [TYPE_STRING, TYPE_STRING_NAME] or typeof(record.flags[key]) != TYPE_BOOL: return {}
	return record

func has_save() -> bool:
	return not _read_save().is_empty()

func spawn_anchor() -> String:
	return _checkpoint_anchor

func resume_save() -> void:
	var record := _read_save()
	if record.is_empty(): return
	_reset_resources()
	for key in ["step","chapter","health","power","lamp","flags","inventory","remaining"]:
		set(key, record[key])
	_checkpoint_anchor = str(record.anchor)
	board_games = int(record.games)
	set_mode("play")
	restored.emit()
	chapter_changed.emit(chapter)
	stage_changed.emit()
	changed.emit()
	_intro()

func retry() -> void:
	resume_save()
