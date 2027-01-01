--!strict

export type AttackName = "Basic" | "Heavy" | "Ultimate"
export type WeaponId = "EmberFrost" | "ReaperChains" | "ThunderBow"

-- One thing that flies out of an attack. Damage to the boss counts in rockets, and
-- to the truck in points of its 100 health.
export type Shot = {
	At: number, -- seconds after the button
	Look: string,
	Speed: number,
	Radius: number,
	BossDamage: number,
	TruckDamage: number,
	Yaw: number?, -- degrees to the left of the aim
	Side: number?, -- studs to the right of the middle
	Roll: number?, -- degrees the look leans
	FuseSeconds: number?, -- sticks first, and goes off after this long
	IsRain: boolean?, -- falls from the sky onto what is aimed at
	Spread: number?, -- studs to the sides rain may miss by
	IsFinisher: boolean?, -- ends an ultimate with a bang
}

export type Attack = {
	Cooldown: number,
	Rage: number, -- for each shot that hits
	-- Each one has a clip and shots of its own. They take turns.
	Variants: { { Clip: string, Shots: { Shot } } },
}

export type Weapon = {
	Id: WeaponId,
	Name: string,
	Title: string, -- short, under its picture
	HeavyName: string,
	UltimateName: string,
	RightColor: Color3, -- the glow on each side of whoever holds it
	LeftColor: Color3,
	Draws: boolean, -- its basic attack charges while the button is held
	Attacks: { [AttackName]: Attack },
}

local Module = {}

Module.FullRage = 100
-- How long a bow takes to draw all the way, and what is left of a shot let go at once.
Module.DrawSeconds = 1.1
Module.WeakestDraw = 0.3
-- Where a shot starts, above the middle of whoever fires and in front of them.
Module.MuzzleHeight = 1.4
Module.MuzzleReach = 3
-- How far to the sides rain falls from what it was aimed at, and how far away it can be.
Module.RainSpread = 7
Module.RainRange = 320
const WEAKEST_SPEED = 0.55

local function crescent(at: number, look: string, roll: number, boss: number, truck: number): Shot
	return {
		At = at,
		Look = look,
		Speed = 150,
		Radius = 7,
		BossDamage = boss,
		TruckDamage = truck,
		Roll = roll,
	}
end

