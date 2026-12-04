extends CanvasLayer
## Transit signage, reading overlays and keyboard navigation for the passage.

const Soundscape = preload("res://ui/soundscape.gd")
const PAPER := Color("#f2ede2")
const MUTED := Color("#c2baab")
const MINT := Color("#d9bc89")
const BRASS := Color("#e9b36e")
const DANGER := Color("#f3a08e")
const BORDER := Color("#665f54")
const INK := Color("#201f1d")
const DISPLAY := "display"
const MONO := "mono"
const SOUND_CAPTIONS := {
	"alarm": "Metal rings at the north gate",
	"knock": "Knocking in the service corridor",
	"three_knocks": "Three knocks · two close, one late",
	"mimic": "A clipped echo from maintenance",
	"rumble": "Distant blast",
	"threat": "Footsteps at the stairs",
}

var screen: Control
var soundscape: Node3D
var hud: Control
var modal: Control
var subtitles: PanelContainer
var rail: VBoxContainer
var objective: Label
var chapter_tag: Label
var objective_age := 0.0
var last_objective := ""
var optional_hint: Label
var countdown: Label
var status: Label
var sound_caption: Label
var sound_caption_time := 0.0
var prompt_text: Label
var prompt: PanelContainer
var cursor: Label
var subtitle_speaker: Label
var subtitle_words: Label
var subtitle_next: Button
var table
var board_status: Label
var board_cells: Array[Button] = []
var credits_return := "menu"
var pause_return := "play"
var confirming_new_run := false
var sans := SystemFont.new()
var serif := SystemFont.new()
var mono := SystemFont.new()

func _ready() -> void:
	table = get_tree().get_first_node_in_group("tabletop")
	layer = 8
	sans.font_names = PackedStringArray(["Avenir Next", "Helvetica Neue", "Arial"])
	serif.font_names = PackedStringArray(["Georgia", "Times New Roman"])
	mono.font_names = PackedStringArray(["Menlo", "Monaco", "DejaVu Sans Mono"])
	soundscape = Soundscape.new()
	add_child(soundscape)
	screen = Control.new()
	screen.name = "UnderpassUI"
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(screen)
	_place(screen)
	var scheme := Theme.new()
	scheme.default_font = sans
	scheme.default_font_size = 17
	screen.theme = scheme
	hud = _surface(screen)
	hud.name = "PlayerHUD"
	modal = _surface(screen)
	_build_hud()
	_build_subtitles()
	get_viewport().size_changed.connect(_layout_board)
	Run.mode_changed.connect(_render)
	Run.board_updated.connect(_refresh_board)
	Run.changed.connect(_sync)
	Run.line.connect(_caption)
	Run.sound.connect(_caption_sound)
	_render()

func _process(delta: float) -> void:
	if Run.mode != "play" and Run.mode != "dialogue":
		return
	if Run.mode == "play":
		objective_age += delta
		var reading := objective_age < 11.0 or Input.is_physical_key_pressed(KEY_TAB) or Run.chapter == 6
		objective.visible = reading
		optional_hint.visible = reading and not optional_hint.text.is_empty()
		chapter_tag.text = ("%02d   /   %s" if reading else "%02d   /   %s     [TAB]") % [Run.chapter, Run.chapter_title().to_upper()]
	sound_caption_time = maxf(0.0, sound_caption_time - delta)
	sound_caption.get_parent().visible = Run.settings.captions and sound_caption_time > 0.0 and not subtitles.visible
	var action: String = Run.look_prompt
	prompt.visible = Run.mode == "play" and not action.is_empty()
	if prompt.visible:
		prompt_text.text = action
	if Run.chapter == 6:
		var seconds := ceili(maxf(0, Run.remaining))
		countdown.text = "%02d:%02d  UNTIL THE SEAL SETS" % [floori(float(seconds) / 60.0), seconds % 60]
		countdown.add_theme_color_override("font_color", DANGER if seconds < 25 else BRASS)

