--!strict

const ToyRegions = require("./ToyRegions")

export type SoundEntry = {
	Id: string,
	Volume: number,
	LowestSpeed: number, -- playback speed is picked at random in this range
	HighestSpeed: number,
	-- Plays only this slice of the file, in seconds.
	Region: NumberRange?,
	-- Or one of these at random, so that a sound heard often never repeats itself.
	Regions: { NumberRange }?,
	RollOffMinDistance: number?, -- as loud as it gets within this many studs
	RollOffMaxDistance: number?,
}

-- The game's own sounds, all in the one file that tools/sounds makes.
const TOY_SOUNDS = "rbxassetid://93299439280961"

local function toy(name: string, volume: number, farthest: number?, nearest: number?): SoundEntry
	return {
		Id = TOY_SOUNDS,
		Volume = volume,
		LowestSpeed = 0.94,
		HighestSpeed = 1.08,
		Region = ToyRegions[name],
		RollOffMinDistance = nearest,
		RollOffMaxDistance = farthest,
	}
end

-- A sound that comes in three versions, such as HitCrunchA to HitCrunchC.
local function toys(name: string, volume: number, farthest: number?): SoundEntry
	local entry = toy(name, volume, farthest)
	local regions = {}
	for _, version in { "A", "B", "C" } do
		table.insert(regions, ToyRegions[name .. version])
	end
	entry.Region = nil
	entry.Regions = regions
	return entry
end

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

