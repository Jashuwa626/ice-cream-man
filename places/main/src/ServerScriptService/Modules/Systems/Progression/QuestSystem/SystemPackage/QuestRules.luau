--!strict

const OpnEconomy =
	require("@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/OpnEconomy")

-- What players do that a quest can count.
export type Deed = "Haven" | "Coin" | "Top" | "Game" | "Knockout" | "Win"

export type Quest = {
	Id: string, -- in saved data, so it has to stay
	Text: string,
	Deed: Deed,
	Goal: number,
	Coins: number,
}

const DAY_SECONDS = 24 * 60 * 60
-- Saves keep one number for each quest: the day, then how much is done in the
-- last three digits. The larger of two is always the newer one.
const MOST_DONE = 1000
const REWARDS = OpnEconomy.QuestCoins

-- Each day has one quest from each list: quick, longer, and hard.
const LISTS: { { Quest } } = {
	{
		{ Id = "Games2", Text = "Play 2 games", Deed = "Game", Goal = 2, Coins = REWARDS[1] },
		{
			Id = "Havens4",
			Text = "Reach 4 safe havens",
			Deed = "Haven",
			Goal = 4,
			Coins = REWARDS[1],
		},
		{
			Id = "Coins15",
			Text = "Pick up 15 OPN Coins on a hill",
			Deed = "Coin",
			Goal = 15,
			Coins = REWARDS[1],
		},
	},
	{
		{
			Id = "Top1",
			Text = "Reach the top of a hill",
			Deed = "Top",
			Goal = 1,
			Coins = REWARDS[2],
		},
		{
			Id = "Havens10",
			Text = "Reach 10 safe havens",
			Deed = "Haven",
			Goal = 10,
			Coins = REWARDS[2],
		},
		{
			Id = "Coins40",
			Text = "Pick up 40 OPN Coins on a hill",
			Deed = "Coin",
			Goal = 40,
			Coins = REWARDS[2],
		},
		{ Id = "Games4", Text = "Play 4 games", Deed = "Game", Goal = 4, Coins = REWARDS[2] },
	},
	{
		{ Id = "Win1", Text = "Win a game", Deed = "Win", Goal = 1, Coins = REWARDS[3] },
		{ Id = "Top3", Text = "Reach the top 3 times", Deed = "Top", Goal = 3, Coins = REWARDS[3] },
		{
			Id = "Knockouts4",
			Text = "Scoop 4 runners as the driver",
			Deed = "Knockout",
			Goal = 4,
			Coins = REWARDS[3],
		},
		{
			Id = "Havens20",
			Text = "Reach 20 safe havens",
			Deed = "Haven",
			Goal = 20,
			Coins = REWARDS[3],
		},
		{ Id = "Win2", Text = "Win 2 games", Deed = "Win", Goal = 2, Coins = REWARDS[3] },
	},
}

local Module = {}

Module.Lists = LISTS

--[[
	Returns the number of the day a Unix time falls on. Days start at midnight UTC
	everywhere.
]]
function Module.getDay(now: number): number
	return now // DAY_SECONDS
end

--[[
	Returns how many seconds are left until the quests change.
]]
function Module.getSecondsLeft(now: number): number
	return DAY_SECONDS - now % DAY_SECONDS
end

--[[
	Returns the quests of a day, the same for every player. None of them was there
	the day before.
]]
function Module.getQuests(day: number): { Quest }
	local quests = {}
	for _, list in LISTS do
		table.insert(quests, list[day % #list + 1])
	end
	return quests
end

--[[
	Returns the name a wallet keeps a quest's mark under.
]]
function Module.getMarkName(quest: Quest): string
	return "Quest_" .. quest.Id
end

--[[
	Turns what a player has done of a quest into a mark.
]]
function Module.toMark(day: number, done: number): number
	return day * MOST_DONE + math.min(done, MOST_DONE - 1)
end

--[[
	Returns how much of a quest is done. A mark from another day counts for
	nothing.
]]
function Module.getDone(quest: Quest, mark: unknown, day: number): number
	if typeof(mark) ~= "number" or mark // MOST_DONE ~= day then
		return 0
	end
	return math.min(mark % MOST_DONE, quest.Goal)
end

return Module
