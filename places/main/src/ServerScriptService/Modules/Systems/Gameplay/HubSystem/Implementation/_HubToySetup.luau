--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const HubBuilder = require("../SystemPackage/HubBuilder")

const SURPRISES = 5
const REST_SECONDS = 1.6

local Module = {}

local pressCount = 0
local readyAt = 0

function Module:Init()
	HubBuilder.onButtonPressed(function()
		local now = os.clock()
		if now < readyAt then
			return
		end
		readyAt = now + REST_SECONDS
		pressCount += 1
		-- They take turns, so pressing again always shows something new.
		ReplicatedStorage.Remotes.HubToy:FireAllClients(pressCount % SURPRISES + 1, pressCount)
	end)
end

return Module
