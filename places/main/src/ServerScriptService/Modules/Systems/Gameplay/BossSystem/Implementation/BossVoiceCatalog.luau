--!strict

const BossTypes = require("../SystemPackage/BossTypes")

-- Laughs and yells are words, because a boss has something to say and never just roars.
-- One voice for each map's boss, by map id.
local VOICES: { [string]: BossTypes.Voice? } = {
	-- The grump.
	StorybookForest = {
		Speaker = { VoiceId = "1", Pitch = -6, Bass = 5, Room = 1.6 },
		Laugh = "Hmph! Hmph hmph hmph.",
		Yell = "But I was naaaapping!",
		Opening = "WHO woke me up? Get off my lawn, sprinkles!",
		Taunts = {
			"In MY day, cones were uphill both ways!",
			"You kids are on my last scoop!",
			"I just mopped this moat!",
			"I was MINT to be alone!",
			"I'm not cold. I'm just fed up.",
			"Turn that music down!",
			"That Golden Scoop is older than you!",
		},
		Attacks = {
			Spray = { "Now look! My beard is falling off!", "Icicles! And they're ALL yours!" },
			Slam = { "Quit stomping! That's MY job!", "Down in front!" },
			Cones = { "Take my chips and GO HOME!", "Heads up! Or don't. See if I care!" },
		},
		Hurts = {
			"Hey! That was my good chocolate chip!",
			"Now you've done it. I'm grumpier!",
			"I'm too old to melt!",
		},
		Defeat = "Fine! I needed a nap anyway...",
	},
	-- The showman.
	SunnyPier = {
		Speaker = { VoiceId = "7", Pitch = -4, Bass = 3, Room = 1.2 },
		Laugh = "Yar, har har har!",
		Yell = "Man overbooooard!",
		Opening = "Ahoy, sprinkles! Prepare to be brain-frozen!",
		Taunts = {
			"Shiver me toppings!",
			"I'll make ye walk the wafer!",
			"X marks the scoop!",
			"Seven seas? I be wantin' seven scoops!",
			"Yo ho ho and a bottle of fudge!",
			"Smile, crew! They came to see ME!",
			"Keep yer paws off me golden booty!",
		},
		Attacks = {
			Cones = { "Fire the GUM-nons!", "Gumballs away!" },
			Spray = { "Watch this one, crew! No hands!", "Scoops for everybody!" },
			Beam = { "Feel the FREEZE, landlubbers!", "Chill out! That be an order!" },
		},
		Hurts = {
			"Me hat! That was vintage vanilla!",
			"Ye've cracked me hull!",
			"I be takin' on milk!",
		},
		Defeat = "Tell the crew... I went down with the dip...",
	},
	-- The cold genius.
	SanFrancisco = {
		Speaker = { VoiceId = "1", Pitch = -2, Bass = 1, Room = 2.2 },
		Laugh = "Heh. Heh. Heh.",
		Yell = "This was not in the plaaaan!",
		Opening = "Ah, guests. I planned for you three flavors ago.",
		Taunts = {
			"I have read how this ends.",
			"You eat it straight from the tub. I can tell.",
			"It is all going according to flan.",
			"Do try to lose with some taste.",
			"One leg over the other. So must you be. Over.",
			"How very one flavor of you.",
			"A heist? In MY castle? Adorable.",
		},
		Attacks = {
			Stripes = { "Chocolate. Vanilla. Strawberry. Checkmate.", "Choose a flavor. Wrong." },
			Beam = { "Let me highlight your mistake.", "Do hold still. It is neater." },
			Cones = { "I only use a very small spoon.", "You will want to move. Too late." },
		},
		Hurts = {
			"Impossible. I accounted for rockets.",
			"This is a very expensive suit!",
			"That was not in the recipe!",
		},
		Defeat = "Well played. Revenge is best served... cold...",
	},
	-- The gym bro.
	MountKaboom = {
		Speaker = { VoiceId = "5", Pitch = -5, Bass = 6, Room = 0.9 },
		Laugh = "Woo! Let's GO, bro!",
		Yell = "Skipping leg daaaay!",
		Opening = "You just walked into MY gym, bro!",
		Taunts = {
			"Forty grams of protein in this ice cream, bro!",
			"No WHEY you're beating me!",
			"Do you even scoop, bro?",
			"I never skip cone day!",
			"I'm not melting. I'm SHREDDED!",
			"Hang on. Gotta flex. Okay, we're good!",
			"I bench the Golden Scoop, bro!",
		},
		Attacks = {
			Cones = { "Spot me, bro! Weights coming down!", "Catch these GAINS!" },
			Slam = { "LEG DAY!", "One more rep!" },
			Spray = { "Hair flip! Feel the BURN!", "Free samples, bro! They're HOT!" },
		},
		Hurts = {
			"Bro! Not the hair!",
			"That's just my warm-up sweat, bro!",
			"My gains! They're MELTING!",
		},
		Defeat = "Tell my protein shake... I loved her...",
	},
	-- The mope.
	StarfallSteps = {
		Speaker = { VoiceId = "3", Pitch = 2, Bass = -2, Room = 2.8 },
		Laugh = "Boo hoo hoo hoo...",
		Yell = "I knew this would haaaappen!",
		Opening = "Oh. It's you. Nobody ever brings sprinkles.",
		Taunts = {
			"Go ahead. Melt me. Everyone does.",
			"Blue is a flavor. And a feeling.",
			"I had a cherry once. It rolled away.",
			"My cup is always half melted.",
			"Don't mind me. I'm just berry sad.",
			"The stars are nice. They're leaving too.",
			"The Golden Scoop is all I have left.",
		},
		Attacks = {
			Spray = { "Don't look at me. I'm leaking.", "Watch out for the puddles. Sniff." },
			Beam = { "My cloud wants to meet you.", "It only rains on people I know." },
			Slam = { "Sorry about the floor.", "Everything cracks in the end." },
		},
		Hurts = {
			"Ow. I was expecting that.",
			"It always ends in a puddle.",
			"First rain. Now rockets.",
		},
		Defeat = "Finally. A nice lie down...",
	},
	-- The tyrant.
	SundaeSummit = {
		Speaker = { VoiceId = "3", Pitch = -8, Bass = 7, Room = 3 },
		Laugh = "Mwah ha ha ha ha!",
		Yell = "Put me dowwwwn!",
		Opening = "Kneel, toppings! You face the WHOLE sundae!",
		Taunts = {
			"I am the cherry on top. You are the napkin.",
			"Every day is Sundae when you are king!",
			"The Golden Scoop is MINE!",
			"I have met scarier toothpicks.",
			"Bow down! Careful, the floor is sticky.",
			"Somebody hold my cape!",
		},
		Attacks = {
			Spray = { "Behold! My royal SPRINKLES!", "Do NOT touch the hair!" },
			Cones = { "Off with their CHERRIES!", "A gift from your king!" },
			Beam = { "Bask in my glow, peasants!", "Behold! ME!" },
			Slam = { "Dance on my royal floor!", "The kingdom trembles!" },
		},
		Hurts = {
			"You DARE dent the crown?",
			"Guards! Guards? Where are my guards?",
			"A king does not melt! He... drips!",
		},
		Defeat = "My kingdom... for a freezer...",
	},
}

local Module = {}

--[[
	Returns what the boss of a map says. Maps without their own share one.
]]
function Module.get(mapId: unknown): BossTypes.Voice
	local voice = if typeof(mapId) == "string" then VOICES[mapId] else nil
	return voice or VOICES.SundaeSummit :: BossTypes.Voice
end

return Module
