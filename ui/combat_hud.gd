extends CanvasLayer

const INK := Color("#edeee7")
const FADED := Color("#babeb4")
const AMBER := Color("#e7c18a")
const PAPER := Color("#26302f")
var director
var root := Control.new()
var menu := Control.new()
var display := Control.new()
var center := CenterContainer.new()
var rail := VBoxContainer.new()
var heading := Label.new()
var deck := Label.new()
var actions := VBoxContainer.new()
var vital := ProgressBar.new()
var breath := ProgressBar.new()
var status := Label.new()
var equipment := Label.new()
var caption := Label.new()
var prompt := Label.new()
var hint := Label.new()
var wound := ColorRect.new()
var flank := Label.new()
var item_tag := Label.new()
var compact := false
var body_font := SystemFont.new()
var title_font := SystemFont.new()

func _ready() -> void:
	body_font.font_names = PackedStringArray(["Helvetica Neue","Arial","sans-serif"])
	title_font.font_names = PackedStringArray(["Baskerville","Georgia","serif"])
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for canvas in [display,menu]:
		root.add_child(canvas)
		canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay()
	_menu_shell()
	get_viewport().size_changed.connect(_resize)
	_resize()

func _fade(parent: Control, horizontal: bool, colors: PackedColorArray, offsets: PackedFloat32Array) -> TextureRect:
	var grad := Gradient.new()
	grad.colors = colors
	grad.offsets = offsets
	var texture := GradientTexture2D.new()
	texture.gradient = grad
	texture.fill_to = Vector2.RIGHT if horizontal else Vector2.DOWN
	texture.width = 256 if horizontal else 1
	texture.height = 1 if horizontal else 256
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	parent.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect

