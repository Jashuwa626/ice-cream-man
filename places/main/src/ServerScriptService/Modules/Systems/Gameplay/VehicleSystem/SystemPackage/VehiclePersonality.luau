--!strict

export type Lines = {
	Wake: { string }, -- when the engine starts
	Greet: { string }, -- to somebody who walks up in the hub
	Knockout: { string },
	Hurt: { string },
	Chatter: { string }?, -- out of nowhere, for the ones who never stop talking
}

export type Personality = {
	SnoreSeconds: number, -- from one snore to the next
	SnoreSpeed: number, -- higher sounds smaller
	ZColor: Color3,
	BlinkSeconds: number,
	TalkShare: number, -- how often it comments on what happens
	SleepsWithOneEye: boolean?,
	Lines: Lines,
}

-- Each one is built on a stereotype about the vehicle and the people who drive it,
-- so everybody finds one that is them.
const PERSONALITIES: { [string]: Personality } = {
	-- The cheerful neighbor everybody knows.
	IceCreamVan = {
		SnoreSeconds = 2.8,
		SnoreSpeed = 0.5,
		ZColor = Color3.fromRGB(255, 226, 226),
		BlinkSeconds = 3.2,
		TalkShare = 0.4,
		Lines = {
			Wake = { "Good morning, neighbors!", "Ooh! Customers!" },
			Greet = { "Hi there, neighbor!", "One scoop or two?" },
			Knockout = { "Order up!", "Come again!" },
			Hurt = { "That's not nice!", "My sprinkles!" },
		},
	},
	-- A beach buggy with all the time in the world.
	ScoopBuggy = {
		SnoreSeconds = 3.6,
		SnoreSpeed = 0.62,
		ZColor = Color3.fromRGB(170, 230, 250),
		BlinkSeconds = 4.6,
		TalkShare = 0.35,
		Lines = {
			Wake = { "Whoa... surf's up?", "Five more minutes, dude." },
			Greet = { "Roads are optional, dude.", "No rush. Beach time." },
			Knockout = { "Wipeout!", "Gnarly, dude." },
			Hurt = { "Not chill, dude.", "Bummer." },
		},
	},
	-- The big hauler who takes up three parking spots.
	BigDipper = {
		SnoreSeconds = 4.2,
		SnoreSpeed = 0.34,
		ZColor = Color3.fromRGB(236, 196, 150),
		BlinkSeconds = 5.4,
		TalkShare = 0.35,
		Lines = {
			Wake = { "Who took my coffee?", "Long haul. Let's go." },
			Greet = { "I need three parking spots.", "Bigger is better." },
			Knockout = { "Wide load, kid.", "Should've moved." },
			Hurt = { "Just a scratch.", "Felt a bug." },
		},
	},
	-- The officer who has never let anybody off with a warning.
	PoliceCar = {
		SnoreSeconds = 2.4,
		SnoreSpeed = 0.54,
		ZColor = Color3.fromRGB(176, 204, 255),
		BlinkSeconds = 4.2,
		TalkShare = 0.45,
		SleepsWithOneEye = true,
		Lines = {
			Wake = { "Who called for backup?", "I was resting my eyes." },
			Greet = { "License and sprinkles, please.", "Keep it under two scoops." },
			Knockout = { "Pull over!", "You're under a rest!" },
			Hurt = { "That's going in my report!", "Officer down a tire!" },
		},
	},
	-- The drill sergeant.
	SundaeTank = {
		SnoreSeconds = 2.2,
		SnoreSpeed = 0.42,
		ZColor = Color3.fromRGB(190, 230, 180),
		BlinkSeconds = 6.5,
		TalkShare = 0.45,
		Lines = {
			Wake = { "I was NOT sleeping!", "Rise and shine, scoops!" },
			Greet = { "Stand up straight, scoop!", "Drop and give me sprinkles!" },
			Knockout = { "Dismissed!", "Too slow, scoop!" },
			Hurt = { "Is that all you've got?", "Hold the line!" },
		},
	},
	-- The hero, who never quite goes off duty.
	FireTruck = {
		SnoreSeconds = 2.6,
		SnoreSpeed = 0.46,
		ZColor = Color3.fromRGB(180, 214, 255),
		BlinkSeconds = 2.6,
		TalkShare = 0.4,
		SleepsWithOneEye = true,
		Lines = {
			Wake = { "Where's the fire?!", "On my way!" },
			Greet = { "Stay safe out there!", "Checked your smoke alarm?" },
			Knockout = { "Stop, drop, and roll!", "All clear!" },
			Hurt = { "I've had worse!", "Still on duty!" },
		},
	},
	-- The sports car that checks its own reflection.
	LemonBolt = {
		SnoreSeconds = 1.7,
		SnoreSpeed = 0.7,
		ZColor = Color3.fromRGB(255, 236, 130),
		BlinkSeconds = 3.8,
		TalkShare = 0.5,
		Lines = {
			Wake = { "Did somebody film that?", "Try to keep up." },
			Greet = { "Look. Don't touch.", "Yes, it's fast." },
			Knockout = { "Zero to gone.", "Too easy." },
			Hurt = { "Not the paint!", "Do you know what I cost?" },
		},
	},
	-- Everything is the best or the worst thing that ever happened to her.
	BonbonDiva = {
		SnoreSeconds = 3,
		SnoreSpeed = 0.84,
		ZColor = Color3.fromRGB(255, 176, 214),
		BlinkSeconds = 1.9,
		TalkShare = 1,
		Lines = {
			Wake = { "My BEAUTY sleep!", "I woke up fabulous." },
			Greet = { "Finally. My audience.", "Is this my good side?" },
			Knockout = { "Oopsie, darling!", "You were in my light!" },
			Hurt = { "My PAINT! I'm RUINED!", "I can't even!", "Call my stylist!" },
			Chatter = {
				"This hill. My tires. WHY?",
				"Nobody look at me!",
				"Everybody look at me!",
				"The wind! My bow!",
				"I deserve a parade.",
			},
		},
	},
}

local Module = {}

function Module.get(vehicleId: unknown): Personality
	return PERSONALITIES[vehicleId :: any] or PERSONALITIES.IceCreamVan
end

return Module
