--!strict

export type SoundEntry = {
	Id: string,
	Volume: number,
	LowestSpeed: number, -- playback speed is picked at random in this range
	HighestSpeed: number,
	-- Plays only this slice of the file, in seconds.
	Region: NumberRange?,
	RollOffMinDistance: number?, -- as loud as it gets within this many studs
	RollOffMaxDistance: number?,
}

-- Pets are quiet and only carry a few steps, as if talking to themselves.
local function pet(
	id: number,
	volume: number,
	lowestSpeed: number,
	highestSpeed: number,
	region: NumberRange?
): SoundEntry
	return {
		Id = "rbxassetid://" .. id,
		Volume = volume,
		LowestSpeed = lowestSpeed,
		HighestSpeed = highestSpeed,
		Region = region,
		RollOffMaxDistance = 45,
	}
end

-- Every id is a Roblox upload or from its licensed Pro Sound Effects library.
const SOUNDS = {
	Step = {
		Id = "rbxassetid://9113536416",
		Volume = 0.16,
		LowestSpeed = 1.5,
		HighestSpeed = 2.1,
		Region = NumberRange.new(1, 1.28),
		RollOffMaxDistance = 70,
	},
	Jump = {
		Id = "rbxassetid://12222124",
		Volume = 0.4,
		LowestSpeed = 1.2,
		HighestSpeed = 1.5,
		RollOffMaxDistance = 110,
	},
	Land = {
		Id = "rbxassetid://9117183955",
		Volume = 0.5,
		LowestSpeed = 0.7,
		HighestSpeed = 0.9,
		RollOffMaxDistance = 100,
	},
	Mushroom = {
		Id = "rbxassetid://12222124",
		Volume = 0.8,
		LowestSpeed = 0.7,
		HighestSpeed = 0.85,
	},
	Pop = { Id = "rbxassetid://9117848644", Volume = 0.8, LowestSpeed = 0.9, HighestSpeed = 1.2 },
	Squeak = {
		Id = "rbxassetid://9125994773",
		Volume = 0.8,
		LowestSpeed = 0.85,
		HighestSpeed = 1.15,
	},
	Squish = {
		Id = "rbxassetid://9125994773",
		Volume = 1.2,
		LowestSpeed = 0.5,
		HighestSpeed = 0.6,
		RollOffMaxDistance = 450,
	},
	Bonk = { Id = "rbxassetid://9125994313", Volume = 1, LowestSpeed = 0.6, HighestSpeed = 0.75 },
	Launch = {
		Id = "rbxassetid://9119197913",
		Volume = 0.8,
		LowestSpeed = 1,
		HighestSpeed = 1.1,
		RollOffMaxDistance = 800,
	},
	Twinkle = {
		Id = "rbxasset://sounds/electronicpingshort.wav",
		Volume = 0.6,
		LowestSpeed = 2.4,
		HighestSpeed = 2.6,
		RollOffMaxDistance = 2000,
	},
	Honk = {
		Id = "rbxassetid://9119663310",
		Volume = 0.8,
		LowestSpeed = 1.45,
		HighestSpeed = 1.6,
		RollOffMaxDistance = 500,
	},
	Zap = { Id = "rbxassetid://12222106", Volume = 0.8, LowestSpeed = 1.5, HighestSpeed = 1.8 },
	Dizzy = { Id = "rbxassetid://9119197913", Volume = 0.7, LowestSpeed = 0.6, HighestSpeed = 0.65 },
	Bubble = { Id = "rbxassetid://9112872239", Volume = 1, LowestSpeed = 1, HighestSpeed = 1.2 },
	Rustle = {
		Id = "rbxassetid://9113536416",
		Volume = 0.6,
		LowestSpeed = 0.9,
		HighestSpeed = 1.1,
		Region = NumberRange.new(4, 5),
		RollOffMaxDistance = 500,
	},
	Slip = {
		Id = "rbxassetid://9125647550",
		Volume = 1,
		LowestSpeed = 0.95,
		HighestSpeed = 1.1,
		RollOffMaxDistance = 500,
	},
	Rocket = {
		Id = "rbxassetid://12222084",
		Volume = 0.6,
		LowestSpeed = 0.95,
		HighestSpeed = 1.05,
		RollOffMaxDistance = 500,
	},
	Boom = {
		Id = "rbxasset://sounds/collide.wav",
		Volume = 1,
		LowestSpeed = 0.4,
		HighestSpeed = 0.5,
		RollOffMaxDistance = 700,
	},
	-- Heard all over the map, so it stays a rumble in the distance.
	Eruption = {
		Id = "rbxassetid://9114206844",
		Volume = 0.5,
		LowestSpeed = 0.4,
		HighestSpeed = 0.5,
		RollOffMinDistance = 420,
		RollOffMaxDistance = 2400,
	},
	Water = {
		Id = "rbxassetid://9120591870",
		Volume = 0.6,
		LowestSpeed = 0.9,
		HighestSpeed = 1,
		RollOffMaxDistance = 200,
	},
	PetSplat = pet(9113663566, 0.14, 1, 1.2), -- a slice of wet cake
	PetBoing = pet(9113864076, 0.18, 0.95, 1.15),
	PetCroak = pet(9113858402, 0.14, 1.25, 1.45),
	PetSlime = pet(9119228802, 0.24, 1.15, 1.35, NumberRange.new(2, 3.4)),
	PetBubble = pet(9112872239, 0.35, 0.8, 1),
	PetGrowl = pet(9114624345, 0.18, 1.6, 1.85),
	PetGoosh = pet(9114631768, 0.2, 1.1, 1.3, NumberRange.new(0.45, 1.8)),
	PetSplish = pet(9117944976, 0.34, 1.2, 1.4),
	PetCrunch = pet(9113734496, 0.28, 1.1, 1.3, NumberRange.new(0.7, 1.7)),
	PetRub = pet(9118768776, 0.16, 1.4, 1.7),
	PetScribble = pet(9117277763, 1, 1, 1.15, NumberRange.new(0, 1.7)),
	PetSqueeze = pet(9119537589, 0.3, 1, 1.2),
	PetGulp = pet(9114688425, 0.2, 1.05, 1.25),
	PetClang = pet(9116651771, 0.12, 1.15, 1.3),
	PetTire = pet(9120066741, 0.16, 1.05, 1.2),
	PetWhoosh = pet(9113840530, 0.8, 1.2, 1.4, NumberRange.new(0.6, 1.9)),
	PetThud = pet(9116887564, 0.07, 1.25, 1.4, NumberRange.new(0.2, 1.4)),
	PetZap = pet(9116275998, 0.11, 1.3, 1.6),
	PetTick = pet(9113816567, 0.16, 1, 1.1, NumberRange.new(0, 1.7)),
	PetClap = pet(9113138088, 0.3, 0.95, 1.1),
	PetScratch = pet(9118086936, 0.12, 0.95, 1.15, NumberRange.new(0, 1.4)),
	PetTwinkle = pet(9126073318, 0.36, 0.75, 0.9),
	PetSnore = {
		Id = "rbxassetid://9113859538",
		Volume = 0.1,
		LowestSpeed = 0.5,
		HighestSpeed = 0.55,
		RollOffMaxDistance = 35,
	},
} :: { [string]: SoundEntry }

return SOUNDS
