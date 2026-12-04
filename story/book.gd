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
			["Radio", "This is Orrel Municipal Service. The north ferry is picking up from the furniture depot. Use the lower streets."],
			["Radio", "Tell the attendant how many people are in your party. Keep the loading ramp clear."],
			["Passage", "Two knocks reach you from behind. After a moment, a third."],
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
			["Ivo", "I was trying to get you through. The bike was there for morale."],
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
			["Ivo", "My delivery bag has two biscuits in it. I can put them in the middle."],
			["Mara", "How many people were expecting biscuits?"],
			["Ivo", "One. But I made excellent time."],
			["Mara", "Leave the big piece. The one who found it gets the big piece."],
		],
	},
	{
		"ch": 3, "id": "home",
		"objective": "Make yourself at home. There’s a game on the table, a spare tin for Ivo and a place beside Mara.",
		"prompt": "Take the first watch",
		"intro": [
			["Mara", "There's room on the bench. Or sit with him, if you've got the patience for that game of his."],
			["Ivo", "One of us has to teach the rules properly. You can wander. We'll be here."],
		],
		"lines": [],
	},
	{
		"ch": 4, "id": "switch",
		"objective": "Investigate the noise at the maintenance entrance.",
		"prompt": "Try the maintenance light switch",
		"intro": [
			["Passage", "Two knocks come from the maintenance corridor. You wait for the third. It comes from much closer."],
		],
		"lines": [
			["Mara", "It did that while you were sitting with us. I thought it was the water main cooling down."],
			["Ivo", "My ball was under the table. It's at the door now."],
			["Mara", "The spare cell is by the fuse box. Take it with you in case the lamp goes."],
		],
	},
	{
		"ch": 4, "id": "fuse", "effect": "cell",
		"objective": "Find the spare flashlight cell by the fuse box.",
		"prompt": "Pick up the spare cell",
		"lines": [
			["Passage", "The fuse cover is warm. Three fresh marks cut through the paint on the inside of the door."],
			["Ivo", "Is that you at the door? I can't see your face from here."],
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
			["Ivo", "You were gone about fourteen seconds. I counted. I keep thinking I've left a whole evening out."],
			["Ivo", "Can I stand where you're standing for a bit? The light reaches the floor there."],
			["Mara", "We can pull the table closer to the lamp. Give me that end."],
		],
	},
	{
		"ch": 5, "id": "locker", "effect": "arm",
		"objective": "Open the equipment locker before the people upstairs come down.",
		"prompt": "Take the pistol, cartridges and dressing",
		"intro": [
			["Street", "Voices at the north entrance. One says, 'There's a light.' Another comes down a step."],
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
			["Handset", "Depot command. Families are reaching the ferry under the cordon. Close the pedestrian cuts before the next crossing."],
			["Intruder", "There are people using this one."],
			["Handset", "Then bring them up. The route closes either way."],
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
			["Ivo", "Present. Just give me a second with my shoe."],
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
			["Ivo", "Mara? The timber's moved. I'm still here."],
		],
	},
	{
		"ch": 7, "id": "mara",
		"objective": "Meet Mara at the north landing.",
		"prompt": "Ask Mara where Ivo is",
		"lines": [
			["Mara", "He's still holding the gate gear. If he lets go now, it'll drop. I can keep this handle down while you wedge the timber."],
			["Mara", "My hand is going numb. I can hold for one trip back. Take the light and wedge his timber. I'll stay with the handle."],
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
			["Mara", "She's in a town upriver now. I catch myself saving that story for when I see her. As if she wasn't there."],
		],
	},
	{
		"id": "board_done",
		"objective": "Play a round of noughts and crosses with Ivo.",
		"prompt": "Play noughts and crosses",
		"lines": [
			["Ivo", "I had a piece of cardboard like this on my delivery route. One game per customer. Good for tips. Terrible for delivery times."],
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
	["Ivo", "Can you hold the beam here? I need to see which way to take my hand out."],
	["Ivo", "There. I can let go now. Go ahead of me. I'll keep one hand on the back of your coat."],
]

const ENDING_LINES: Dictionary = {
	"together": [
		["Street", "At the mouth of the stairs, the wind smells of the river. Three people stop under a strip of unlit shop signs."],
		["Mara", "Which way did the ferry say?"],
		["Ivo", "River on your left. Three of us. I'll remember the number if you remember the street."],
		["Street", "He leans on you for the first step and on Mara for the next."],
	],
	"apart": [
		["Street", "Wind lifts the dust out of the north stair. Mara holds your sleeve until the gate settles."],
		["Mara", "Furniture depot. They asked how many to put down."],
		["Street", "She listens for the three knocks. Somewhere down the block a loose sign strikes a window twice."],
		["Mara", "Come on. I know the way."],
	],
}
