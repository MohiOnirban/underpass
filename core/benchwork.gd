extends CanvasLayer
## Close-up views of the small things people do with their hands in the passage.

const Papers = preload("res://story/records.gd")
const Company = preload("res://core/company.gd")
signal table_view(active: bool)

const INK := Color("#1c1c19ee")
const PAPER := Color("#e8dfc7")
const MINT := Color("#d6c097")
const BRASS := Color("#edbb72")

var screen := ColorRect.new()
var rows: VBoxContainer
var detail: Label
var display: Label
var gauge: ProgressBar
var timer_tag: Label
var switches: Array[Button] = []
var knob := 0
var contacts := [0, 1, 2]
var pulls := 0
var swing := 0.0
var tuning := false

func _ready() -> void:
	name = "Handwork"
	layer = 12
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.color = Color(0.018,0.035,0.04,0.80)
	Run.mode_changed.connect(_refresh)
	screen.hide()

func _refresh() -> void:
	screen.visible = Run.mode == "panel"
	tuning = false
	if not screen.visible: return
	for child in screen.get_children():
		screen.remove_child(child)
		child.queue_free()
	switches.clear()
	gauge = null
	timer_tag = null
	table_view.emit(false)
	var visiting := Run.panel_id in ["ivo","mara"]
	screen.color = Color(0.018,0.017,0.013,0.09 if visiting else 0.60)
	var center := CenterContainer.new()
	screen.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if visiting:
		center.anchor_left = 0.53
		center.offset_right = -16.0
	var plate := PanelContainer.new()
	plate.custom_minimum_size = Vector2(528 if visiting else 626, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = INK
	style.border_color = Color("#736750")
	style.set_border_width_all(1)
	style.border_width_top = 4
	style.content_margin_left = 23
	style.content_margin_right = 23
	style.content_margin_top = 24
	style.content_margin_bottom = 23
	plate.add_theme_stylebox_override("panel", style)
	center.add_child(plate)
	rows = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 12)
	plate.add_child(rows)
	match Run.panel_id:
		"radio": _radio()
		"mara", "ivo": _company()
		"fuse": _power_box()
		"winch": _winch()
		"exit": _departure()
		"register", "order": _read_paper()
	var back := _button("Step away", Run.leave_panel)
	back.grab_focus()
	if Run.chapter == 6:
		timer_tag = _text("",16,BRASS)

func _text(value: String, size_px: int, tone: Color = PAPER) -> Label:
	var node := Label.new()
	node.text = value
	node.add_theme_font_size_override("font_size", size_px)
	node.add_theme_color_override("font_color",tone)
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.custom_minimum_size.x = 460.0 if Run.panel_id in ["mara","ivo"] else 550.0
	rows.add_child(node)
	return node

func _heading(kicker: String, title: String) -> void:
	_text(kicker, 15, MINT)
	_text(title, 35)