local function getStorm(): { Shot }
	local shots: { Shot } = {}
	for index = 0, 5 do
		local look = if index % 2 == 0 then "FireSlash" else "IceSlash"
		local shot = crescent(0.38 + index * 0.1, look, index * 60 + 15, 0.43, 8)
		shot.Yaw = (index - 2.5) * 1.6
		shot.Speed = 175
		table.insert(shots, shot)
	end
	local last = shots[#shots]
	last.At += 0.12
	last.Look = "TwinSlash"
	last.Radius = 12
	last.Yaw = 0
	last.Roll = 0
	last.IsFinisher = true
	return shots
end

local function getCyclone(): { Shot }
	local shots: { Shot } = {}
	for index = 0, 6 do
		table.insert(shots, {
			At = 0.3 + index * 0.12,
			Look = "SoulBlade",
			Speed = 150,
			Radius = 8,
			BossDamage = 0.38,
			TruckDamage = 7,
			Yaw = math.sin(index * 2) * 7,
			Side = math.sin(index * 2) * -3,
			Roll = index * 50,
		})
	end
	local last = shots[#shots]
	last.At += 0.12
	last.Look = "SoulSkull"
	last.Radius = 14
	last.Yaw = 0
	last.Side = 0
	last.Roll = 0
	last.IsFinisher = true
	return shots
end

local function getRain(): { Shot }
	local shots: { Shot } = {}
	for index = 0, 8 do
		table.insert(shots, {
			At = 0.95 + index * 0.09,
			Look = "ThunderArrow",
			Speed = 190,
			Radius = 9,
			BossDamage = 0.3,
			TruckDamage = 6,
			IsRain = true,
		})
	end
	local last = shots[#shots]
	last.At += 0.15
	last.Look = "ThunderStrike"
	last.Radius = 14
	last.Spread = 0
	last.IsFinisher = true
	return shots
end

-- Weaker than what a weapon costs Robux or a lot of coins for.
local function getBarrage(): { Shot }
	local shots: { Shot } = {}
	for index = 0, 5 do
		table.insert(shots, {
			At = 0.95 + index * 0.11,
			Look = "SundaeScoop",
			Speed = 130,
			Radius = 8,
			BossDamage = 0.15,
			TruckDamage = 3,
			IsRain = true,
		})
	end
	table.insert(shots, {
		At = 1.9,
		Look = "GiantScoop",
		Speed = 105,
		Radius = 16,
		BossDamage = 0.8,
		TruckDamage = 18,
		IsRain = true,
		Spread = 0,
		IsFinisher = true,
	})
	return shots
end

-- Rockets take 1 off the boss every 2.4 seconds, and 34 off the truck. A weapon costs a
-- lot, so it does about 2.2 times that when every attack hits.
const WEAPONS: { Weapon } = {
	{
		Id = "EmberFrost",
		Name = "Ember & Frost",
		Title = "Twin katanas",
		HeavyName = "Twin slash",
		UltimateName = "Fire & ice",
		RightColor = Color3.fromRGB(255, 62, 40),
		LeftColor = Color3.fromRGB(70, 170, 255),
		Draws = false,
		Attacks = {
			Basic = {
				Cooldown = 0.62,
				Rage = 7,
				Variants = {
					{
						Clip = "KatanaRight",
						Shots = { crescent(0.15, "FireSlash", -38, 0.24, 10) },
					},
					{ Clip = "KatanaLeft", Shots = { crescent(0.15, "IceSlash", 38, 0.24, 10) } },
					{
						Clip = "KatanaRise",
						Shots = { crescent(0.17, "FireSlash", 88, 0.24, 10) },
					},
				},
			},
			Heavy = {
				Cooldown = 5,
				Rage = 8,
				Variants = {
					{
						Clip = "KatanaCross",
						Shots = {
							{
								At = 0.36,
								Look = "TwinSlash",
								Speed = 125,
								Radius = 14,
								BossDamage = 1.2,
								TruckDamage = 30,
							},
						},
					},
				},
			},
			Ultimate = {
				Cooldown = 1.6,
				Rage = 0,
				Variants = { { Clip = "KatanaStorm", Shots = getStorm() } },
			},
		},
	},
	{
		Id = "ReaperChains",
		Name = "Reaper Chains",
		Title = "Chain blades",
		HeavyName = "Skull crush",
		UltimateName = "Cyclone",
		RightColor = Color3.fromRGB(56, 226, 84),
		LeftColor = Color3.fromRGB(110, 245, 96),
		Draws = false,
		Attacks = {
			Basic = {
				Cooldown = 0.78,
				Rage = 8,
				Variants = {
					{
						Clip = "ChainThrowRight",
						Shots = {
							{
								At = 0.2,
								Look = "ChainBlade",
								Speed = 165,
								Radius = 8,
								BossDamage = 0.31,
								TruckDamage = 13,
								Side = 1,
							},
						},
					},
					{
						Clip = "ChainThrowLeft",
						Shots = {
							{
								At = 0.2,
								Look = "ChainBlade",
								Speed = 165,
								Radius = 8,
								BossDamage = 0.31,
								TruckDamage = 13,
								Side = -1,
							},
						},
					},
				},
			},
			Heavy = {
				Cooldown = 5.5,
				Rage = 8,
				Variants = {
					{
						Clip = "ChainCrush",
						Shots = {
							{
								At = 0.62,
								Look = "SoulSkull",
								Speed = 105,
								Radius = 16,
								BossDamage = 1.32,
								TruckDamage = 32,
							},
						},
					},
				},
			},
			Ultimate = {
				Cooldown = 1.7,
				Rage = 0,
				Variants = { { Clip = "ChainCyclone", Shots = getCyclone() } },
			},
		},
	},
	{
		Id = "ThunderBow",
		Name = "Thunder Bow",
		Title = "Charge bow",
		HeavyName = "Triple shot",
		UltimateName = "Arrow rain",
		RightColor = Color3.fromRGB(44, 120, 255),
		LeftColor = Color3.fromRGB(120, 205, 255),
		Draws = true,
		Attacks = {
			Basic = {
				Cooldown = 0.4,
				Rage = 14,
				Variants = {
					{
						Clip = "BowRelease",
						Shots = {
							{
								At = 0,
								Look = "ThunderArrow",
								Speed = 260,
								Radius = 10,
								BossDamage = 0.66,
								TruckDamage = 28,
								FuseSeconds = 0.6,
							},
						},
					},
				},
			},
			Heavy = {
				Cooldown = 5,
				Rage = 5,
				Variants = {
					{
						Clip = "BowTriple",
						Shots = {
							{
								At = 0.42,
								Look = "ThunderArrow",
								Speed = 220,
								Radius = 9,
								BossDamage = 0.41,
								TruckDamage = 12,
								Yaw = 2.5,
							},
							{
								At = 0.42,
								Look = "ThunderArrow",
								Speed = 220,
								Radius = 9,
								BossDamage = 0.41,
								TruckDamage = 12,
								Yaw = 0,
							},
							{
								At = 0.42,
								Look = "ThunderArrow",
								Speed = 220,
								Radius = 9,
								BossDamage = 0.41,
								TruckDamage = 12,
								Yaw = -2.5,
							},
						},
					},
				},
			},
			Ultimate = {
				Cooldown = 2,
				Rage = 0,
				Variants = { { Clip = "BowRain", Shots = getRain() } },
			},
		},
	},
}

Module.Weapons = WEAPONS

-- What everybody starts with. Its rockets are fired elsewhere.
Module.Launcher = {
	UltimateName = "Sundae rain",
	Color = Color3.fromRGB(255, 120, 100),
	RageForHit = 20,
	Ultimate = {
		Cooldown = 2.4,
		Rage = 0,
		Variants = { { Clip = "", Shots = getBarrage() } },
	} :: Attack,
}

--[[
	Returns an attack of whatever weapon a runner holds, where no weapon means the rocket
	launcher.
]]
function Module.getAttack(weapon: Weapon?, name: AttackName): Attack?
	if weapon then
		return weapon.Attacks[name]
	end
	return if name == "Ultimate" then Module.Launcher.Ultimate else nil
end

function Module.find(id: unknown): Weapon?
	for _, weapon in WEAPONS do
		if weapon.Id == id then
			return weapon
		end
	end
	return nil
end

--[[
	Returns which of its variants an attack uses the next time, given how many came
	before.
]]
function Module.getVariant(attack: Attack, count: number): number
	return count % #attack.Variants + 1
end

--[[
	Returns a shot as strong and as fast as its bow was drawn, from 0 to 1. Only a full
	draw sticks before it goes off.
]]
function Module.weaken(shot: Shot, draw: number): Shot
	local weaker = table.clone(shot)
	local power = Module.WeakestDraw + (1 - Module.WeakestDraw) * draw
	weaker.BossDamage *= power
	weaker.TruckDamage *= power
	weaker.Speed *= WEAKEST_SPEED + (1 - WEAKEST_SPEED) * draw
	if draw < 1 then
		weaker.FuseSeconds = nil
	end
	return weaker
end

return Module
