--!strict

export type Tier = {
	Name: string,
	Chance: number, -- out of 100
	Color: Color3,
	-- Paid when the box holds something its winner already has.
	DuplicateCoins: number,
}

export type Prize = { Id: string, Rarity: string }

-- Most common first. Every number here is shown to players as it is, so the
-- chances must add up to 100.
const TIERS: { Tier } = {
	{
		Name = "Common",
		Chance = 55,
		Color = Color3.fromRGB(196, 202, 214),
		DuplicateCoins = 100,
	},
	{
		Name = "Uncommon",
		Chance = 27,
		Color = Color3.fromRGB(112, 208, 116),
		DuplicateCoins = 250,
	},
	{
		Name = "Rare",
		Chance = 14,
		Color = Color3.fromRGB(150, 112, 246),
		DuplicateCoins = 750,
	},
	{
		Name = "Legendary",
		Chance = 3.6,
		Color = Color3.fromRGB(255, 150, 40),
		DuplicateCoins = 3000,
	},
	{
		Name = "Mythic",
		Chance = 0.4,
		Color = Color3.fromRGB(70, 226, 255),
		DuplicateCoins = 10000,
	},
}

local Module = {}

Module.Tiers = TIERS
-- In coins. About three wins, and a win gives a box anyway.
Module.Price = 3000

function Module.getTier(rarity: string): Tier
	for _, tier in TIERS do
		if tier.Name == rarity then
			return tier
		end
	end
	error("Unknown rarity")
end

--[[
	Turns a roll from 0 up to 100 into a tier.
]]
function Module.pickTier(roll: number): Tier
	local reached = 0
	for _, tier in TIERS do
		reached += tier.Chance
		if roll < reached then
			return tier
		end
	end
	-- Only rounding in the sum gets here, and it must never pay out a Mythic.
	return TIERS[1]
end

local function getTierPrizes(prizes: { Prize }, tierName: string): { Prize }
	local matches: { Prize } = {}
	for _, prize in prizes do
		if prize.Rarity == tierName then
			table.insert(matches, prize)
		end
	end
	return matches
end

--[[
	Returns the chance of one prize out of 100. Prizes of a tier share its chance
	evenly.
]]
function Module.getChance(prizes: { Prize }, prize: Prize): number
	return Module.getTier(prize.Rarity).Chance / #getTierPrizes(prizes, prize.Rarity)
end

--[[
	Picks what is in one box. Every tier needs at least one prize.
]]
function Module.pickPrize(prizes: { Prize }, random: Random): Prize
	local tier = Module.pickTier(random:NextNumber(0, 100))
	local matches = getTierPrizes(prizes, tier.Name)
	return matches[random:NextInteger(1, #matches)]
end

return Module