func _style(color: Color, line_color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = line_color
	box.set_border_width_all(1)
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 7
	box.content_margin_bottom = 7
	return box

func _button(title: String, callback: Callable, parent: Container = null) -> Button:
	var b := Button.new()
	b.text = title
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size",18)
	b.add_theme_color_override("font_color",PAPER)
	b.add_theme_stylebox_override("normal",_style(Color("#35332b"),Color("#635c4f")))
	b.add_theme_stylebox_override("hover",_style(Color("#514c3e"),MINT))
	b.add_theme_stylebox_override("focus",_style(Color(0.22,0.32,0.30,0.2),BRASS))
	b.pressed.connect(callback)
	if parent == null: rows.add_child(b)
	else: parent.add_child(b)
	return b

func _read_paper() -> void:
	var copy: Dictionary = Papers.PAPERS[Run.panel_id]
	_heading(copy.office, copy.title)
	for words: String in copy.lines: _text(words,19)
	_text(copy.stamp,17,BRASS)

func _company() -> void:
	if Run.panel_id == "mara":
		_heading("BY THE KETTLE", "Mara")
		_text("Mara warms her palms around a chipped enamel cup. She nudges a folded blanket along the bench.",20)
		_button("Sit with her and listen", Run.visit.bind("bench"))
		if Run.home_connections() >= 2:
			_button("Tell her you'll take the first watch",Run.visit.bind("watch"))
		else:
			_text("“No hurry. We've got the rest of the evening.”",17,MINT)
	else:
		_heading("AT THE TABLE", "Ivo")
		_text("He rolls a washer across the backs of his fingers. It drops through the gap, and he laughs.",20)
		_button("Ask about his delivery route",Run.visit.bind("story"))
		_button("Set out the board",Run.visit.bind("board"))
		if int(Run.inventory.food) > 0 and not Run.flags.get("gift",false):
			_button("Open your last tin and share it",Run.visit.bind("gift"))

	Company.populate(self, Run.panel_id)

func _radio() -> void:
	_heading("ORREL MUNICIPAL SERVICE  /  VHF", "Find the ferry broadcast")
	_text("A strip of masking tape reads “94.6 — river notices.” The tuning wheel still turns.",19)
	display = _text("",30,BRASS)
	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = 12
	slider.step = 1
	slider.tick_count = 13
	slider.custom_minimum_size.y = 32
	rows.add_child(slider)
	detail = _text("",19,MINT)
	knob = 2
	slider.value = knob
	slider.value_changed.connect(func(v:float): set_frequency(roundi(v)))
	_button("Listen to this frequency",_receive)
	set_frequency(knob)

func set_frequency(index: int) -> void:
	knob = clampi(index,0,12)
	display.text = "%.1f   MHz" % (93.0 + knob * 0.2)
	var messages := {1:"A woman reads the names of missing streets.",4:"“Lower east • shelter line • do you copy?”",8:"A clear three-note municipal chime.",11:"“Shutters down on the depot side.”"}
	detail.text = messages.get(knob,"Static. The carrier drifts in and out.")
	Run.sfx("click")

func _receive() -> void:
	if knob == 8:
		Run.finish_panel("radio")
	else:
		detail.text = {1:"“Willow Row. If you've come down from Willow Row, come to the school.”",4:"“We have water. Bring your own cup.”",11:"“Somebody tell the ferry there's a queue forming at the furniture depot.”"}.get(knob,"Nothing intelligible. Check the number on the tape.")
		Run.sfx("hum")

func _power_box() -> void:
	_heading("NORTH GATE  /  EMERGENCY BUS", "Bring up the work light")
	_text("Three ceramic selectors feed one line. Match each selector to the word stamped under its socket.",19)
	contacts = [0,1,2]
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation",10)
	rows.add_child(strip)
	for i in range(3):
		var b := _button("",_rotate_contact.bind(i),strip)
		b.custom_minimum_size = Vector2(174,62)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		switches.append(b)
	detail = _text("",17,MINT)
	_label_contacts()
	_button("Test the work light",_test_line)

func _label_contacts() -> void:
	var words := ["RETURN","LAMP","FEED"]
	var target_words := ["FEED","RETURN","LAMP"]
	for i in range(3): switches[i].text = "%s\n↓  %s" % [words[contacts[i]],target_words[i]]
	detail.text = "Mara calls from the landing. “Left to right. Supply, return, then the lamp.”"

func _rotate_contact(i: int) -> void:
	contacts[i] = (int(contacts[i])+1)%3
	Run.sfx("click")
	_label_contacts()

func _test_line() -> void:
	if contacts == [2,0,1]:
		Run.finish_panel("fuse")
	else:
		detail.text = "The relay chatters. Turn the mismatched selectors and try again."
		Run.sfx("hum")

func _winch() -> void:
	_heading("NORTH LIFT  /  HAND OPERATION", "Raise the gate with Mara")
	_text("Mara takes the slack. Pull when the tension reaches the pale band, then let the ratchet hold.",19)
	gauge = ProgressBar.new()
	gauge.custom_minimum_size.y = 23
	gauge.show_percentage = false
	gauge.max_value = 1.0
	rows.add_child(gauge)
	display = _text("",21,BRASS)
	detail = _text("Three catches lift the gate clear.",17,MINT)
	pulls = 0
	swing = 0.0
	tuning = true
	_button("Pull the handle",_pull)
	_button("Ask Mara to guide your hands",_guide)

func _pull() -> void:
	if gauge.value < 0.60:
		detail.text = "The cable is still slack. Listen for Mara."
		Run.sfx("click")
		return
	_notch()

func _guide() -> void:
	detail.text = "Mara puts her hands over yours. Together you wait for the weight of the gate."
	tuning = false
	var handle := Run.panel_id
	var occasion: Control = rows
	await get_tree().create_timer(1.1).timeout
	if not is_instance_valid(occasion) or rows != occasion or Run.mode != "panel" or Run.panel_id != handle: return
	if tuning: return
	tuning = true
	_notch()

func _notch() -> void:
	pulls += 1
	swing = -1.0
	Run.sfx("door")
	detail.text = "The pawl catches. Mara shifts her grip.  %d / 3" % pulls
	if pulls >= 3: Run.finish_panel("winch")

func _departure() -> void:
	_heading("NORTH STAIR", "Mara waits at the handle.")
	_text("You can get her out while the gate is open. Ivo is still holding the gear below. The gate will close behind you.",21)
	_button("Take Mara’s hand and leave together",Run.finish_panel.bind("exit"))
	_button("Turn back for Ivo",Run.leave_panel)

func _process(delta: float) -> void:
	if Run.mode != "panel": return
	if timer_tag:
		timer_tag.text = "GROUT SETS IN   %02d:%02d" % [int(Run.remaining)/60,int(Run.remaining)%60]
	if tuning and is_instance_valid(gauge):
		swing += delta * 2.1
		gauge.value = (1.0 - cos(swing))*0.5
		display.text = "MARA   “Now. Pull!”" if gauge.value >= 0.60 else "MARA   “Hold…”"

func _input(event: InputEvent) -> void:
	if Run.mode == "panel" and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		Run.leave_panel()