func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or Run.mode == "panel":
		return
	var handled := true
	if key.keycode == KEY_ESCAPE:
		match Run.mode:
			"play", "dialogue":
				pause_return = Run.mode
				Run.set_mode("pause")
			"pause": Run.set_mode(pause_return)
			"menu":
				if confirming_new_run:
					_render()
				else:
					handled = false
			"settings": Run.set_mode(Run.settings_return)
			"board": Run.close_board()
			"credits": Run.set_mode(credits_return)
			_: handled = false
	elif Run.mode == "dialogue" and key.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		Run.advance_dialogue()
	elif Run.mode == "board" and key.keycode >= KEY_1 and key.keycode <= KEY_9:
		Run.board_move(key.keycode - KEY_1)
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()

func _place(node: Control, anchors := Vector4(0, 0, 1, 1), edges := Vector4.ZERO) -> void:
	node.anchor_left = anchors.x
	node.anchor_top = anchors.y
	node.anchor_right = anchors.z
	node.anchor_bottom = anchors.w
	node.offset_left = edges.x
	node.offset_top = edges.y
	node.offset_right = edges.z
	node.offset_bottom = edges.w

func _surface(parent: Node) -> Control:
	var child := Control.new()
	parent.add_child(child)
	_place(child)
	child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return child

func _style(fill: Color, outline: Color, vertical: int, horizontal: int) -> StyleBoxFlat:
	var tile := StyleBoxFlat.new()
	tile.bg_color = fill
	tile.border_color = outline
	tile.set_border_width_all(1)
	tile.content_margin_left = horizontal
	tile.content_margin_right = horizontal
	tile.content_margin_top = vertical
	tile.content_margin_bottom = vertical
	return tile

func _plate(parent: Node, fill: Color, outline: Color, vertical: int, horizontal: int) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(fill, outline, vertical, horizontal))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	return panel

func _stack(parent: Node, gap: int = 8) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", gap)
	parent.add_child(column)
	return column

func _row(parent: Node, gap: int = 10) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", gap)
	parent.add_child(row)
	return row

func _label(parent: Node, words: String, px: int, tint := PAPER, face := "") -> Label:
	var item := Label.new()
	item.text = words
	item.add_theme_font_size_override("font_size", px)
	item.add_theme_color_override("font_color", tint)
	if face == DISPLAY:
		item.add_theme_font_override("font", serif)
	elif face == MONO:
		item.add_theme_font_override("font", mono)
	item.add_theme_color_override("font_shadow_color", Color(0.03,0.03,0.02,0.8))
	item.add_theme_constant_override("shadow_offset_y",1)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(item)
	return item

func _wrap(item: Label, width: int = 0) -> Label:
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.custom_minimum_size.x = width
	return item

func _rule(parent: Node, tint := BORDER) -> void:
	var item := ColorRect.new()
	item.custom_minimum_size.y = 1
	item.color = tint
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(item)

func _button(parent: Node, label: String, action: Callable, featured := false) -> Button:
	var item := Button.new()
	item.text = label
	item.custom_minimum_size.y = 43
	item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	item.add_theme_color_override("font_color", INK if featured else PAPER)
	item.add_theme_color_override("font_hover_color", PAPER)
	item.add_theme_color_override("font_focus_color", INK if featured else PAPER)
	item.add_theme_color_override("font_pressed_color", INK)
	item.add_theme_color_override("font_disabled_color", Color("#8b9b94"))
	item.add_theme_stylebox_override("normal", _style(MINT if featured else INK, MINT if featured else BORDER, 8, 16))
	item.add_theme_stylebox_override("hover", _style(Color("#4c4940"), MINT, 8, 16))
	item.add_theme_stylebox_override("pressed", _style(BRASS, BRASS, 8, 16))
	item.add_theme_stylebox_override("disabled", _style(Color("#1c2826"), Color("#374c46"), 8, 16))
	var focus := _style(Color.TRANSPARENT, BRASS, 8, 16)
	focus.draw_center = false
	focus.set_border_width_all(2)
	item.add_theme_stylebox_override("focus", focus)
	item.pressed.connect(func() -> void:
		Run.sfx("select")
		action.call())
	parent.add_child(item)
	return item

