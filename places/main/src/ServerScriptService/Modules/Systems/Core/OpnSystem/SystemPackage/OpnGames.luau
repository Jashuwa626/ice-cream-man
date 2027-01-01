--!strict

--[[
	Every game of the network and where each one keeps its share of a player's OPN
	Coins and pets. A game only ever writes its own share and reads the others, so
	two games can never overwrite each other.
]]

export type Environment = "staging" | "production"
export type Game = {
	Id: string,
	StagingUniverseId: number,
	ProductionUniverseId: number,
	-- The data store that holds the share, and what its keys start with.
	Store: string,
	KeyPrefix: string,
	-- The fields that lead to the share inside a save.
	Path: { string },
	-- What one of the game's old coins is worth in OPN Coins: as much as the
	-- games it took to earn it. See OpnEconomy.
	OldCoinRate: number,
}

const GAMES: { Game } = {
	{
		Id = "Hub",
		StagingUniverseId = 10797531287,
		ProductionUniverseId = 10797530591,
		Store = "OpnShares",
		KeyPrefix = "",
		Path = {},
		OldCoinRate = 0,
	},
	{
		Id = "IceCreamMan",
		StagingUniverseId = 10796109516,
		ProductionUniverseId = 10796109898,
		Store = "Wallets",
		KeyPrefix = "",
		Path = { "Opn" },
		OldCoinRate = 0.1,
	},
	{
		Id = "DontGetPopped",
		StagingUniverseId = 10797213787,
		ProductionUniverseId = 10797213526,
		Store = "Wallet",
		KeyPrefix = "",
		Path = { "Opn" },
		OldCoinRate = 1,
	},
	{
		Id = "Scawy",
		StagingUniverseId = 10797751841,
		ProductionUniverseId = 10797744119,
		Store = "PlayerData",
		KeyPrefix = "Player_",
		Path = { "Data", "Opn" },
		OldCoinRate = 0.6,
	},
}

local Module = {}

Module.Games = GAMES

--[[
	Returns the game an experience belongs to and which copy of it that is, or nil
	for one that is neither, such as the one the specs run in.
]]
function Module.find(universeId: number): (Game?, Environment?)
	for _, entry in GAMES do
		if entry.StagingUniverseId == universeId then
			return entry, "staging"
		elseif entry.ProductionUniverseId == universeId then
			return entry, "production"
		end
	end
	return nil, nil
end

--[[
	Returns the other games. Staging copies and live ones never mix, because the
	caller reads them all from one environment.
]]
function Module.getOthers(own: Game): { Game }
	local others = {}
	for _, entry in GAMES do
		if entry ~= own then
			table.insert(others, entry)
		end
	end
	return others
end

function Module.getUniverseId(entry: Game, environment: Environment): number
	return if environment == "production"
		then entry.ProductionUniverseId
		else entry.StagingUniverseId
end

return Module
