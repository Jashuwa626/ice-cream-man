--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const WheelServerService = require("../SystemPackage/WheelServerService")

local Module = {}

function Module:Init()
	ReplicatedStorage.Remotes.Wheel.OnServerEvent:Connect(function(player: Player)
		local activity = player:GetAttribute("Activity")
		if activity == "Hub" or activity == "Queued" then
			WheelServerService:Spin(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		WheelServerService:Forget(player)
	end)
end

return Module