func _build_hud() -> void:
	var header := _plate(hud, Color("#1616118a"), Color("#ffffff00"), 10, 14)
	_place(header, Vector4(0, 0, 0, 0), Vector4(28, 24, 408, 24))
	header.get_theme_stylebox("panel").border_width_left = 2
	header.get_theme_stylebox("panel").border_color = Color("#ab946680")
	var header_stack := _stack(header, 3)
	chapter_tag = _label(header_stack, "", 13, MINT, MONO)
	objective = _wrap(_label(header_stack, "", 17), 350)
	optional_hint = _wrap(_label(header_stack, "", 14, MUTED), 350)
	var timer := _plate(hud, Color("#201d18cc"), BORDER, 10, 12)
	_place(timer, Vector4(1, 0, 1, 0), Vector4(-325, 25, -28, 25))
	countdown = _label(timer, "", 15, BRASS, MONO)
	countdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var strip := _plate(hud, Color("#1616117e"), Color.TRANSPARENT, 6, 10)
	_place(strip, Vector4(0, 1, 0, 1), Vector4(28, -60, 28, -27))
	status = _label(strip, "", 13, PAPER, MONO)
	var sounds := _plate(hud, Color("#1616117e"), Color.TRANSPARENT, 6, 10)
	_place(sounds, Vector4(1, 1, 1, 1), Vector4(-357, -60, -28, -27))
	sound_caption = _label(sounds, "", 14, MINT)
	sound_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sounds.hide()
	cursor = _label(hud, "·", 27, PAPER, MONO)
	cursor.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cursor.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cursor.add_theme_color_override("font_shadow_color", INK)
	cursor.add_theme_constant_override("shadow_offset_x", 1)
	cursor.add_theme_constant_override("shadow_offset_y", 1)
	_place(cursor, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-9, -19, 9, 19))
	prompt = _plate(hud, Color("#191916ad"), MINT, 8, 12)
	_place(prompt, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-220, 37, 220, 37))
	var prompt_row := _row(prompt)
	_label(prompt_row, "E", 15, MINT, MONO)
	prompt_text = _wrap(_label(prompt_row, "", 17))
	prompt_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prompt.hide()

func _build_subtitles() -> void:
	subtitles = _plate(screen, Color("#171614bc"), Color.TRANSPARENT, 9, 18)
	_place(subtitles, Vector4(0.18, 1, 0.82, 1), Vector4(0, -130, 0, -32))
	subtitles.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var stack := _stack(subtitles, 4)
	subtitle_speaker = _label(stack, "", 13, MINT, MONO)
	subtitle_speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_words = _wrap(_label(stack, "", 22))
	subtitle_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_next = _button(stack, "Continue   [SPACE]", Run.advance_dialogue)
	subtitle_next.flat = true
	subtitle_next.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	subtitle_next.add_theme_font_size_override("font_size", 13)
	subtitle_next.custom_minimum_size.y = 24
	subtitle_next.size_flags_horizontal = Control.SIZE_SHRINK_END
	subtitle_next.focus_mode = Control.FOCUS_NONE
	subtitles.hide()

func _caption(speaker: String, words: String) -> void:
	var story: bool = Run.mode == "dialogue"
	subtitles.visible = (story or Run.mode == "play") and not words.is_empty() and (story or Run.settings.captions)
	if not subtitles.visible:
		return
	subtitle_speaker.text = speaker.to_upper()
	subtitle_words.text = words
	subtitle_next.visible = story

func _caption_sound(cue: String, _where: Vector3) -> void:
	if Run.mode != "play" or not SOUND_CAPTIONS.has(cue):
		return
	sound_caption.text = SOUND_CAPTIONS[cue]
	sound_caption_time = 2.2

