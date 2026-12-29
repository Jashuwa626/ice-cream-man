--!strict

export type Call = {
	Name: string,
	Volume: number,
	Height: NumberRange, -- studs over the listener
}

-- Little things in the air around the camera.
export type Drift = {
	Texture: "Sparkle" | "Mist",
	Colors: ColorSequence,
	Size: number,
	Rate: number,
	Glow: number, -- up to 1
	Opacity: number,
	Rise: number, -- studs per second
	Wind: Vector3,
}

export type Ambience = {
	Bed: string,
	Volume: number,
	Calls: { Call },
	Gap: NumberRange, -- seconds between two calls
	Drift: Drift?,
}

local function glow(from: Color3, to: Color3): ColorSequence
	return ColorSequence.new(from, to)
end

const HIGH = NumberRange.new(18, 40)
const LOW = NumberRange.new(-4, 6)

-- What makes each place feel like itself: the first things people name when they
-- describe the real one.
const AMBIENCES: { [string]: Ambience? } = {
	StorybookForest = {
		Bed = "ForestBed",
		Volume = 0.16,
		Gap = NumberRange.new(5, 11),
		Calls = {
			{ Name = "Songbird", Volume = 0.2, Height = HIGH },
			{ Name = "Songbird", Volume = 0.14, Height = HIGH },
			{ Name = "Cuckoo", Volume = 0.14, Height = HIGH },
			{ Name = "Woodpecker", Volume = 0.16, Height = HIGH },
		},
		-- Pollen in the sun.
		Drift = {
			Texture = "Sparkle",
			Colors = glow(Color3.fromRGB(255, 244, 196), Color3.fromRGB(226, 255, 190)),
			Size = 0.28,
			Rate = 9,
			Glow = 0.8,
			Opacity = 0.7,
			Rise = 0.6,
			Wind = Vector3.new(1, 0, 0.6),
		},
	},
	SunnyPier = {
		Bed = "SeaBed",
		Volume = 0.2,
		Gap = NumberRange.new(6, 13),
		Calls = {
			{ Name = "Gull", Volume = 0.16, Height = HIGH },
			{ Name = "Gull", Volume = 0.1, Height = HIGH },
			{ Name = "BuoyBell", Volume = 0.12, Height = LOW },
			{ Name = "Carousel", Volume = 0.09, Height = LOW },
		},
		-- Salt spray that catches the low sun.
		Drift = {
			Texture = "Sparkle",
			Colors = glow(Color3.fromRGB(255, 232, 190), Color3.fromRGB(255, 206, 150)),
			Size = 0.22,
			Rate = 7,
			Glow = 0.9,
			Opacity = 0.6,
			Rise = 0.3,
			Wind = Vector3.new(0, 0, -4),
		},
	},
	SanFrancisco = {
		Bed = "CityBed",
		Volume = 0.17,
		Gap = NumberRange.new(8, 16),
		Calls = {
			{ Name = "Foghorn", Volume = 0.2, Height = LOW },
			{ Name = "CableBell", Volume = 0.12, Height = LOW },
			{ Name = "SeaLion", Volume = 0.09, Height = LOW },
			{ Name = "Gull", Volume = 0.1, Height = HIGH },
		},
		-- Fog that rolls up the hill, thin enough to see a truck through.
		Drift = {
			Texture = "Mist",
			Colors = glow(Color3.fromRGB(236, 240, 246), Color3.fromRGB(222, 230, 240)),
			Size = 22,
			Rate = 1.6,
			Glow = 0,
			Opacity = 0.09,
			Rise = 0.2,
			Wind = Vector3.new(5, 0, -3),
		},
	},
	MountKaboom = {
		Bed = "LavaBed",
		Volume = 0.24,
		Gap = NumberRange.new(5, 11),
		Calls = {
			{ Name = "Steam", Volume = 0.09, Height = LOW },
			{ Name = "LavaBlub", Volume = 0.2, Height = LOW },
			{ Name = "LavaBlub", Volume = 0.14, Height = LOW },
			{ Name = "MountainGroan", Volume = 0.22, Height = HIGH },
		},
		Drift = {
			Texture = "Sparkle",
			Colors = glow(Color3.fromRGB(255, 176, 84), Color3.fromRGB(230, 74, 40)),
			Size = 0.26,
			Rate = 9,
			Glow = 1,
			Opacity = 0.9,
			Rise = 3,
			Wind = Vector3.new(1.4, 0, 0),
		},
	},
	StarfallSteps = {
		Bed = "CricketBed",
		Volume = 0.13,
		Gap = NumberRange.new(5, 12),
		Calls = {
			{ Name = "Owl", Volume = 0.16, Height = HIGH },
			{ Name = "Owl", Volume = 0.1, Height = HIGH },
			{ Name = "GoatBells", Volume = 0.12, Height = LOW },
			{ Name = "WindChimes", Volume = 0.09, Height = LOW },
		},
		-- Fireflies.
		Drift = {
			Texture = "Sparkle",
			Colors = glow(Color3.fromRGB(250, 255, 150), Color3.fromRGB(190, 255, 130)),
			Size = 0.45,
			Rate = 7,
			Glow = 1,
			Opacity = 1,
			Rise = 0.4,
			Wind = Vector3.zero,
		},
	},
	SundaeSummit = {
		Bed = "CandyBed",
		Volume = 0.1,
		Gap = NumberRange.new(6, 13),
		Calls = {
			{ Name = "MusicBox", Volume = 0.11, Height = LOW },
			{ Name = "SodaFizz", Volume = 0.12, Height = LOW },
			{ Name = "WindChimes", Volume = 0.09, Height = HIGH },
		},
		-- Sugar that floats down.
		Drift = {
			Texture = "Sparkle",
			Colors = glow(Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 206, 232)),
			Size = 0.3,
			Rate = 11,
			Glow = 0.6,
			Opacity = 0.9,
			Rise = -1.6,
			Wind = Vector3.new(0.8, 0, 0),
		},
	},
}

const HUB: Ambience = {
	Bed = "ForestBed",
	Volume = 0.07,
	Gap = NumberRange.new(9, 18),
	Calls = { { Name = "Songbird", Volume = 0.09, Height = HIGH } },
}

local Module = {}

Module.Hub = HUB

function Module.get(mapId: unknown): Ambience?
	return if typeof(mapId) == "string" then AMBIENCES[mapId] else nil
end

return Module
