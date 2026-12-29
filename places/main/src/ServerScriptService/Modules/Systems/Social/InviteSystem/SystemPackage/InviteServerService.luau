--!strict

const DataStoreService = game:GetService("DataStoreService")
const Players = game:GetService("Players")

const InviteRules = require("./InviteRules")

export type Hooks = {
	-- Whether the player's save has arrived.
	IsLoaded: (player: Player) -> boolean,
	GetMark: (player: Player, id: string) -> number?,
	SetMark: (player: Player, id: string, value: number) -> (),
	Reward: (player: Player, count: number, text: string) -> (),
}

const STORE_NAME = "Invites"
const TRIES = 4
const CHECK_SECONDS = 120

local Module = {}

local hooks: Hooks? = nil
-- Stands in for the store in a place that is not published.
local unsaved: { [string]: unknown } = {}

function Module:Configure(newHooks: Hooks)
	hooks = newHooks
end

local function waitForSaveAsync(current: Hooks, player: Player): boolean
	while player.Parent and not current.IsLoaded(player) do
		task.wait(0.5)
	end
	return player.Parent ~= nil
end

local function readAsync(hostId: number): unknown
	local key = tostring(hostId)
	if game.GameId == 0 then
		return unsaved[key]
	end
	-- Reading throws when Roblox's data service is busy or down.
	local hasRead, saved = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME):GetAsync(key)
	end)
	return if hasRead then saved else nil
end

-- Returns the host's friends with this one among them, or nil when it is not stored.
local function addFriendAsync(hostId: number, friendId: number): unknown
	local key = tostring(hostId)
	if game.GameId == 0 then
		unsaved[key] = InviteRules.addFriend(unsaved[key], friendId)
		return unsaved[key]
	end
	for try = 1, TRIES do
		-- Writing throws when Roblox's data service is busy or down.
		local hasSaved, saved = pcall(function()
			return DataStoreService:GetDataStore(STORE_NAME):UpdateAsync(key, function(old: any)
				return InviteRules.addFriend(old, friendId)
			end)
		end)
		if hasSaved then
			return saved
		end
		task.wait(try)
	end
	return nil
end

local function payHost(current: Hooks, host: Player, friends: unknown)
	if not host.Parent or not current.IsLoaded(host) then
		return
	end
	local paid = current.GetMark(host, InviteRules.PaidMark) or 0
	local count = InviteRules.countUnpaid(friends, paid)
	if count > 0 then
		current.SetMark(host, InviteRules.PaidMark, paid + count)
		current.Reward(host, count, "Your friend came to play!")
	end
end

--[[
	Rewards a player who came by an invite, and whoever sent it. A host who is
	somewhere else gets theirs the next time they are looked up.
]]
function Module:WelcomeAsync(player: Player, hostId: unknown)
	local current = hooks
	assert(current, "Configure must run before WelcomeAsync")
	if not waitForSaveAsync(current, player) then
		return
	end
	local mark = current.GetMark(player, InviteRules.GuestMark)
	local realHostId = InviteRules.readHost(player.UserId, hostId, mark)
	if not realHostId then
		return
	end
	-- Stored first. Without the mark, the next invite can try again.
	local friends = addFriendAsync(realHostId, player.UserId)
	if not friends or not player.Parent then
		return
	end
	if not current.GetMark(player, InviteRules.GuestMark) then
		current.SetMark(player, InviteRules.GuestMark, os.time())
		current.Reward(player, 1, "Welcome! A gift for coming")
	end
	local host = Players:GetPlayerByUserId(realHostId)
	if host then
		payHost(current, host, friends)
	end
end

local function onPlayerAddedAsync(player: Player)
	local current = hooks
	assert(current, "Configure must run before Start")
	-- Roblox fills this in for every kind of invite. Its type does not list it yet.
	local joinData: any = player:GetJoinData()
	task.spawn(Module.WelcomeAsync, Module, player, joinData.ReferredByPlayerId)
	while waitForSaveAsync(current, player) do
		payHost(current, player, readAsync(player.UserId))
		task.wait(CHECK_SECONDS)
	end
end

function Module:Start()
	Players.PlayerAdded:Connect(onPlayerAddedAsync)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAddedAsync, player)
	end
end

return Module
