--!strict

const BossTypes = require("../SystemPackage/BossTypes")

-- One voice for each map's boss, by map id.
local VOICES: { [string]: BossTypes.Voice? } = {
	-- The grump.
	StorybookForest = {
		Opening = "WHO woke me up? Get off my lawn, sprinkles!",
		Taunts = {
			"In MY day, cones were uphill both ways!",
			"You kids are on my last scoop!",
			"I just mopped this moat!",
			"I was MINT to be alone!",
			"I'm not cold. I'm just fed up.",
			"Turn that music down!",
		},
		Attacks = {
			Cones = { "Take your cones and GO HOME!", "Heads up! Or don't. See if I care!" },
			Slam = { "Quit stomping! That's MY job!", "Down in front!" },
			Beam = { "Hold still! I'm being MINT to you!", "Get out of my light!" },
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
		Opening = "Ahoy, sprinkles! Prepare to be brain-frozen!",
		Taunts = {
			"Shiver me toppings!",
			"I'll make ye walk the wafer!",
			"X marks the scoop!",
			"Seven seas? I be wantin' seven scoops!",
			"Yo ho ho and a bottle of fudge!",
			"Smile, crew! They came to see ME!",
		},
		Attacks = {
			Cones = { "Fire the CONE-nons!", "Cones away!" },
			Slam = { "All hands on DESSERT!", "Mind the splash, matey!" },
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
		Opening = "Ah, guests. I planned for you three flavors ago.",
		Taunts = {
			"Chocolate. Vanilla. Strawberry. Checkmate.",
			"You eat it straight from the tub. I can tell.",
			"It is all going according to flan.",
			"Do try to lose with some taste.",
			"I only use a very small spoon.",
			"How very one flavor of you.",
		},
		Attacks = {
			Cones = { "Something from the top shelf.", "You will want to move. Too late." },
			Slam = { "Allow me to break the ice.", "Watch your step. I did." },
			Beam = { "Let me highlight your mistake.", "Do hold still. It is neater." },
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
		Opening = "You just walked into MY gym, bro!",
		Taunts = {
			"Forty grams of protein in this ice cream, bro!",
			"No WHEY you're beating me!",
			"Do you even scoop, bro?",
			"I never skip cone day!",
			"I'm not melting. I'm SHREDDED!",
			"Hang on. Gotta flex. Okay, we're good!",
		},
		Attacks = {
			Cones = { "Spot me, bro! Cones coming down!", "Catch these GAINS!" },
			Slam = { "LEG DAY!", "One more rep!" },
			Beam = { "Feel the BURN!", "That's called CARDIO, bro!" },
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
		Opening = "Oh. It's you. Nobody ever brings sprinkles.",
		Taunts = {
			"Go ahead. Melt me. Everyone does.",
			"Blue is a flavor. And a feeling.",
			"I had a cherry once. It rolled away.",
			"My cup is always half melted.",
			"Don't mind me. I'm just berry sad.",
			"The stars are nice. They're leaving too.",
		},
		Attacks = {
			Cones = { "Even my cones fall down. Typical.", "Watch out. Or don't. Sigh." },
			Slam = { "Sorry about the floor.", "Everything cracks in the end." },
			Beam = { "This is the brightest I've ever been.", "It won't last. Nothing does." },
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
			Cones = { "Off with their CONES!", "A gift from your king!" },
			Slam = { "Dance on my royal floor!", "The kingdom trembles!" },
			Beam = { "Bask in my glow, peasants!", "Behold! ME!" },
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
