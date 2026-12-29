--!strict

--[[
	Where a player is on the way from their very first game to knowing the menu.
	FirstGame goes straight into a match, Tour shows the menu the next time they
	are in town, and Done leaves them alone.
]]
export type Stage = "FirstGame" | "Tour" | "Done"

export type TipId = "Climb" | "Hide" | "Path" | "Weapon" | "Top" | "Rocket" | "Fire"

-- Distances are studs up the slope.
export type Facts = {
	Climb: number,
	IsTruckAwake: boolean,
	IsInHaven: boolean,
	IsOnTrail: boolean,
	HasWeapon: boolean,
	HasLauncher: boolean,
	HasCrossed: boolean,
}

export type Tip = { Id: TipId, Text: string }

const CLIMBED = 40
-- Past this, whatever a tip points at is behind the runner and not worth it.
const PASSED = 26

const TIPS: { Tip } = {
	{ Id = "Climb", Text = "Break into the castle up there and steal the Golden Scoop!" },
	{ Id = "Hide", Text = "Hide in the glowing doorway! The truck can't fit." },
	{ Id = "Path", Text = "Psst! This one has a hidden back door to a secret path." },
	{ Id = "Weapon", Text = "There's a secret weapon in the back room here. Grab it!" },
	{ Id = "Top", Text = "Keep going! Rockets are at the castle." },
	{ Id = "Rocket", Text = "You're in! Grab a rocket launcher." },
	{ Id = "Fire", Text = "The boss has the Golden Scoop! Shoot it, and stay off the red!" },
}

local Module = {}

Module.Mark = "GuideStep"
-- What the mark is raised to.
Module.Steps = { Started = 1, Played = 2, Finished = 3 }
Module.Tips = TIPS
Module.Reward = 300
Module.SkipPrice = 1000 -- Robux
-- The developer product that skips the tour, nil until it exists.
Module.SkipProductId = nil :: number?

--[[
	Returns a player's stage from their saved mark. Somebody who played before
	there was a guide has a history but no mark, and needs no guide.
]]
function Module.getStage(step: number?, hasHistory: boolean): Stage
	if not step then
		return if hasHistory then "Done" else "FirstGame"
	elseif step >= Module.Steps.Finished then
		return "Done"
	end
	return if step == Module.Steps.Played then "Tour" else "FirstGame"
end

local function isLearned(id: TipId, facts: Facts, target: number?): boolean
	local hasPassed = facts.HasCrossed or target ~= nil and facts.Climb > target + PASSED
	if id == "Climb" then
		return facts.IsTruckAwake or facts.Climb > CLIMBED
	elseif id == "Hide" then
		return facts.IsInHaven or facts.HasCrossed
	elseif id == "Path" then
		return facts.IsOnTrail or hasPassed
	elseif id == "Weapon" then
		return facts.HasWeapon or hasPassed
	elseif id == "Top" then
		return facts.HasCrossed
	elseif id == "Rocket" then
		return facts.HasLauncher
	end
	return false
end

--[[
	Returns the place in the list of tips to show next, starting from the current
	one. Tips move on as soon as the runner does what they say. The target is how
	far up the current tip points.
]]
function Module.advance(index: number, facts: Facts, target: number?): number
	local tip = TIPS[index]
	return if tip and isLearned(tip.Id, facts, target) then index + 1 else index
end

return Module
