--!strict

--[[
	Keeps a game's share in a data store of its own, for a game without a save to put
	it in. A game that has one keeps the share there, next to what coins buy.
]]

const DataStoreService = game:GetService("DataStoreService")
const Players = game:GetService("Players")
const RunService = game:GetService("RunService")

const OpnGames = require("./OpnGames")
const OpnServerService = require("./OpnServerService")
const OpnShare = require("./OpnShare")

type Share = OpnShare.Share
export type ShareStore = {
	GetAsync: (self: any, key: string) -> any,
	UpdateAsync: (self: any, key: string, transform: (saved: any) -> any) -> any,
}
export type ChangeResult = OpnShare.Result | "NotSaved"

const RETRY_SECONDS = 6

local Module = {}

local store: ShareStore? = nil
local memory: { [string]: Share? } = {}
local saving = 0

-- Studio and the specs have no saves of their own, so theirs last for one session.
const MEMORY_STORE: ShareStore = {
	GetAsync = function(_: any, key: string): any
		return memory[key]
	end,
	UpdateAsync = function(_: any, key: string, transform: (saved: any) -> any): any
		local changed = transform(memory[key])
		memory[key] = changed or memory[key]
		return changed
	end,
}

--[[
	Sets where shares are kept.
]]
function Module:SetStore(newStore: ShareStore)
	store = newStore
end

--[[
	Reads a player's share. Returns whether that worked.
]]
function Module:LoadAsync(player: Player): boolean
	local source = store or MEMORY_STORE
	-- Reading throws when Roblox's data service is busy or down.
	local hasRead, saved = pcall(function(): any
		return source:GetAsync(tostring(player.UserId))
	end)
	if hasRead then
		OpnServerService:SetOwnShare(player, OpnShare.read(saved))
	end
	return hasRead
end

--[[
	Changes a player's share and saves it in the same step. The change gets the share
	as it is saved right now and returns "Done" to keep what it did. It can run more
	than once, so it must only touch the share.
]]
function Module:ChangeAsync(player: Player, change: (share: Share) -> OpnShare.Result): ChangeResult
	local target = store or MEMORY_STORE
	local result: OpnShare.Result = "Done"
	local latest: Share? = nil
	saving += 1
	-- Writing throws when Roblox's data service is busy or down.
	local hasSaved, problem = pcall(function()
		target:UpdateAsync(tostring(player.UserId), function(saved: any): any
			local share = OpnShare.read(saved)
			result = change(share)
			latest = if result == "Done" then share else OpnShare.read(saved)
			return if result == "Done" then share else nil
		end)
	end)
	saving -= 1
	if not hasSaved then
		warn(`A change to OPN Coins wasn't saved: {problem}`)
		-- It may have got through all the same, and only the save knows.
		task.spawn(function()
			Module:LoadAsync(player)
		end)
		return "NotSaved"
	end
	if latest then
		OpnServerService:SetOwnShare(player, latest)
	end
	return result
end

local function onPlayerAdded(player: Player)
	while player.Parent and not Module:LoadAsync(player) do
		task.wait(RETRY_SECONDS)
	end
end

function Module:Init()
	local entry = OpnGames.find(game.GameId)
	if entry and not RunService:IsStudio() then
		Module:SetStore(DataStoreService:GetDataStore(entry.Store) :: any)
	end
end

--[[
	Starts to load and save for whoever joins. Only for a game whose share is kept
	here.
]]
function Module:Run()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	game:BindToClose(function()
		while saving > 0 do
			task.wait()
		end
	end)
end

return Module
