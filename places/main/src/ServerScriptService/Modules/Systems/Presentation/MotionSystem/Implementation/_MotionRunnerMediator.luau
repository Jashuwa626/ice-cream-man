--!strict

const BodyMotionClientService = require("../SystemPackage/BodyMotionClientService")
const RollClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RollSystem/SystemPackage/RollClientService"
)

local Module = {}

function Module:Init()
	-- Rolls, drawn weapons and the sumo suit pose the whole body on their own.
	BodyMotionClientService:SetRule(function(character: Model): boolean
		return character:GetAttribute("HeldWeapon") == nil
			and character:FindFirstChild("SumoSuit") == nil
			and not RollClientService:IsRolling(character)
	end)
end

return Module
