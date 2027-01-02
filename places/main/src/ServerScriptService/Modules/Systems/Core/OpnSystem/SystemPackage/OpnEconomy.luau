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
	-- A pet of this rarity bought directly.
	PetPrice: number,
}
-- What an ordinary round pays, and the most a part of it can. Nobody earns past the
-- caps, however good they are or whatever they find.
export type Income = {
	GameId: string,
	Minutes: number, -- an ordinary round
	Participation: number, -- for taking part, by the minute
	Objective: number, -- for coins picked up and the game's goals
	Performance: number, -- for the place and for winning
	ObjectiveCap: number,
	PerformanceCap: number,
}

-- Most common first. Players see these numbers as they are, so the chances must
-- add up to 100.
const TIERS: { Tier } = {
	{
		Name = "Common",
		Chance = 60,
		Color = Color3.fromRGB(196, 202, 214),
		DuplicateCoins = 20,
		PetPrice = 750,
	},
	{
		Name = "Uncommon",
		Chance = 28,
		Color = Color3.fromRGB(112, 208, 116),
		DuplicateCoins = 40,
		PetPrice = 2000,
	},
	{
		Name = "Rare",
		Chance = 10.5,
		Color = Color3.fromRGB(150, 112, 246),
		DuplicateCoins = 100,
		PetPrice = 5000,
	},
	{
		Name = "Legendary",
		Chance = 1.2,
		Color = Color3.fromRGB(255, 150, 40),
		DuplicateCoins = 300,
		PetPrice = 10000,
	},
	{
		Name = "Mythic",
		Chance = 0.27,
		Color = Color3.fromRGB(70, 226, 255),
		DuplicateCoins = 750,
		PetPrice = 20000,
	},
	{
		Name = "Transcendent",
		Chance = 0.03,
		Color = Color3.fromRGB(255, 62, 70),
		DuplicateCoins = 1500,
		PetPrice = 40000,
	},
}

const INCOMES: { Income } = {
	{
		GameId = "IceCreamMan",
		Minutes = 5,
		Participation = 50,
		Objective = 40,
		Performance = 35,
		ObjectiveCap = 60,
		PerformanceCap = 52,
	},
	{
		GameId = "DontGetPopped",
		Minutes = 4,
		Participation = 40,
		Objective = 32,
		Performance = 28,
		ObjectiveCap = 48,
		PerformanceCap = 42,
	},
	{
		GameId = "Scawy",
		Minutes = 9,
		Participation = 90,
		Objective = 72,
		Performance = 63,
		ObjectiveCap = 108,
		PerformanceCap = 95,
	},
}

local Module = {}

Module.Tiers = TIERS
Module.Incomes = INCOMES
-- A sack is a bigger pickup, not a second currency. Each round hides one.
Module.SackCoins = 25
-- One quest of each kind a day: quick, longer, and hard.
Module.QuestCoins = { 30, 50, 70 }
-- All quests of a day pay this much at most, however many games they were done in.
Module.DailyQuestCoins = 150
-- For the first round somebody finishes in any game, once.
Module.WelcomeCoins = 250
-- Boxes are never sold. A finished round gives one, this long after the last.
Module.BoxSeconds = 1800
-- What an ordinary minute of play pays in every game.
Module.CoinsPerMinute = 25
Module.ParticipationPerMinute = 10

function Module.getTier(name: string): Tier
	for _, tier in TIERS do
		if tier.Name == name then
			return tier
		end
	end
	error("Unknown rarity")
end

function Module.getIncome(gameId: string): Income
	for _, income in INCOMES do
		if income.GameId == gameId then
			return income
		end
	end
	error("Unknown game")
end

--[[
	Returns what an ordinary round pays, all parts together.
]]
function Module.getOrdinary(income: Income): number
	return income.Participation + income.Objective + income.Performance
end

--[[
	Returns what taking part pays for the seconds somebody really played. A round that
	drags on stops paying at twice its usual length.
]]
function Module.getParticipation(income: Income, seconds: number): number
	local minutes = math.clamp(seconds / 60, 0, income.Minutes * 2)
	return math.round(minutes * Module.ParticipationPerMinute)
end

--[[
	Returns how much of some coins still fits under a cap, after what was paid before.
]]
function Module.fitUnder(cap: number, paid: number, coins: number): number
	return math.clamp(coins, 0, math.max(cap - paid, 0))
end

--[[
	Returns the most a box can pay on average: to somebody who owns everything in it.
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
	return math.ceil(price / Module.getOrdinary(income))
end

return Module
