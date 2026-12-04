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
	_fade(display,false,PackedColorArray([Color(0.01,0.025,0.03,0.39),Color.TRANSPARENT,Color.TRANSPARENT,Color(0.01,0.02,0.018,0.64)]),PackedFloat32Array([0,0.17,0.72,1]))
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
			deck.text = "The last ferry leaves at dusk. Its boarding gate is on the far side of Passage 14."
			first = _button("Enter the crossing",director.start_run,true)
			_button("Controls",director.open_controls)
			_button("Settings",director.open_settings)
			_button("Quit",get_tree().quit)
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
			deck.text = "WASD or arrows   Move     ·     Shift   Sprint\nMouse   Look     ·     Left click   Strike\nQ   Heavy strike     ·     Space   Dodge\nRight click   Guard. Time it at impact to parry, then strike to counter.\nE   Pick up     ·     1   Empty hands\n2   Knife     ·     3   Baton     ·     Esc   Pause"
			first = _button("Back",director.go_back,true)
		"settings":
			heading.text = "Settings"
			deck.text = "Display, sound and controls"
			var quality: bool = director.options.quality
			_button("Lighting     " + ("Cinematic" if quality else "Performance"),func(): director.change_option("quality",not quality); show_state("settings"))
			_slider("Render scale","scale",0.5,1.0,0.05)
			_slider("Mouse sensitivity","sensitivity",0.4,2.0,0.1)
			_slider("Volume","volume",0.0,1.0,0.05)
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
	value.text = "%d%%" % roundi(control.value * 100)
	control.value_changed.connect(func(v: float): director.change_option(key,v); value.text = "%d%%" % roundi(v*100))

func _time(seconds: float) -> String:
	return "%d:%02d" % [int(seconds)/60,int(seconds)%60]

func _process(_delta: float) -> void:
	if director.state != "play" or not is_instance_valid(director.player): return
	var p = director.player
	vital.value = 100.0*p.hp/p.max_hp
	breath.value = p.stamina
	equipment.text = {"hands":"EMPTY HANDS","knife":"KNIFE","baton":"BATON"}.get(p.weapon,"")
	status.text = director.status_line
	caption.text = director.message if director.message_left > 0 else ""
	prompt.text = ""
	if is_instance_valid(director.closest_item): prompt.text = "E     Pick up " + director.closest_item.kind
	hint.text = "WASD  Move    ·    Shift  Sprint" if director.wave == 0 else ""
	if director.wave == 1 and director.victories == 0:
		hint.text = "LMB  Strike    ·    RMB  Guard    ·    Space  Dodge"
	wound.color.a = director.flash*0.26
