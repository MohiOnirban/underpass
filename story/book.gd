extends RefCounted

const BEATS: Array = [
	{
		"ch": 1, "id": "hatch",
		"objective": "Take the south stairs. Crouch under the bent frame and close the hatch.",
		"prompt": "Pull the street hatch shut",
		"lines": [
			["Street", "A beam slides down the steps. You hear one runner go past, then the heavier pair following. The beam stops on the last wet footprint."],
			["Passage", "The hatch catches on a strip of somebody's coat. You pull it free before the latch drops."],
		],
	},
	{
		"ch": 1, "id": "lamp_on",
		"objective": "Switch on your flashlight [F].",
		"prompt": "Switch on the flashlight [F]",
		"lines": [
			["Passage", "Under the dust, a painted running figure points north. Somebody has drawn a little umbrella over his head."],
		],
	},
	{
		"ch": 1, "id": "radio",
		"objective": "Check the radio in the passage.",
		"prompt": "Turn the radio dial",
		"lines": [
			["Radio", "North ferry evacuation. State the number of people travelling in your party."],
			["Radio", "This is Orrel Municipal Service. Pickup at the furniture depot. Take the lower streets and keep the loading ramp clear."],
			["Passage", "Three knocks reach you from behind. A pause. Then three more.", "three_knocks"],
		],
	},
	{
		"ch": 2, "id": "mara",
		"objective": "Two people have come down the steps. Make room for them.",
		"prompt": "Hear the woman out",
		"lines": [
			["Mara", "I'm going to put this wrench down. It's the only heavy thing I've got."],
			["Mara", "My name's Mara. I used to read the water meters along this street."],
			["Mara", "Can we stand here a minute? The kid with me came down on a bad ankle."],
		],
	},
	{
		"ch": 2, "id": "ivo",
		"objective": "Hear the courier’s side of the story.",
		"prompt": "Speak to the courier",
		"lines": [
			["Ivo", "It's a twenty-three-year-old ankle and it turned all by itself, thanks."],
			["Mara", "He was trying to get his bike through a bus shelter."],
			["Ivo", "I was holding the broken frame up so she could get through. That's where I caught my foot. The bike was there for morale."],
			["Ivo", "There's a shop upstairs where I used to wait out the rain. I knocked today and the shopkeeper told me to go. Took me a second to see the men behind him."],
			["Mara", "Then let's eat where he can't see us."],
		],
	},
	{
		"ch": 2, "id": "pantry", "effect": "food",
		"objective": "Find something to eat on the supply shelf.",
		"prompt": "Take the food tins",
		"lines": [
			["Passage", "Two tins of pears. Someone rubbed the shelf clean around them. You leave the spoon where you found it."],
		],
	},
	{
		"ch": 2, "id": "table", "effect": "share",
		"objective": "Open one of the tins at the table.",
		"prompt": "Share a tin of pears",
		"lines": [
			["Ivo", "Here by the light.", "ivo_call"],
			["Passage", "Ivo pats the space beside the lamp. He breaks his two biscuits over the open tin lid, makes three piles and nudges one toward each of you."],
			["Ivo", "Congratulations. We're officially a restaurant."],
			["Mara", "Leave the big piece. The one who found it gets the big piece."],
		],
	},
	{
		"ch": 3, "id": "home",
		"objective": "Make yourself at home. There’s a game on the table, a spare tin for Ivo and a place beside Mara.",
		"prompt": "Take the first watch",
		"intro": [
			["Mara", "The ferry's still taking people. We should go while there's a way through."],
			["Ivo", "Can we sit a little longer? This is the first place today I've had my shoe off without wishing it was back on."],
			["Mara", "Here. Put your foot up. The lace is cutting across the swelling."],
			["Ivo", "I'll listen for the next ferry notice. You can stop checking your watch for a minute."],
			["Mara", "There's room on the bench. Or sit with him, if you've got the patience for his game."],
		],
		"lines": [],
	},
	{
		"ch": 4, "id": "switch",
		"objective": "Investigate the noise at the maintenance entrance.",
		"prompt": "Try the maintenance light switch",
		"intro": [
			["Passage", "Three knocks come from the maintenance corridor. The last is closer than the first two.", "three_knocks"],
		],
		"lines": [
			["Mara", "Same knock you made at the hatch, Ivo. I thought it was the water main cooling down."],
			["Ivo", "I'm right here. My ball was under the table. It's at the door now."],
			["Mara", "The spare cell is by the fuse box. Keep the beam ahead of you."],
		],
	},
	{
		"ch": 4, "id": "fuse", "effect": "cell",
		"objective": "Find the spare flashlight cell by the fuse box.",
		"prompt": "Pick up the spare cell",
		"lines": [
			["Collection register", "PASSAGE 14. Temporary holding. Eight received. Eight collected. Room empty."],
			["Mara", "I used to sign those sheets at work. They moved the dead here to wait for the collection lorry. 'Room empty' means they took the last of them away."],
			["Ivo", "There was something bent over the bodies by the shop. I thought it would stay with them."],
			["Passage", "Three fresh gouges cut through the paint on the inside of the door. They are wider than your hand."],
		],
	},
	{
		"ch": 4, "id": "repel",
		"objective": "Hold your flashlight on the figure in the corridor. Replace the cell [R] if needed.",
		"prompt": "Hold the flashlight beam on the figure",
		"lines": [
			["Passage", "In the beam, the figure folds into the corner behind the pipe. The pipe is as narrow as your wrist."],
		],
	},
	{
		"ch": 4, "id": "ivo",
		"objective": "Return to Ivo in the living area.",
		"prompt": "Check on Ivo",
		"lines": [
			["Ivo", "It said 'by the light.' I only said that once, at supper."],
			["Ivo", "Can I stand where you're standing for a bit? The light reaches the floor there."],
			["Mara", "It backed away when you held the beam steady. We'll pull the table closer to the lamp. Give me that end."],
		],
	},
	{
		"ch": 5, "id": "locker", "effect": "arm",
		"objective": "Open the equipment locker before the people upstairs come down.",
		"prompt": "Take the pistol, cartridges and dressing",
		"intro": [
			["Street", "Voices at the north entrance. One says, 'There's a light.' Another comes down a step."],
			["Mara", "Three civilians down here. One of us can't make the steps on his own."],
		],
		"lines": [
			["Mara", "Ivo. Leave the tin on the table. Put it down slowly."],
			["Ivo", "It's the shop men. That one calls everybody 'friend'."],
			["Mara", "Come round this side. Stay below the top of the crates."],
		],
	},
	{
		"ch": 5, "id": "cover",
		"objective": "Get behind the shelter's cover and crouch [C or Ctrl].",
		"prompt": "Signal Mara and Ivo to stay down",
		"lines": [
			["Handset", "North detail. Seal the underground cuts to contain the things following the dead. No civilians through the cordon to the ferry."],
			["Intruder", "Passage 14. The sheet says empty. I've got three people down here."],
			["Handset", "That count was taken when collection cleared the room. Bring them up if they'll come. Seal Passage 14 either way."],
			["Intruder", "Friend. We can see where your light is. Come up the stairs."],
			["Ivo", "He's coming down anyway."],
		],
	},
	{
		"ch": 5, "id": "defend",
		"objective": "Defend the shelter [left mouse button]. Use a dressing [H] if injured.",
		"prompt": "Defend the shelter",
		"lines": [
			["Passage", "The north stair goes quiet. Farther above, a motor starts. Something heavy scrapes across the paving."],
		],
	},
	{
		"ch": 5, "id": "mara",
		"objective": "Find Mara and see who can still walk.",
		"prompt": "Check on Mara",
		"lines": [
			["Mara", "Present. Ivo?"],
			["Ivo", "Present. Give me a second. I can't get my heel down in this shoe."],
			["Mara", "I can smell wet cement. They used to seal old flood gates with quick-setting grout. If they're doing the same upstairs, the north gate is our last way out."],
			["Ivo", "Okay. Where do you want me?"],
		],
	},
	{
		"ch": 6, "id": "brace",
		"objective": "Use the brace in maintenance to support the gate mechanism before the seal hardens.",
		"prompt": "Prop the gate mechanism",
		"intro": [
			["Mara", "We have until that grey seam sets. Brace the lifting gear first. I'll meet you at the street crank."],
		],
		"lines": [
			["Ivo", "I've got this end. The timber keeps slipping, but I can hold it while you get the lights back."],
		],
	},
	{
		"ch": 6, "id": "fuse", "effect": "stabilize",
		"objective": "Restore the work light at the fuse box. Use your flashlight in the corridor.",
		"prompt": "Restore the maintenance work light",
		"lines": [
			["Ivo", "That's better. I could see the shadow of my own hand, but I couldn't tell whether it was mine."],
		],
	},
	{
		"ch": 6, "id": "winch",
		"objective": "Go to the north landing and lift the gate before the grout hardens.",
		"prompt": "Crank the north gate open",
		"lines": [
			["Mara", "Pull again. Yes. That's street air coming through."],
			["Ivo", "Mara? The timber's moved onto my boot. My bad ankle's caught. I'm still holding the gear."],
		],
	},
	{
		"ch": 7, "id": "mara",
		"objective": "Meet Mara at the north landing.",
		"prompt": "Ask Mara where Ivo is",
		"lines": [
			["Mara", "He's still holding the gate gear. If he lets go now, it'll drop. I can keep this handle down while you wedge the timber."],
			["Mara", "My hand's going numb. I can hold for one trip back. Take your lamp. Look for his red hat beside the brace. Get him in the beam before you go for the timber."],
			["Ivo", "If her hand goes, get her out. Promise me that much."],
			["Mara", "Or take me up now. Once we're through, the gate will settle. We can't come down again."],
		],
	},
	{
		"ch": 7, "id": "exit",
		"objective": "Return to the maintenance brace for Ivo or leave through the north exit with Mara.",
		"prompt": "Leave the underpass",
		"lines": [],
	},
]

