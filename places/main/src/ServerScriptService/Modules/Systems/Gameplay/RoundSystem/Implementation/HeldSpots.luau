--!strict

const MemoryStoreService = game:GetService("MemoryStoreService")
const Players = game:GetService("Players")
const RunService = game:GetService("RunService")
const TeleportService = game:GetService("TeleportService")

export type Spot = {
	Claim: (player: Player) -> (), -- puts the returning player back
	Expire: () -> (),
}

type HeldSpot = Spot & {
	EndsAt: number,
	SeenAt: number?, -- when the player was back in the server
}

const HOLD_SECONDS = 30
-- Roblox may send a returning player to another server, which then has to pass
-- them on to this one.
const DETOUR_SECONDS = 25
const RECORD_SECONDS = HOLD_SECONDS + DETOUR_SECONDS
-- Saved items load within this long, or the player goes in without them.
const LOAD_SECONDS = 8

--[[
	Keeps places in the match for players who lost their connection.
]]
local Module = {}

local spots: { [number]: HeldSpot? } = {}
local hasRecords = not RunService:IsStudio() and game.PrivateServerId == ""

local function getRecords(): MemoryStoreHashMap
	return MemoryStoreService:GetHashMap("HeldSpots")
end

local function recordAsync(userId: number)
	-- Fails when the store is down, and the spot still works in this server.
	pcall(function()
		getRecords():SetAsync(tostring(userId), { JobId = game.JobId }, RECORD_SECONDS)
	end)
end

local function eraseAsync(userId: number)
	pcall(function()
		getRecords():RemoveAsync(tostring(userId))
	end)
end

local function forget(userId: number)
	spots[userId] = nil
	if hasRecords then
		task.spawn(eraseAsync, userId)
	end
end

-- Waits longer for somebody another server is already sending here.
local function extendAsync(userId: number, spot: HeldSpot)
	local isRead, record = pcall(function()
		return getRecords():GetAsync(tostring(userId))
	end)
	if isRead and record and record.IsComing and spots[userId] == spot then
		spot.EndsAt += DETOUR_SECONDS
	end
end

-- Sends somebody who landed here back to the server that holds their spot.
local function passOnAsync(player: Player)
	local key = tostring(player.UserId)
	local isRead, record = pcall(function()
		return getRecords():GetAsync(key)
	end)
	if not isRead or not record or record.IsComing or record.JobId == game.JobId then
		return
	end
	-- The teleport throws when that server is gone, and they simply play here.
	pcall(function()
		getRecords():SetAsync(key, { JobId = record.JobId, IsComing = true }, RECORD_SECONDS)
		local options = Instance.new("TeleportOptions")
		options.ServerInstanceId = record.JobId
		TeleportService:TeleportAsync(game.PlaceId, { player }, options)
	end)
end

local function isReady(player: Player, spot: HeldSpot): boolean
	local character = player.Character
	if not character or not character:GetAttribute("IsSettled") then
		return false
	end
	local seenAt = spot.SeenAt or os.clock()
	spot.SeenAt = seenAt
	return player:GetAttribute("IsWalletLoaded") == true or os.clock() - seenAt > LOAD_SECONDS
end

function Module.hold(userId: number, spot: Spot)
	local held: HeldSpot = {
		Claim = spot.Claim,
		Expire = spot.Expire,
		EndsAt = os.clock() + HOLD_SECONDS,
		SeenAt = nil,
	}
	spots[userId] = held
	if hasRecords then
		task.spawn(recordAsync, userId)
		task.delay(HOLD_SECONDS - 2, function()
			if spots[userId] == held then
				extendAsync(userId, held)
			end
		end)
	end
end

function Module.isHeld(userId: number): boolean
	return spots[userId] ~= nil
end

-- Lets returning players back in, and gives up on the ones who took too long.
function Module.update()
	for userId, value in table.clone(spots) do
		local spot = value :: HeldSpot
		local player = Players:GetPlayerByUserId(userId)
		if player and isReady(player, spot) then
			forget(userId)
			spot.Claim(player)
		elseif not player and os.clock() >= spot.EndsAt then
			forget(userId)
			spot.Expire()
		end
	end
end

function Module.expire(userId: number)
	local spot = spots[userId]
	if spot then
		forget(userId)
		spot.Expire()
	end
end

function Module.clear()
	for userId in table.clone(spots) do
		forget(userId)
	end
end

function Module.watch()
	if hasRecords then
		Players.PlayerAdded:Connect(passOnAsync)
		for _, player in Players:GetPlayers() do
			task.spawn(passOnAsync, player)
		end
	end
end

return Module