func _sync() -> void:
	hud.visible = Run.mode == "play"
	chapter_tag.text = "CHAPTER %02d   /   %s" % [Run.chapter, Run.chapter_title().to_upper()]
	objective.text = Run.objective()
	if last_objective != objective.text:
		last_objective = objective.text
		objective_age = 0.0
	optional_hint.text = ""
	if Run.chapter == 1 and Run.target() == "hatch":
		optional_hint.text = "WASD Move   /   Shift Sprint   /   C or Ctrl Crouch"
	elif Run.chapter == 3 and Run.target() == "home":
		optional_hint.text = "Spare supplies in the locker. Ask Ivo about the unopened tin." if Run.home_connections() < 2 else "Leave for the watch whenever you’re ready."
	optional_hint.visible = not optional_hint.text.is_empty()
	countdown.get_parent().visible = Run.chapter == 6
	var vitals := "LIGHT  %d%%" % roundi(Run.power) if Run.lamp else ""
	if Run.health < 100: vitals += "    HEALTH  %d" % roundi(Run.health)
	if Input.is_physical_key_pressed(KEY_TAB) or Run.power < 30: vitals += "    CELLS  %d" % Run.inventory.cell
	if Run.chapter == 5 and Run.flags.get("arm", false):
		vitals += "   /   AMMO %d" % Run.inventory.ammo
	if Run.health < 100:
		vitals += "   /   DRESSINGS %d" % Run.inventory.dressings
	status.text = vitals.strip_edges()
	status.get_parent().visible = not status.text.is_empty()
	_caption(Run.speaker, Run.words)

func _render() -> void:
	confirming_new_run = false
	sound_caption_time = 0.0
	for item in modal.get_children():
		modal.remove_child(item)
		item.queue_free()
	modal.visible = Run.mode not in ["play", "dialogue", "panel"]
	board_cells.clear()
	board_status = null
	cursor.visible = Run.mode == "play"
	prompt.hide()
	_sync()
	match Run.mode:
		"menu": _title()
		"pause": _pause()
		"settings": _settings()
		"dead": _dead()
		"board": _board()
		"ending": _ending()
		"credits": _credits()

func _veil(tint: Color) -> void:
	var cover := ColorRect.new()
	cover.color = tint
	modal.add_child(cover)
	_place(cover)

func _gradient() -> void:
	var sweep := Gradient.new()
	sweep.offsets = PackedFloat32Array([0.0, 0.31, 0.65, 1.0])
	sweep.colors = PackedColorArray([Color("#121310f4"), Color("#121310cc"), Color("#11120e30"), Color("#0f100d04")])
	var image := GradientTexture2D.new()
	image.gradient = sweep
	var paint := TextureRect.new()
	paint.texture = image
	paint.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal.add_child(paint)
	_place(paint)

func _title() -> void:
	_veil(Color("#10181a25"))
	_gradient()
	var sheet := _stack(modal, 11)
	_place(sheet, Vector4(0.052, 0.5, 0.052, 0.5), Vector4(0, -230, 362, 230))
	_label(sheet, "ORREL    /    PASSAGE 14", 14, MINT, MONO)
	_rule(sheet, MINT)
	_label(sheet, "UNDERPASS", 56, PAPER, DISPLAY)
	_wrap(_label(sheet, "The world above is at war.\nBelow, life goes on.", 21))
	var gap := Control.new()
	gap.custom_minimum_size.y = 9
	sheet.add_child(gap)
	var primary := _button(sheet, "Continue from checkpoint", Run.resume_save, true)
	var has_checkpoint: bool = Run.has_save()
	primary.visible = has_checkpoint
	var begin := _button(sheet, "New game", _new_run, not has_checkpoint)
	_button(sheet, "Settings", _show_settings)
	_button(sheet, "Credits", func() -> void: _show_credits("menu"))
	_button(sheet, "Quit", _quit)
	_focus.call_deferred(primary if has_checkpoint else begin)

func _quit() -> void:
	soundscape.stop_audio()
	await get_tree().create_timer(0.1).timeout
	get_tree().quit()

func _focus(button: Control) -> void:
	if is_instance_valid(button) and button.is_inside_tree() and button.is_visible_in_tree():
		button.grab_focus()

func _new_run() -> void:
	if not Run.has_save():
		Run.start_new()
		return
	confirming_new_run = true
	for node in modal.get_children():
		modal.remove_child(node)
		node.queue_free()
	_center("CHAPTER CHECKPOINT", "Start over?", 500)
	_wrap(_label(rail, "Starting a new game replaces the saved chapter checkpoint.", 17), 420)
	var cancel := _button(rail, "Keep the checkpoint", _render, true)
	_button(rail, "Start a new game", Run.start_new)
	_focus.call_deferred(cancel)

