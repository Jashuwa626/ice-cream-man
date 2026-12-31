--!strict

--[[
	Once a newer version of the game is out, asks whoever is in this old server's
	lobby to come back through OPN Hub. A match that is going on is left alone.

	The publish job tells Roblox to close old servers (tools/ci/restart-servers.sh),
	and Roblox then tells each of them, stops sending players there, and closes it
	when its time is up.
]]

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const NetworkPortalRules = require("./NetworkPortalRules")
const NetworkPortalServerService = require("./NetworkPortalServerService")

const CHECK_SECONDS = 0.25
-- How long somebody has to read the message before they leave either way.
const READ_SECONDS = 5

local isPending = false
-- When each player who sees the message leaves, or never once that was tried.
local deadlines: { [Player]: number? } = {}

local function setDeadline(player: Player, deadline: number?)
	deadlines[player] = deadline
	player:SetAttribute(
		NetworkPortalRules.UpdateLeavesAtAttribute,
		if deadline ~= math.huge then deadline else nil
	)
end

local function updateNotice(player: Player, isTold: boolean)
	player:SetAttribute(NetworkPortalRules.UpdateAttribute, if isTold then true else nil)
	if not isTold then
		setDeadline(player, nil)
		return
	end
	local now = workspace:GetServerTimeNow()
	local deadline = deadlines[player]
	if not deadline then
		setDeadline(player, now + READ_SECONDS)
	elseif now >= deadline then
		setDeadline(player, math.huge)
		NetworkPortalServerService:SendToHub(player)
	end
end

local Module = {}

--[[
	Whether a newer version is out, so no new match should start here.
]]
function Module:IsPending(): boolean
	return isPending
end

--[[
	Starts telling players. Roblox's own signal does this on a live server, and
	Studio never gets one, so a test calls it.
]]
function Module:Announce()
	isPending = true
end

--[[
	Shows the message to the players this says are free to go, which means in the
	lobby and not in a match. They leave when they press OK, or after a few seconds.
]]
function Module:Watch(isFree: (player: Player) -> boolean)
	local remote = Instance.new("RemoteEvent")
	remote.Name = NetworkPortalRules.AcceptUpdateRemote
	remote.OnServerEvent:Connect(function(player: Player)
		if isPending and isFree(player) then
			NetworkPortalServerService:SendToHub(player)
		end
	end)
	remote.Parent = ReplicatedStorage

	game.ServerRestartScheduled:Connect(function(_, source)
		-- Roblox restarts servers for its own upkeep too, which is no update.
		if source == Enum.CloseReason.DeveloperUpdate then
			Module:Announce()
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		deadlines[player] = nil
	end)
	task.spawn(function()
		while true do
			for _, player in Players:GetPlayers() do
				updateNotice(player, isPending and isFree(player))
			end
			task.wait(CHECK_SECONDS)
		end
	end)
end

return Module
