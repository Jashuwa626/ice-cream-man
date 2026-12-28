--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const UserInputService = game:GetService("UserInputService")

const RunnerClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerClientService"
)
const TruckTuning = require("./TruckTuning")
const VehicleClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleClientService"
)

local Module = {}

local player = Players.LocalPlayer

local function getPoints(id: string): number
	local points = player:GetAttribute("Skill_" .. id)
	return if typeof(points) == "number" then points else 0
end

function Module:Init()
	VehicleClientService:SetTuner(function(stats)
		return TruckTuning.tune(stats, getPoints)
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject, isHandled: boolean)
		if isHandled then
			return
		end
		local isTurboKey = input.KeyCode == Enum.KeyCode.LeftShift
			or input.KeyCode == Enum.KeyCode.ButtonA
		local isPushKey = input.KeyCode == Enum.KeyCode.V or input.KeyCode == Enum.KeyCode.ButtonY
		if isTurboKey and VehicleClientService:IsDriving() and getPoints("Turbo") > 0 then
			ReplicatedStorage.Remotes.Turbo:FireServer()
		elseif isPushKey and getPoints("BigPush") > 0 then
			RunnerClientService:Act("Push")
		end
	end)
end

return Module
