--!strict

--[[
	What every OPN game pays and charges, in OPN Coins. docs/opn-economy.md explains
	the numbers and lists what each game has to change.
]]

export type Rarity = "Common" | "Uncommon" | "Rare" | "Legendary" | "Mythic" | "Transcendent"
export type Tier = {
	Name: Rarity,
	Chance: number, -- out of 100
	Color: Color3,
	-- Paid when a box holds something its winner already has.
	DuplicateCoins: number,
	-- A pet of this rarity bought directly. Nil when only boxes hold it.
	PetPrice: number?,
}
export type Income = {
	GameId: string,
	Minutes: number, -- an ordinary round, with the wait for the next one
	Ordinary: number, -- coins of an ordinary round, with its wheel spin
	Best: number, -- a round won in first place
}

-- Most common first. Players see these numbers as they are, so the chances must
-- add up to 100.
const TIERS: { Tier } = {
	{
		Name = "Common",
		Chance = 60,
		Color = Color3.fromRGB(196, 202, 214),
		DuplicateCoins = 40,
	},
	{
		Name = "Uncommon",
		Chance = 28,
		Color = Color3.fromRGB(112, 208, 116),
		DuplicateCoins = 80,
	},
	{
		Name = "Rare",
		Chance = 10.5,
		Color = Color3.fromRGB(150, 112, 246),
		DuplicateCoins = 200,
	},
	{
		Name = "Legendary",
		Chance = 1.2,
		Color = Color3.fromRGB(255, 150, 40),
		DuplicateCoins = 600,
		PetPrice = 2500,
	},
	{
		Name = "Mythic",
		Chance = 0.27,
		Color = Color3.fromRGB(70, 226, 255),
		DuplicateCoins = 1500,
		PetPrice = 5500,
	},
	{
		Name = "Transcendent",
		Chance = 0.03,
		Color = Color3.fromRGB(255, 62, 70),
		DuplicateCoins = 4000,
		PetPrice = 10000,
	},
}

const INCOMES: { Income } = {
	{ GameId = "IceCreamMan", Minutes = 5, Ordinary = 100, Best = 280 },
	{ GameId = "DontGetPopped", Minutes = 5, Ordinary = 100, Best = 210 },
	{ GameId = "Scawy", Minutes = 8, Ordinary = 160, Best = 320 },
}

local Module = {}

Module.Tiers = TIERS
Module.Incomes = INCOMES
Module.BoxPrice = 400
-- A sack is a bigger pickup, not a second currency. Each round hides one for
-- somebody, and whoever wins gets one.
Module.SackCoins = 50
-- One quest of each kind a day: quick, longer, and hard.
Module.QuestCoins = { 30, 60, 100 }
-- What an ordinary minute of play pays in every game.
Module.CoinsPerMinute = 20

function Module.getTier(name: string): Tier
	for _, tier in TIERS do
		if tier.Name == name then
			return tier
		end
	end
	error("Unknown rarity")
end

--[[
	Returns the most a box can pay back on average: to somebody who owns everything
	in it.
]]
function Module.getBoxReturn(): number
	local coins = 0
	for _, tier in TIERS do
		coins += tier.DuplicateCoins * tier.Chance / 100
	end
	return coins
end

--[[
	Returns how many ordinary rounds of a game something costs.
]]
function Module.getRounds(price: number, income: Income): number
	return math.ceil(price / income.Ordinary)
end

return Module
