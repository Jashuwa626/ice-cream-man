--!strict

--[[
	Lets the people in a scene skip it together: it ends early once all of them
	have held the skip button.
]]

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const SkipRules = require("./SkipRules")

const CHECK_SECONDS = 0.05

local Module = {}

local isOpen = false

--[[
	Starts a scene, which can have several parts. Nobody has skipped it yet.
]]
function Module:Begin()
	for _, player in Players:GetPlayers() do
		player:SetAttribute(SkipRules.SkippedAttribute, nil)
	end
	isOpen = true
end

function Module:End()
	isOpen = false
end

--[[
	Waits through a part of the scene, and returns whether it got skipped.
]]
function Module:WaitAsync(seconds: number, getAudience: () -> { Player }): boolean
	local endsAt = os.clock() + seconds
	while os.clock() < endsAt do
		local votes = {}
		for _, player in getAudience() do
			if player.Parent then
				table.insert(votes, player:GetAttribute(SkipRules.SkippedAttribute) == true)
			end
		end
		if SkipRules.isSkipped(votes) then
			return true
		end
		task.wait(math.min(CHECK_SECONDS, endsAt - os.clock()))
	end
	return false
end

function Module:Init()
	local remote = Instance.new("RemoteEvent")
	remote.Name = SkipRules.RemoteName
	remote.OnServerEvent:Connect(function(player)
		if isOpen then
			player:SetAttribute(SkipRules.SkippedAttribute, true)
		end
	end)
	remote.Parent = ReplicatedStorage
end

return Module