func _center(signature: String, heading: String, width: int = 540) -> void:
	_veil(Color("#12130f8a"))
	var well := CenterContainer.new()
	modal.add_child(well)
	_place(well)
	var face := _plate(well, Color("#1b1c19eb"), BORDER, 23, 27)
	var stroke := face.get_theme_stylebox("panel") as StyleBoxFlat
	stroke.border_width_top = 3
	stroke.set_corner_radius_all(2)
	face.custom_minimum_size.x = width
	rail = _stack(face, 9)
	_label(rail, signature, 13, MINT, MONO)
	_label(rail, heading, 39, PAPER, DISPLAY)
	_rule(rail)

func _show_settings() -> void:
	Run.set_mode("settings")

func _pause() -> void:
	_center("CHAPTER %02d   /   %s" % [Run.chapter, Run.chapter_title().to_upper()], "Paused")
	var resume := _button(rail, "Resume", func() -> void: Run.set_mode(pause_return), true)
	_button(rail, "Settings", _show_settings)
	_button(rail, "Return to title", Run.to_menu)
	_rule(rail)
	_wrap(_label(rail, "Movement  WASD   ·   Sprint  Shift   ·   Crouch  C / Ctrl\nInteract  E   ·   Flashlight  F   ·   Replace cell  R\nUse dressing  H   ·   Fire  Left mouse button", 15, MUTED), 475)
	_focus.call_deferred(resume)

func _range(parent: Node, label: String, key: String, lower: float, upper: float, interval: float, format: String) -> void:
	var gutter := _row(parent)
	_label(gutter, label, 17)
	var reading := _label(gutter, format % Run.settings[key], 14, MINT, MONO)
	reading.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	reading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var slider := HSlider.new()
	slider.min_value = lower
	slider.max_value = upper
	slider.step = interval
	slider.value = Run.settings[key]
	slider.custom_minimum_size.y = 23
	slider.tooltip_text = label
	slider.add_theme_stylebox_override("slider", _style(INK, BORDER, 4, 4))
	slider.add_theme_stylebox_override("grabber_area", _style(MINT, MINT, 4, 4))
	slider.value_changed.connect(func(value: float) -> void:
		reading.text = format % value
		Run.set_option(key, value))
	parent.add_child(slider)

func _toggle(label: String, key: String, description: String) -> void:
	var toggle := CheckButton.new()
	toggle.text = label
	toggle.button_pressed = Run.settings[key]
	toggle.tooltip_text = description
	toggle.custom_minimum_size.y = 35
	toggle.toggled.connect(func(value: bool) -> void: Run.set_option(key, value))
	rail.add_child(toggle)

func _settings() -> void:
	_center("PLAYER OPTIONS", "Settings")
	_range(rail, "Mouse sensitivity", "sensitivity", 0.2, 3.0, 0.05, "%.2f×")
	_range(rail, "Audio volume", "volume", 0, 1, 0.02, "%.2f")
	_toggle("High quality rendering", "quality", "Full resolution, antialiasing, contact shading and atmospheric light.")
	_toggle("Caption gameplay cues", "captions", "Story conversations always remain readable.")
	var back := _button(rail, "Back", func() -> void: Run.set_mode(Run.settings_return), true)
	_focus.call_deferred(back)

func _dead() -> void:
	_center("CHAPTER %02d   /   CHECKPOINT" % Run.chapter, "The passage goes dark")
	var detail: String = Run.words
	if detail.is_empty():
		detail = "Return to the start of this chapter with its saved supplies."
	_wrap(_label(rail, detail, 17), 489)
	var retry := _button(rail, "Retry this chapter", Run.retry, true)
	_button(rail, "Return to title", Run.to_menu)
	_focus.call_deferred(retry)

