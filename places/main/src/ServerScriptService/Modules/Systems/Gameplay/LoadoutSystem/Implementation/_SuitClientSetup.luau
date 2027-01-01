--!strict

const Players = game:GetService("Players")

const ImpactClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/EffectsSystem/SystemPackage/ImpactClientService"
)
const RollClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/RollSystem/SystemPackage/RollClientService"
)
const SuitClientService = require("../SystemPackage/SuitClientService")
const playSound = require("@game/ServerScriptService/Modules/Utilities/playSound")

const STOMP_RADIUS = 1.5

local Module = {}

function Module:Init()
	-- Rolls, drawn weapons and opening a box pose the whole body on their own.
	SuitClientService:SetRule(function(character: Model): boolean
		local player = Players:GetPlayerFromCharacter(character)
		return character:GetAttribute("HeldWeapon") == nil
			and not (player and player:GetAttribute("IsOpeningBox"))
			and not RollClientService:IsRolling(character)
	end)
	SuitClientService:OnStomp(function(spot: Vector3)
		playSound("SuitStomp", spot)
		ImpactClientService:Puff(spot, STOMP_RADIUS)
	end)
end

return Module