const HOME_ACTIVITIES: Array = [
	{
		"id": "crates", "effect": "prepare",
		"objective": "Arrange the supply crates and clear the path through the shelter.",
		"prompt": "Stack the supply crates",
		"intro": [
			["Mara", "If you're staying till daylight, help me get things where we can find them with our eyes shut."],
		],
		"lines": [
			["Mara", "Food on top. The long timber can stay across the back. It's straight enough to prop a door."],
			["Ivo", "Look at that. We have shelves and a rule about shoes. We've been a house for six minutes."],
		],
	},
	{
		"id": "bench", "effect": "rest",
		"objective": "Sit with Mara while the light is still good.",
		"prompt": "Take a seat on the bench",
		"lines": [
			["Passage", "For a while there's just the warm lamp and Ivo folding a tin lid flat."],
			["Mara", "I used to take my daughter down here on Sundays. There was a puddle that looked about an inch deep. It went right over both her boots."],
			["Mara", "She made me go in too. Walked home in our socks with the boots in a shopping bag."],
			["Mara", "Last I heard she was upriver. The last thing I said was that the kettle she took was too small. We'd been arguing about it since she put it in the bag."],
			["Mara", "I keep practising how to ask her if it boils all right. I ought to ask how she is first."],
		],
	},
	{
		"id": "board_done",
		"objective": "Play a round of noughts and crosses with Ivo.",
		"prompt": "Play noughts and crosses",
		"lines": [
			["Ivo", "My brother always said I cheated at this. I'd show him where to put his washer, he'd win, and he'd still tell me I'd cheated."],
			["Ivo", "Leave it set up. I want a rematch after breakfast."],
		],
	},
	{
		"id": "pass_return",
		"objective": "Kick the old football toward Ivo and let him return it.",
		"prompt": "Kick the football toward Ivo",
		"lines": [
			["Ivo", "Sorry. It takes a surprising amount of skill to pass a square ball."],
			["Mara", "He says, standing on it."],
			["Ivo", "That's my ankle treatment. You wouldn't understand."],
		],
	},
	{
		"id": "mara",
		"objective": "Speak to Mara when you're ready to take the first watch.",
		"prompt": "Offer to take the first watch",
		"lines": [
			["Mara", "I can hear him smiling when he talks now. Couldn't on the stairs."],
			["Mara", "Put a third cup by the kettle before you turn in. That one on the floor is yours."],
		],
	},
]

