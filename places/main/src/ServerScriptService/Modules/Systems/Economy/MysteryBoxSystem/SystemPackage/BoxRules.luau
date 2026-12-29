--!strict

export type Tier = {
	Name: string,
	Chance: number, -- out of 100, before any luck
	Color: Color3,
	-- Paid when the box holds something its winner already has.
	DuplicateCoins: number,
}

export type Prize = {
	Id: string,
	Rarity: string,
	-- Its part of the tier's chance next to the tier's other prizes, 1 unless set.
	Weight: number?,
}

-- Most common first. Every number here is shown to players as it is, so the
-- chances must add up to 100.
const TIERS: { Tier } = {
	{
		Name = "Common",
		Chance = 60,
		Color = Color3.fromRGB(196, 202, 214),
		DuplicateCoins = 100,
	},
	{
		Name = "Uncommon",
		Chance = 28,
		Color = Color3.fromRGB(112, 208, 116),
		DuplicateCoins = 250,
	},
	{
		Name = "Rare",
		Chance = 10.5,
		Color = Color3.fromRGB(150, 112, 246),
		DuplicateCoins = 750,
	},
	{
		Name = "Legendary",
		Chance = 1.2,
		Color = Color3.fromRGB(255, 150, 40),
		DuplicateCoins = 3000,
	},
	{
		Name = "Mythic",
		Chance = 0.27,
		Color = Color3.fromRGB(70, 226, 255),
		DuplicateCoins = 10000,
	},
	{
		Name = "Transcendent",
		Chance = 0.03,
		Color = Color3.fromRGB(255, 62, 70),
		DuplicateCoins = 25000,
	},
}

-- A lucky box makes every tier above the most common this much more likely.
const LUCK_SHARE = 1.1

-- The developer product for one box, by game. A product only sells in its own.
const PRODUCT_IDS: { [number]: number? } = {
	[10796109516] = 3755667892, -- staging
	[10796109898] = 3755668591, -- production
}

local Module = {}

Module.Tiers = TIERS
-- In coins. About four wins, and a win gives a box anyway.
Module.Price = 4000
-- What the tag shows, so keep it the same as the product's price.
Module.Robux = 80
-- Nil in a game without one.
Module.ProductId = PRODUCT_IDS[game.GameId]

function Module.getTier(rarity: string): Tier
	for _, tier in TIERS do
		if tier.Name == rarity then
			return tier
		end
	end
	error("Unknown rarity")
end

--[[
	Returns the chance of a tier out of 100, in a normal box or a lucky one.
]]
function Module.getTierChance(tier: Tier, isLucky: boolean?): number
	if not isLucky then
		return tier.Chance
	elseif tier ~= TIERS[1] then
		return tier.Chance * LUCK_SHARE
	end
	return 100 - (100 - tier.Chance) * LUCK_SHARE
end

--[[
	Turns a roll from 0 up to 100 into a tier.
]]
function Module.pickTier(roll: number, isLucky: boolean?): Tier
	local reached = 0
	for _, tier in TIERS do
		reached += Module.getTierChance(tier, isLucky)
		if roll < reached then
			return tier
		end
	end
	-- Only rounding in the sum gets here, and it must never pay out the best.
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

local function getTotalWeight(prizes: { Prize }): number
	local total = 0
	for _, prize in prizes do
		total += prize.Weight or 1
	end
	return total
end

--[[
	Returns the chance of one prize out of 100. Prizes of a tier share its chance
	by their weights.
]]
function Module.getChance(prizes: { Prize }, prize: Prize, isLucky: boolean?): number
	local share = (prize.Weight or 1) / getTotalWeight(getTierPrizes(prizes, prize.Rarity))
	return Module.getTierChance(Module.getTier(prize.Rarity), isLucky) * share
end

--[[
	Picks what is in one box. Every tier needs at least one prize.
]]
function Module.pickPrize(prizes: { Prize }, random: Random, isLucky: boolean?): Prize
	local tier = Module.pickTier(random:NextNumber(0, 100), isLucky)
	local matches = getTierPrizes(prizes, tier.Name)
	local roll = random:NextNumber(0, getTotalWeight(matches))
	for _, prize in matches do
		roll -= prize.Weight or 1
		if roll < 0 then
			return prize
		end
	end
	return matches[1]
end

return Module
