extends RefCounted
## Optional table conversation and a game played with the loose washers.

const MINT := Color("#a5d5bd")
const BRASS := Color("#edbb72")
const WASHERS := 9

const TOPICS := {
	"mara": [
		{
			"label": "Ask about the watch on her wrist",
			"opening": "Mara turns her wrist. The second hand doesn't move. “It's my daughter's. She lent it to me for a week about six years ago.”",
			"replies": [
				["“Did you ever give it back?”", "“I tried when she left. She said she'd need something to come and fetch.”", "Mara winds the crown a fraction. “Then I told her the kettle she'd packed was too small. That was the last thing we talked about.”"],
				["“What time did it stop?”", "“Twenty past four. I was at the corner thinking I could get bread before the shop closed.”", "She turns the face inward. “For weeks I'd check it when I was late. I still do, sometimes.”"],
			],
		},
		{
			"label": "Ask how she knows the lower streets",
			"opening": "“The depot bought our first bad sofa,” Mara says. “And when I worked the meter route, they let me take my lunch by the loading doors.”",
			"replies": [
				["“What are the doors like?”", "“The wide one's for deliveries. The small one sticks in rain. Knock and try it again. Someone always comes.”", "She turns her cup until the handle faces you. “At least, someone always did.”"],
				["“Did they really buy the sofa?”", "“They priced it at nothing. Then they charged me to carry it out, and I paid.”", "Mara smiles into her cup. “I'd have paid twice that. It was never going to fit through the front door.”"],
			],
		},
	],
	"ivo": [
		{
			"label": "Ask about his younger brother",
			"opening": "Ivo traces a small circle in the dust with a washer. “My brother's taller than me now. I still try to stand in front of him in photos.”",
			"replies": [
				["“Where is he these days?”", "“He sent me a picture of a burnt pancake from our aunt's when the trams stopped. Nothing since the lines went down.”", "Ivo turns the washer over. “I still have the picture. I wouldn't want him to think I was laughing at it.”"],
				["“Did he ride with you?”", "“He'd take the bell off my bike in the morning. When I got home, it would be on the table beside my plate.”", "Ivo taps the washer. “I'd ring it and he'd bring in his own plate and pretend he'd only just got hungry.”"],
			],
		},
		{
			"label": "Ask if he's ever taken the ferry",
			"opening": "“Once. You have to tell the attendant how many of you there are. I was the only passenger. I still said two.”",
			"replies": [
				["“Who was the other one?”", "“The bike. It was doing most of the work that week.”", "Ivo laughs. “The attendant wrote down two. He told me to make sure my mate kept off the seats.”"],
				["“What did you see from the water?”", "“People hanging shirts on their balconies. The ferry went slower along that part, so we got a good look.”", "Ivo looks toward the north stair. “I wonder if there's a way to get there before anyone goes in for the night.”"],
			],
		},
	],
}

static func populate(host: CanvasLayer, visitor: String) -> void:
	for topic: Dictionary in TOPICS.get(visitor, []):
		host._button(topic.label, _topic.bind(host, visitor, topic))
	if visitor == "ivo":
		host._button("Play Last Washer", _table.bind(host, WASHERS, "Ivo tips nine washers out of his pocket onto the table."))

static func _active(visitor: String) -> bool:
	return Run.mode == "panel" and Run.chapter == 3 and Run.panel_id == visitor

static func _clear(host: CanvasLayer) -> void:
	for row in host.rows.get_children():
		host.rows.remove_child(row)
		row.queue_free()

static func _back(host: CanvasLayer, visitor: String) -> Button:
	return host._button("Back to %s" % visitor.capitalize(), host._refresh)

static func _topic(host: CanvasLayer, visitor: String, topic: Dictionary) -> void:
	if not _active(visitor):
		return
	_clear(host)
	Run.sfx("select")
	host._heading("IN THE SHELTER", visitor.capitalize())
	host._text(topic.opening, 20)
	var first_reply: Button
	for reply: Array in topic.replies:
		var choice: Button = host._button(reply[0], _reply.bind(host, visitor, reply))
		if first_reply == null:
			first_reply = choice
	_back(host, visitor)
	first_reply.grab_focus()

static func _reply(host: CanvasLayer, visitor: String, exchange: Array) -> void:
	if not _active(visitor):
		return
	var conversation := "conversation_" + visitor
	if not Run.flags.get(conversation, false):
		Run.flags[conversation] = true
		Run.changed.emit()
	_clear(host)
	Run.sfx("voice")
	host._heading("IN THE SHELTER", visitor.capitalize())
	host._text(exchange[0], 17, MINT)
	host._text(exchange[1], 20)
	host._text(exchange[2], 20)
	_back(host, visitor).grab_focus()

static func _table(host: CanvasLayer, left: int, exchange: String) -> void:
	if not _active("ivo"):
		return
	_clear(host)
	host._heading("AT THE TABLE WITH IVO", "Last Washer")
	host._text("Take turns removing one or two washers. Whoever takes the last one washes the mugs.", 19)
	var pile := PackedStringArray()
	for index in range(WASHERS):
		pile.append("◉" if index < left else "·")
	host._text("  ".join(pile), 27, BRASS)
	host._text("%d left. %s" % [left, exchange], 17, MINT)
	if left == 0:
		host._button("Play again", _table.bind(host, WASHERS, "Ivo pushes the washers into the middle.")).grab_focus()
	else:
		host._button("Take one washer", _take.bind(host, left, 1)).grab_focus()
		if left >= 2:
			host._button("Take two washers", _take.bind(host, left, 2))
	_back(host, "ivo")

static func _take(host: CanvasLayer, left: int, amount: int) -> void:
	if not _active("ivo") or amount < 1 or amount > 2 or amount > left:
		return
	Run.sfx("board")
	left -= amount
	if left == 0:
		_finish(host, "You take the last one. Ivo slides your mug closer. “I'll dry.”")
		return
	# Ivo generally takes pairs. With two left he tries to leave the last one to you.
	var reply := 2 if left > 2 and left % 2 == 0 else 1
	left -= reply
	if left == 0:
		_finish(host, "Ivo takes the last one. “Take that look off your face and give me your mug.”")
		return
	var selected := "one washer" if reply == 1 else "two washers"
	_table(host, left, "Ivo takes %s. Your turn." % selected)

static func _finish(host: CanvasLayer, exchange: String) -> void:
	if not Run.flags.get("board_done", false):
		Run.flags.board_done = true
		Run.interaction.emit("board_done")
		Run.changed.emit()
	_table(host, 0, exchange)