-- The other ids are Roblox uploads or from its licensed Pro Sound Effects library.
const SOUNDS = {
	Step = toy("Step", 0.09, 70),
	Jump = toy("Jump", 0.14, 110),
	Land = toy("Land", 0.27, 100),
	Unsheath = toy("Unsheath", 0.4),
	SwordSwing = toys("SwingSnap", 0.38),
	SwordHeavy = toy("SwordHeavy", 0.6),
	SlashHit = toys("SlashCrunch", 0.63),
	SlashHeavyHit = toys("HeavyCrunch", 0.9),
	ChainThrow = toys("ChainSnap", 0.38),
	BowDraw = toy("BowDraw", 0.22),
	BowShot = toys("BowSnap", 0.41),
	ArrowBoom = toys("ArrowCrunch", 0.6),
	HitCrunch = toys("HitCrunch", 0.36),
	CritCrunch = toys("CritCrunch", 0.7),
	FinalCrunch = toys("FinalCrunch", 0.8),
	RageReady = toy("RageReady", 0.6),
	UltimateWindup = toy("UltimateWindup", 0.5),
	Pop = toy("Pop", 0.61),
	Squeak = toy("Squeak", 0.17),
	Squish = toy("Squish", 0.39, 450),
	Bonk = toy("Bonk", 0.9),
	Launch = toy("Launch", 0.49, 800),
	Twinkle = toy("Twinkle", 0.29, 2000),
	Honk = toy("Honk", 0.37, 500),
	RocketFire = toys("RocketFire", 0.58, 500),
	RocketHit = toys("RocketCrunch", 0.95, 700),
	HammerHit = toys("HammerCrunch", 0.62),
	RayFire = toys("ZapFire", 0.4),
	RayHit = toys("ZapCrunch", 0.43),
	CannonFire = toys("CannonFire", 0.7, 800),
	CannonHit = toys("CannonCrunch", 0.95, 700),
	Dizzy = toy("Dizzy", 0.19),
	Bubble = toy("Bubble", 0.18),
	Rustle = toy("Rustle", 0.29, 500),
	Slip = toy("Slip", 0.36, 500),
	Rocket = toy("Rocket", 0.59, 500),
	Boom = toy("Boom", 0.87, 700),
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
	-- Loops, which start at their lowest speed.
	EngineVan = {
		Id = "rbxassetid://9112760393",
		Volume = 0.25,
		LowestSpeed = 0.85,
		HighestSpeed = 0.85,
		RollOffMinDistance = 18,
		RollOffMaxDistance = 220,
	},
	EngineBuggy = {
		Id = "rbxassetid://9112787430",
		Volume = 0.2,
		LowestSpeed = 0.8,
		HighestSpeed = 0.8,
		RollOffMinDistance = 18,
		RollOffMaxDistance = 220,
	},
	EngineHauler = {
		Id = "rbxassetid://9112760393",
		Volume = 0.32,
		LowestSpeed = 0.62,
		HighestSpeed = 0.62,
		RollOffMinDistance = 20,
		RollOffMaxDistance = 240,
	},
	EngineTank = {
		Id = "rbxassetid://9112754989",
		Volume = 0.3,
		LowestSpeed = 0.7,
		HighestSpeed = 0.7,
		RollOffMinDistance = 20,
		RollOffMaxDistance = 260,
	},
	EngineFire = {
		Id = "rbxassetid://9112760393",
		Volume = 0.3,
		LowestSpeed = 0.72,
		HighestSpeed = 0.72,
		RollOffMinDistance = 20,
		RollOffMaxDistance = 240,
	},
	EngineRoadster = {
		Id = "rbxassetid://9112787430",
		Volume = 0.26,
		LowestSpeed = 1.05,
		HighestSpeed = 1.05,
		RollOffMinDistance = 20,
		RollOffMaxDistance = 260,
	},
	Skid = {
		Id = "rbxassetid://9120399077",
		Volume = 0.35,
		LowestSpeed = 1,
		HighestSpeed = 1,
		Region = NumberRange.new(1.5, 4),
		RollOffMaxDistance = 220,
	},
	HoseSpray = {
		Id = "rbxasset://sounds/action_swim.mp3",
		Volume = 0.5,
		LowestSpeed = 1.7,
		HighestSpeed = 1.7,
		RollOffMinDistance = 20,
		RollOffMaxDistance = 200,
	},
	RayCharge = {
		Id = "rbxassetid://162670130",
		Volume = 0.55,
		LowestSpeed = 0.8,
		HighestSpeed = 0.8,
		Region = NumberRange.new(3, 9),
		RollOffMaxDistance = 130,
	},
	HonkBuggy = toy("HonkBuggy", 0.3, 500),
	HonkHauler = toy("HonkHauler", 0.39, 500),
	HonkTank = toy("HonkTank", 0.36, 500),
	HonkFire = toy("HonkFire", 0.42, 500),
	HonkRoadster = toy("HonkRoadster", 0.38, 500),
	Crash = toy("Crash", 0.79),
	CannonLoad = toy("CannonLoad", 0.36, 180),
	-- Pitched well above the truck's jingle, which plays the same ping.
	MineBeep = {
		Id = "rbxasset://sounds/electronicpingshort.wav",
		Volume = 0.9,
		LowestSpeed = 2.4,
		HighestSpeed = 2.4,
		RollOffMaxDistance = 200,
	},
	MineTripped = {
		Id = "rbxasset://sounds/electronicpingshort.wav",
		Volume = 1.2,
		LowestSpeed = 3.2,
		HighestSpeed = 3.2,
		RollOffMaxDistance = 240,
	},
	MineLand = toy("MineLand", 0.31, 220),
	Pickup = toy("Pickup", 0.17, 90),
	Scan = {
		Id = "rbxassetid://162670130",
		Volume = 0.4,
		LowestSpeed = 1.9,
		HighestSpeed = 1.9,
		Region = NumberRange.new(3, 5),
	},
	SuitBounce = toy("SuitBounce", 0.42, 400),
	SuitPop = toy("SuitPop", 0.87, 400),
	SuitStomp = {
		Id = "rbxassetid://9125402512",
		Volume = 0.35,
		LowestSpeed = 1.25,
		HighestSpeed = 1.35,
		RollOffMaxDistance = 90,
	},
	Deflate = toy("Deflate", 0.15, 200),
	Inflate = toy("Inflate", 0.18),
	Roll = toy("Roll", 0.21, 110),
	Equip = toy("Equip", 0.15),
	Tap = toy("Tap", 0.18),
	-- The round buttons of a touch screen. Each kind has one of its own.
	PadPop = toy("Pop", 0.16),
	PadSquish = toy("Squish", 0.13),
	PadClick = toy("Equip", 0.17),
	PadRoll = toy("Bubble", 0.16),
	PadJump = toy("Tap", 0.2),
	PadSuper = toy("Twinkle", 0.22),
	-- The same tap, far lower and softer.
	NotReady = {
		Id = TOY_SOUNDS,
		Volume = 0.14,
		LowestSpeed = 0.5,
		HighestSpeed = 0.54,
		Region = ToyRegions.Tap,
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
	TruckSnore = {
		Id = "rbxassetid://9113859538",
		Volume = 0.45,
		LowestSpeed = 0.5,
		HighestSpeed = 0.5,
		RollOffMinDistance = 20,
		RollOffMaxDistance = 170,
	},
	EngineCabriolet = {
		Id = "rbxassetid://9112787430",
		Volume = 0.2,
		LowestSpeed = 0.94,
		HighestSpeed = 0.94,
		RollOffMinDistance = 18,
		RollOffMaxDistance = 220,
	},
	EngineCruiser = {
		Id = "rbxassetid://9112787430",
		Volume = 0.24,
		LowestSpeed = 0.88,
		HighestSpeed = 0.88,
		RollOffMinDistance = 18,
		RollOffMaxDistance = 230,
	},
	HonkCruiser = toy("HonkCruiser", 0.3, 500),
	HonkCabriolet = toy("HonkCabriolet", 0.26, 500),
	PetSnore = {
		Id = "rbxassetid://9113859538",
		Volume = 0.1,
		LowestSpeed = 0.5,
		HighestSpeed = 0.55,
		RollOffMaxDistance = 35,
	},
	-- The boss is heard all over the castle, and as a rumble down the hill.
	BossSlam = {
		Id = "rbxassetid://9125402512",
		Volume = 1.2,
		LowestSpeed = 0.85,
		HighestSpeed = 1,
		RollOffMinDistance = 90,
		RollOffMaxDistance = 700,
	},
	BossBeam = {
		Id = "rbxassetid://9119845261",
		Volume = 0.5,
		LowestSpeed = 1,
		HighestSpeed = 1,
		RollOffMinDistance = 40,
		RollOffMaxDistance = 300,
	},
	ConeCrash = toy("ConeCrash", 1.01, 260, 24),
	Crowd = {
		Id = "rbxassetid://9112766203",
		Volume = 0.55,
		LowestSpeed = 1,
		HighestSpeed = 1,
		RollOffMinDistance = 120,
		RollOffMaxDistance = 900,
	},
} :: { [string]: SoundEntry }

return SOUNDS
