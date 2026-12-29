--!strict

export type Role = "Runner" | "Driver"

export type Skill = {
	Id: string,
	Name: string,
	Description: string,
	Effect: string, -- what a level gives, with %g for its amount
	Amounts: { number }, -- one for each point
	Tier: number, -- 1 to 3, left to right in the tree
	-- Only on ultimates, which are the skills of the last tier: a name short
	-- enough for the button that uses it.
	ButtonName: string?,
}

export type Tree = {
	Role: Role,
	Color: Color3,
	Skills: { Skill },
}

local Module = {}

-- Small steps, so a new player still has a fair chance against a full tree.
local TREES: { Tree } = {
	{
		Role = "Runner",
		Color = Color3.fromRGB(74, 176, 158),
		Skills = {
			{
				Id = "QuickFeet",
				Name = "Quick Feet",
				Description = "You run faster, all the time.",
				Effect = "+%g%% running speed",
				Amounts = { 3, 6, 9 },
				Tier = 1,
			},
			{
				-- Players have points saved under this id, so it keeps its old name.
				Id = "HighJump",
				Name = "Tough Cookie",
				Description = "Slower hits from the truck hurt you less.",
				Effect = "%g%% less damage",
				Amounts = { 8, 16, 24 },
				Tier = 1,
			},
			{
				Id = "BananaBag",
				Name = "Long Throw",
				Description = "You throw banana peels farther.",
				Effect = "+%g%% throwing distance",
				Amounts = { 10, 20, 30 },
				Tier = 2,
			},
			{
				Id = "QuickRecovery",
				Name = "Quick Recovery",
				Description = "You get back on your feet sooner after being knocked down.",
				Effect = "%g%% less time on the ground",
				Amounts = { 12, 24, 36 },
				Tier = 2,
			},
			{
				Id = "SecondWind",
				Name = "Second Wind",
				Description = "Safe havens can heal you again sooner.",
				Effect = "Heals %g seconds sooner",
				Amounts = { 4, 8, 12 },
				Tier = 2,
			},
			{
				Id = "BigPush",
				Name = "Big Push",
				Description = "Shove somebody in front of you and leave them dizzy!",
				Effect = "Dizzy for %g seconds",
				Amounts = { 0.5, 0.75, 1 },
				Tier = 3,
				ButtonName = "Push",
			},
			{
				Id = "SpeedBurst",
				Name = "Speed Burst",
				Description = "Sprint for a moment! Ready again after 14 seconds.",
				Effect = "%g-second sprint",
				Amounts = { 1, 1.5, 2 },
				Tier = 3,
				ButtonName = "Burst",
			},
			{
				Id = "XrayScan",
				Name = "X-ray Scan",
				Description = "See secret doors and weapons through walls! "
					.. "Ready every 20 seconds.",
				Effect = "Lasts %g seconds",
				Amounts = { 3, 4, 5 },
				Tier = 3,
				ButtonName = "X-ray",
			},
		},
	},
	{
		Role = "Driver",
		Color = Color3.fromRGB(232, 132, 74),
		Skills = {
			{
				Id = "VehicleControl",
				Name = "Vehicle Control",
				Description = "The truck answers the wheel sooner and drifts more steadily.",
				Effect = "+%g%% control",
				Amounts = { 6, 12, 18 },
				Tier = 1,
			},
			{
				Id = "WeightReduction",
				Name = "Weight Reduction",
				Description = "A lighter truck speeds up and brakes faster.",
				Effect = "+%g%% speeding up and braking",
				Amounts = { 4, 8, 12 },
				Tier = 1,
			},
			{
				Id = "Turning",
				Name = "Turning",
				Description = "The truck takes tighter corners.",
				Effect = "+%g%% turning",
				Amounts = { 4, 8, 12 },
				Tier = 2,
			},
			{
				Id = "Traction",
				Name = "Traction",
				Description = "Stickier tires slide sideways less.",
				Effect = "+%g%% grip",
				Amounts = { 6, 12, 18 },
				Tier = 2,
			},
			{
				Id = "Suspension",
				Name = "Suspension",
				Description = "Better springs settle the truck sooner after banana spins and big hits.",
				Effect = "%g%% less time out of control",
				Amounts = { 10, 20, 30 },
				Tier = 2,
			},
			{
				Id = "Turbo",
				Name = "Turbo Boost",
				Description = "A short burst of speed, ready again every 5 seconds!",
				Effect = "%g-second boost",
				Amounts = { 0.5, 0.75, 1 },
				Tier = 3,
				ButtonName = "Turbo",
			},
			{
				Id = "TripMines",
				Name = "Trip Mines",
				Description = "Pop 3 mines out around the truck! Whoever steps on one blasts off. "
					.. "Ready every 30 seconds.",
				Effect = "Blasts %g studs around",
				Amounts = { 5, 6.5, 8 },
				Tier = 3,
				ButtonName = "Mines",
			},
			{
				Id = "HomingMissile",
				Name = "Homing Missile",
				Description = "A missile that chases a runner and hurts anybody close by! "
					.. "Ready every 30 seconds.",
				Effect = "Up to %g damage",
				Amounts = { 40, 50, 60 },
				Tier = 3,
				ButtonName = "Missile",
			},
		},
	},
}

Module.Trees = TREES
Module.MostPoints = 3 -- in one skill
Module.UltimateTier = 3

function Module.getTree(role: string): Tree?
	for _, tree in TREES do
		if tree.Role == role then
			return tree
		end
	end
	return nil
end

--[[
	Returns a skill with the tree it grows in.
]]
function Module.find(id: unknown): (Skill?, Tree?)
	for _, tree in TREES do
		for _, skill in tree.Skills do
			if skill.Id == id then
				return skill, tree
			end
		end
	end
	return nil, nil
end

--[[
	Returns what a skill gives with some points in it, and 0 without any.
]]
function Module.getAmount(id: string, points: number): number
	local skill = Module.find(id)
	return if skill then skill.Amounts[points] or 0 else 0
end

return Module