const OPTIONALS: Dictionary = {
	"ivo": [
		{
			"from": 3, "to": 3, "prompt": "Offer Ivo the other tin", "effect": "gift",
			"lines": [
				["Ivo", "You noticed I put mine back. I used to do that when my little brother was home."],
				["Ivo", "All right. I'll eat it now. You can have the juice if you stay with me."],
			],
		},
	],
	"locker": [
		{
			"from": 3, "to": 3, "prompt": "Check the locker shelf for a spare cell", "effect": "spare",
			"lines": [
				["Ivo", "It was in with the blankets. Mara says anything clean enough to sleep under goes back on top."],
			],
		},
	],
	"radio": [
		{
			"from": 3, "to": 3, "prompt": "Listen for the ferry broadcast again",
			"lines": [
				["Radio", "Furniture depot pickup. Keep the river on your left. If you're bringing a bicycle, walk it onto the ramp."],
				["Ivo", "Hear that? An official city policy on my bike. Should've kept it."],
			],
		},
	],
	"table": [
		{
			"from": 3, "to": 3, "prompt": "Check the cups on the table",
			"lines": [
				["Ivo", "The cup with the number nine came from my old school. I thought the number meant there were eight better cups."],
				["Mara", "Didn't your school number the rooms?"],
				["Ivo", "Oh. It could've said six, come to think of it."],
			],
		},
	],
	"pantry": [
		{
			"from": 3, "to": 3, "prompt": "Look at the old pantry label",
			"lines": [
				["Passage", "Under the tape on the shelf, in pencil, somebody wrote FOR THE WALK HOME."],
			],
		},
	],
	"bench": [
		{
			"from": 4, "to": 4, "prompt": "Check the bench beside the lamp",
			"lines": [
				["Passage", "Mara's blanket is still warm. Thrown over the back of the bench, it makes the same shape as a person waiting for a bus."],
			],
		},
	],
}

const RESCUE_LINES: Array = [
	["Ivo", "Can you bring the light down to my boot? If the wood holds there, I can pull my foot sideways."],
	["Ivo", "There. I can let go now. Go ahead of me. I'll keep one hand on the back of your coat."],
]

const ENDING_LINES: Dictionary = {
	"together": [
		["Street", "Ivo leans on you for the first step and on Mara for the next. Under the dark shop signs, the wind smells of the river."],
		["Radio", "State the number of people travelling in your party."],
		["Mara", "Three."],
		["Ivo", "Apparently, none of us knows how to walk properly."],
	],
	"apart": [
		["Street", "Wind lifts the dust out of the north stair. Mara holds your sleeve until the gate settles."],
		["Radio", "State the number of people travelling in your party."],
		["Mara", "Thre—"],
		["Mara", "Two."],
		["Street", "Three faint knocks come from below. Mara keeps her hand on your sleeve and listens.", "three_knocks"],
		["Mara", "Furniture depot. River on our left."],
	],
}
