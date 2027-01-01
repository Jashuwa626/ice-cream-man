--!strict

-- Every level needs games played with the item as well as coins, so nobody can buy
-- their way to a strong one.
export type Step = { Games: number, Coins: number }

-- What it takes to get from each level to the next.
const STEPS: { Step } = {
	{ Games = 2, Coins = 30 },
	{ Games = 5, Coins = 80 },
	{ Games = 9, Coins = 150 },
	{ Games = 15, Coins = 250 },
}
const COIN_SHARE = 0.05 -- more coins in a game for each level past the first
-- Pets are only for looks, so they have no levels.
const KINDS = { Gadget = true, Truck = true }

local Module = {}

Module.HighestLevel = #STEPS + 1

--[[
	Returns the wallet marks that hold an item's games and its levels past the first.
]]
function Module.getMarkNames(itemId: string): (string, string)
	return "Games_" .. itemId, "Level_" .. itemId
end

function Module.canLevel(kind: string): boolean
	return KINDS[kind] == true
end

function Module.getLevel(gained: number?): number
	return math.clamp((gained or 0) + 1, 1, Module.HighestLevel)
end

--[[
	Returns what the next level takes, or nil at the highest one.
]]
function Module.getNextStep(level: number): Step?
	return STEPS[level]
end

--[[
	Returns how many extra coins an item brings in, as a share of 1.
]]
function Module.getCoinShare(level: number): number
	return (level - 1) * COIN_SHARE
end

--[[
	Returns how many more uses a gadget has in a game. Only the highest level adds
	one, which is worth working for and never decides a match.
]]
function Module.getExtraUses(level: number): number
	return if level >= Module.HighestLevel then 1 else 0
end

return Module
