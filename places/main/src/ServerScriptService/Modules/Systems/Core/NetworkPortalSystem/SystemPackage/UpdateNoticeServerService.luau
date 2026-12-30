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

const CHECK_SECONDS = 0.5

local isPending = false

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
	lobby and not in a match.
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
	task.spawn(function()
		while true do
			for _, player in Players:GetPlayers() do
				local isTold = isPending and isFree(player)
				player:SetAttribute(
					NetworkPortalRules.UpdateAttribute,
					if isTold then true else nil
				)
			end
			task.wait(CHECK_SECONDS)
		end
	end)
end

return Module