func _board() -> void:
	var squares := _surface(modal)
	for index in 9:
		var cell := preload("res://ui/table_square.gd").new()
		cell.flat = true
		cell.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cell.tooltip_text = "Square %d" % (index + 1)
		for state in ["normal","hover","pressed","disabled","focus"]:
			cell.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		cell.pressed.connect(Run.board_move.bind(index))
		squares.add_child(cell)
		board_cells.append(cell)
	var note := _plate(modal, Color("#151410e8"), Color("#6d6353"), 10, 16)
	_place(note,Vector4(0.04,1,0.96,1),Vector4(0,-83,0,-24))
	var row := _row(note,20)
	var text := _stack(row,3)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_status = _label(text,"",18,PAPER)
	_label(text,"Your washers · Ivo’s blue rings     /     Click a square or press 1–9",14,MUTED)
	_button(row,"Leave the table   [ESC]",Run.close_board)
	_refresh_board()
	_layout_board.call_deferred()
	_focus.call_deferred(board_cells[0])

func _layout_board() -> void:
	if Run.mode != "board" or board_cells.size() != 9 or table == null: return
	var camera := get_viewport().get_camera_3d()
	if camera == null: return
	for i in 9:
		board_cells[i].call("project",table.cell_center(i),table.CELL * 0.49,camera)

func _refresh_board() -> void:
	if Run.mode != "board" or board_cells.size() != 9 or Run.board.size() != 9: return
	var first_available: Button = null
	var focus := get_viewport().gui_get_focus_owner() as Button
	for index in range(9):
		var cell := board_cells[index]
		cell.disabled = not str(Run.board[index]).is_empty() or Run.board_finished
		if first_available == null and not cell.disabled: first_available = cell
	board_status.text = Run.board_status
	if focus in board_cells and focus.disabled and first_available != null:
		_focus.call_deferred(first_available)

func _ending() -> void:
	var together: bool = Run.ending == "together"
	_center("NORTH STAIR   /   ORREL", "Three for the ferry" if together else "Two at the stair", 560)
	var afterword := "Mara, Ivo and you take the lower streets to the river." if together else "Mara is beside you as you leave the passage. Ivo stayed below."
	_wrap(_label(rail, afterword, 18), 500)
	var credits := _button(rail, "Credits", func() -> void: _show_credits("ending"), true)
	_button(rail, "Return to title", Run.to_menu)
	_focus.call_deferred(credits)
	modal.modulate.a = 0.0
	var reveal := create_tween()
	reveal.tween_property(modal,"modulate:a",1.0,0.65).set_trans(Tween.TRANS_SINE)

func _show_credits(from: String) -> void:
	credits_return = from
	Run.set_mode("credits")

func _credits() -> void:
	_center("UNDERPASS", "Credits", 650)
	_wrap(_label(rail, "An original game by Onirban Mohi and Codex.\nMade with Godot Engine.", 18), 580)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(580, 239)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.focus_mode = Control.FOCUS_ALL
	rail.add_child(scroll)
	var notices := _stack(scroll, 10)
	notices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(notices,"ART AND MATERIALS",13,MINT,MONO)
	_wrap(_label(notices,"Human models and skins from MakeHuman Community and Data Collection AB, Joel Palmius, Jonas Hauquier and Kasper Olesen. Hand model adapted from Innerscene. Props, surface materials and sky from Poly Haven. Wool carpet photograph from The Metropolitan Museum of Art, Open Access (30.95.149). These source assets are CC0 1.0.",15,MUTED),552)
	_label(notices, "GODOT ENGINE AND THIRD-PARTY NOTICES", 13, MINT, MONO)
	_wrap(_label(notices, Engine.get_license_text(), 15, MUTED), 552)
	var licenses := Engine.get_license_info()
	for entry: Dictionary in Engine.get_copyright_info():
		_label(notices, str(entry.name), 17, PAPER)
		for component: Dictionary in entry.parts:
			_wrap(_label(notices, "\n".join(component.copyright) + "\n" + str(component.license), 14, MUTED), 552)
	for license_id in licenses:
		_label(notices, str(license_id), 17, PAPER)
		_wrap(_label(notices, str(licenses[license_id]), 14, MUTED), 552)
	var back := _button(rail, "Back  [ESC]", func() -> void: Run.set_mode(credits_return), true)
	_focus.call_deferred(back)
