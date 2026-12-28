--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const SkillServerService = require("../SystemPackage/SkillServerService")
const VehicleServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleServerService"
)

const TURBO_RELOAD_SECONDS = 5

local Module = {}

function Module:Init()
	ReplicatedStorage.Remotes.Turbo.OnServerEvent:Connect(function(player: Player)
		local seconds = SkillServerService:GetAmount(player, "Turbo")
		if seconds > 0 and VehicleServerService:UseTurbo(player, seconds, TURBO_RELOAD_SECONDS) then
			local chassis = VehicleServerService:GetChassis()
			if chassis then
				ReplicatedStorage.Remotes.Effect:FireAllClients("Turbo", chassis.Position)
			end
		end
	end)
end

return Module