func _overlay() -> void:
	_fade(display,false,PackedColorArray([Color(0.01,0.025,0.03,0.39),Color(0.01,0.025,0.03,0.0),Color(0.01,0.02,0.018,0.0),Color(0.01,0.02,0.018,0.36)]),PackedFloat32Array([0,0.17,0.72,1]))
	wound.color = Color(0.42,0.075,0.055,0)
	display.add_child(wound)
	wound.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wound.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label(status,display,19,INK)
	status.position = Vector2(39,26)
	var vital_panel := VBoxContainer.new()
	display.add_child(vital_panel)
	vital_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	vital_panel.offset_left = 39
	vital_panel.offset_right = 238
	vital_panel.offset_top = -77
	vital_panel.offset_bottom = -32
	vital_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vital_panel.add_theme_constant_override("separation",6)
	_label(equipment,vital_panel,15,INK)
	_bar(vital,vital_panel,Color("#d9b295"),5)
	_bar(breath,vital_panel,Color("#bcc9ba"),3)
	_label(caption,display,20,INK)
	_bottom_line(caption,-133,10)
	_label(prompt,display,21,AMBER)
	_bottom_line(prompt,-88,10)
	_label(item_tag,display,15,AMBER)
	item_tag.hide()
	_label(flank,display,17,AMBER)
	flank.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_label(hint,display,14,FADED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.offset_left = -515
	hint.offset_right = -39
	hint.offset_top = -52
	hint.offset_bottom = -22

func _bar(bar: ProgressBar, parent: Control, tint: Color, thickness: float) -> void:
	parent.add_child(bar)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(196,thickness)
	bar.add_theme_stylebox_override("background",_box(Color(0.35,0.40,0.38,0.57)))
	bar.add_theme_stylebox_override("fill",_box(tint))

func _box(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	return box

func _bottom_line(label: Label, top: int, inset: int) -> void:
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.offset_left = inset
	label.offset_right = -inset
	label.offset_top = top
	label.offset_bottom = top + 38

func _label(label: Label, parent: Control, size: int, color: Color) -> void:
	parent.add_child(label)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",body_font)
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",color)
	label.add_theme_color_override("font_shadow_color",Color(0.01,0.02,0.02,0.75))
	label.add_theme_constant_override("shadow_offset_y",1)

func _menu_shell() -> void:
	_fade(menu,true,PackedColorArray([Color(0.025,0.045,0.045,0.98),Color(0.025,0.042,0.045,0.91),Color(0.025,0.04,0.045,0.38),Color(0.02,0.03,0.03,0.07)]),PackedFloat32Array([0,0.22,0.51,1]))
	menu.add_child(center)
	center.anchor_bottom = 1.0
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(rail)
	rail.custom_minimum_size.x = 438
	rail.add_theme_constant_override("separation",13)
	var place := Label.new()
	_label(place,rail,14,AMBER)
	place.text = "ORREL     /     NORTH QUAY"
	_label(heading,rail,65,INK)
	heading.add_theme_font_override("font",title_font)
	_label(deck,rail,19,FADED)
	deck.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rail.add_child(actions)
	actions.add_theme_constant_override("separation",6)

func blackout() -> void:
	var cover := ColorRect.new()
	cover.color = Color("#09100f")
	root.add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.mouse_filter = Control.MOUSE_FILTER_STOP

func _resize() -> void:
	compact = get_viewport().get_visible_rect().size.x < 950
	center.offset_left = 32 if compact else 66
	rail.custom_minimum_size.x = 404 if compact else 438
	center.offset_right = center.offset_left + rail.custom_minimum_size.x

func show_state(state: String) -> void:
	if not is_node_ready(): return
	display.visible = state == "play"
	menu.visible = not display.visible
	if not menu.visible:
		if get_viewport().gui_get_focus_owner(): get_viewport().gui_release_focus()
		return
	for child in actions.get_children():
		actions.remove_child(child)
		child.queue_free()
	var first: Button
	match state:
		"title":
			heading.text = "UNDERPASS"
			deck.text = "Orrel is under curfew. The last ferry is coming in across the road. Get through Passage 14 and be at the north gate when it docks."
			first = _button("Enter the crossing",director.start_run,true)
			_button("Controls",director.open_controls)
			_button("Settings",director.open_settings)
			_button("Credits",director.open_credits)
			_button("Quit",director.quit_game)
		"pause":
			heading.text = "At a standstill"
			deck.text = "Passage 14   /   %s" % _time(director.elapsed)
			first = _button("Resume",director.resume_run,true)
			_button("Controls",director.open_controls)
			_button("Settings",director.open_settings)
			_button("Restart crossing",director.start_run)
			_button("Return to title",director.title)
		"controls":
			heading.text = "Controls"
			deck.text = "WASD or arrows   Move     ·     Shift   Sprint\nMouse   Look   ·   Wheel   Camera distance   ·   Left click   Strike\nQ   Heavy strike     ·     Space   Dodge\nRight click   Guard. Time it at impact to parry, then strike to counter.\nE   Pick up     ·     1   Empty hands\n2   Knife     ·     3   Baton     ·     Esc   Pause"
			first = _button("Back",director.go_back,true)
		"settings":
			heading.text = "Settings"
			deck.text = "Display, sound and controls"
			var quality: bool = director.options.quality
			_button("Lighting     " + ("Cinematic" if quality else "Performance"),func(): director.change_option("quality",not quality); show_state("settings"))
			var mode: int = director.options.display
			_button("Display     " + director.WINDOW_MODES[mode],func(): director.change_option("display",(mode + 1) % director.WINDOW_MODES.size()); show_state("settings"))
			var cap: int = director.options.fps_limit
			_button("Frame limit     " + ("Display refresh" if cap == 0 else "%d FPS" % cap),func(): director.change_option("fps_limit",30 if cap == 0 else (60 if cap == 30 else 0)); show_state("settings"))
			_slider("Render scale","scale",0.5,1.0,0.05)
			_slider("Camera distance","camera_distance",3.25,6.25,0.25)
			_slider("Mouse sensitivity","sensitivity",0.4,2.0,0.1)
			_slider("Volume","volume",0.0,1.0,0.05)
			first = _button("Back",director.go_back,true)
		"credits":
			heading.text = "Credits"
			deck.text = "An original game by Onirban Mohi and Codex."
			var notices := RichTextLabel.new()
			notices.custom_minimum_size = Vector2(0,205)
			notices.add_theme_font_override("normal_font",body_font)
			notices.add_theme_font_size_override("normal_font_size",15)
			notices.add_theme_color_override("default_color",FADED)
			var credit := "Remy character model and additional motion performances by Adobe Mixamo. Character fitting, materials and animation integration by UNDERPASS. Original sheet-based cast anatomy from Vitruvian by Sean Buckley and Olaf Delgado-Friedrichs, CharMorph contributors and Dan Ulrich’s scanned hands from Blender Studio. Original garment construction, facial adaptation and hair cards by UNDERPASS. Original cast and skeleton from the MakeHuman Community, Data Collection AB, Joel Palmius, Jonas Hauquier and Kasper Olesen. Surface scans, street and station assets from Poly Haven. Walking, running, sidestepping and backpedaling use retargeted optical motion capture from ACCAD, The Ohio State University (CC BY 3.0). Additional performances from Adobe Mixamo were retargeted and edited for these characters. UNDERPASS contributors created the fitted clothing, action integration, sound, ferry and crossing.\n\nOpen Motion Project · ACCAD / The Ohio State University. The walk, run, sidestep and backward-walk takes were cropped, retargeted and blended for UNDERPASS. Source: accad.osu.edu/research/motion-lab/mocap-system-and-data. License: creativecommons.org/licenses/by/3.0/.\n\nGODOT ENGINE\n"
			credit += Engine.get_license_text()
			for part: Dictionary in Engine.get_copyright_info():
				credit += "\n\n" + str(part.name)
				for component: Dictionary in part.parts:
					credit += "\n" + "\n".join(component.copyright) + "\n" + str(component.license)
			var licenses := Engine.get_license_info()
			for id in licenses: credit += "\n\n" + str(id) + "\n" + str(licenses[id])
			notices.text = credit
			actions.add_child(notices)
			first = _button("Back",director.go_back,true)
		"defeat":
			heading.text = "Left behind"
			deck.text = "The ferry horn carries through the crossing.\n%s  ·  %d opponents down" % [_time(director.elapsed),director.victories]
			first = _button("Try again",director.start_run,true)
			_button("Controls",director.open_controls)
			_button("Return to title",director.title)
		"escaped":
			heading.text = "Northbound"
			deck.text = "The deck shifts under your feet. Beyond the rail, the lights of Orrel recede.\n\n%s  ·  %d opponents down  ·  %d counters" % [_time(director.elapsed),director.victories,director.counters]
			first = _button("Cross again",director.start_run,true)
			_button("Return to title",director.title)
	if is_instance_valid(first): first.grab_focus.call_deferred()

func _button(words: String, pressed: Callable, accent: bool = false) -> Button:
	var button := Button.new()
	button.text = words
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0,37)
	button.add_theme_font_override("font",body_font)
	button.add_theme_font_size_override("font_size",19)
	button.add_theme_color_override("font_color",AMBER if accent else INK)
	for mode in ["normal","hover","pressed","focus"]:
		var style := _box(Color(0.72,0.68,0.52,0.15 if mode != "normal" else 0))
		style.content_margin_left = 13
		if mode == "focus" or (mode == "normal" and accent):
			style.border_width_left = 2
			style.border_color = AMBER
		button.add_theme_stylebox_override(mode,style)
	button.pressed.connect(pressed)
	actions.add_child(button)
	return button

func _slider(title: String, key: String, low: float, high: float, step: float) -> void:
	var row := HBoxContainer.new()
	actions.add_child(row)
	var name_label := Label.new()
	_label(name_label,row,16,FADED)
	name_label.text = title
	name_label.custom_minimum_size.x = 150
	var value := Label.new()
	var control := HSlider.new()
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.min_value = low
	control.max_value = high
	control.step = step
	control.value = float(director.options[key])
	row.add_child(control)
	_label(value,row,15,INK)
	value.custom_minimum_size.x = 51
	var format_value := func(number: float) -> String:
		return "%.2f m" % number if key == "camera_distance" else "%d%%" % roundi(number*100)
	value.text = format_value.call(control.value)
	control.value_changed.connect(func(v: float): director.change_option(key,v); value.text = format_value.call(v))

func _time(seconds: float) -> String:
	return "%d:%02d" % [int(seconds)/60,int(seconds)%60]

func _process(_delta: float) -> void:
	if director.state != "play" or not is_instance_valid(director.player): return
	var p = director.player
	vital.value = 100.0*p.hp/p.max_hp
	breath.value = p.stamina
	equipment.text = {"hands":"EMPTY HANDS","knife":"KNIFE","baton":"BATON"}.get(p.weapon,"")
	if p.stamina < 18: equipment.text += "   /   WINDED"
	elif p.hp < p.max_hp * 0.25: equipment.text += "   /   HURT"
	status.text = director.status_line
	caption.text = director.message if director.message_left > 0 else ""
	prompt.text = director.feedback if director.feedback_left > 0.0 else ""
	if is_instance_valid(director.closest_item): prompt.text = "E     Pick up " + director.closest_item.kind
	elif director.at_call_point(): prompt.text = "E     Signal the wheelhouse"
	hint.text = "WASD  Move    ·    Shift  Sprint" if director.wave == 0 else ""
	if director.wave == 1 and director.victories == 0:
		hint.text = "LMB  Strike    ·    RMB  Guard    ·    Space  Dodge"
	wound.color.a = director.flash*0.26
	_threat_direction(p)
	item_tag.hide()
	var item: RigidBody3D = director.visible_item
	if director.item_in_sight and is_instance_valid(item) and not item.claimed and not director.owned.has(item.kind):
		var lens: Camera3D = p.camera
		var at: Vector3 = item.handle_position()+Vector3.UP*0.12
		if lens.is_position_in_frustum(at):
			item_tag.text = "◇  " + str(item.kind).capitalize()
			item_tag.reset_size()
			item_tag.position = lens.unproject_position(at) - Vector2(item_tag.size.x*0.5,item_tag.size.y)
			item_tag.show()

func _threat_direction(p: CharacterBody3D) -> void:
	flank.visible = false
	var threat: Node3D = director.current_attacker
	if not is_instance_valid(threat) or threat.get("attack_phase") != "windup": return
	if p.position.distance_squared_to(threat.position) > 13.0: return
	var camera: Camera3D = p.get("camera")
	var at := threat.global_position+Vector3.UP
	var bounds := get_viewport().get_visible_rect().size
	var behind := camera.is_position_behind(at)
	if not behind and Rect2(bounds*0.06,bounds*0.88).has_point(camera.unproject_position(at)): return
	var right := (at-p.position).dot(camera.global_basis.x) >= 0.0
	flank.text = "Behind  ›" if right else "‹  Behind"
	flank.position = Vector2(bounds.x*0.82 if right else bounds.x*0.12,bounds.y*0.57)
	flank.visible = true
