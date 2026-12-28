--!strict

const LeaderboardTypes = require("./LeaderboardTypes")

type Entry = LeaderboardTypes.Entry

--[[
	Merges saved scores with the scores of players in this server, best first.
	A player in both keeps the higher score, since saves lag behind play.
]]
local function rankEntries(saved: { Entry }, live: { Entry }, limit: number): { Entry }
	local best: { [number]: Entry } = {}
	for _, list in { saved, live } do
		for _, entry in list do
			local known: Entry? = best[entry.UserId]
			if entry.Score > 0 and (not known or entry.Score > known.Score) then
				best[entry.UserId] = entry
			end
		end
	end
	local ranked: { Entry } = {}
	for _, entry in best do
		table.insert(ranked, entry)
	end
	table.sort(ranked, function(first: Entry, second: Entry): boolean
		if first.Score == second.Score then
			return first.UserId < second.UserId
		end
		return first.Score > second.Score
	end)
	for index = #ranked, limit + 1, -1 do
		table.remove(ranked, index)
	end
	return ranked
end

return rankEntries
