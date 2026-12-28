--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const BotServerService = require("../SystemPackage/BotServerService")
const MineServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/TrapSystem/SystemPackage/MineServerService"
)
const PickupServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/PickupSystem/SystemPackage/PickupServerService"
)
const RunnerServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RunnerSystem/SystemPackage/RunnerServerService"
)
const VehicleServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleServerService"
)

local Module = {}

function Module:Init()
	BotServerService:SetWorld({
		AddRunner = function(character)
			return RunnerServerService:Add(character, nil)
		end,
		IsWaiting = function()
			local phase = ReplicatedStorage.RoundState:GetAttribute("Phase")
			return phase ~= "HeadStart" and phase ~= "Live" and phase ~= "Results"
		end,
		HasRockets = function()
			return ReplicatedStorage.RoundState:GetAttribute("HasRockets") == true
		end,
		GetRunners = function()
			return RunnerServerService:GetAlive() :: { any }
		end,
		GetChassis = function()
			return VehicleServerService:GetChassis()
		end,
		GetTarget = function()
			return VehicleServerService:GetWalkingRoot() or VehicleServerService:GetChassis()
		end,
		GetWires = function()
			return MineServerService:GetArmed()
		end,
		FindPickup = function(kind)
			return PickupServerService:FindAvailable(kind)
		end,
		IsPowered = function(runner)
			return RunnerServerService:IsPowered(runner :: any)
		end,
		Act = function(runner, action, direction)
			RunnerServerService:Act(runner :: any, action, direction)
		end,
		ResetTruck = function()
			VehicleServerService:Reset()
		end,
	})
end

return Module
