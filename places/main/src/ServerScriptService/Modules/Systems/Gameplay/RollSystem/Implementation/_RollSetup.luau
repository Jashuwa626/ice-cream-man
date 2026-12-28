--!strict

const RollServerService = require("../SystemPackage/RollServerService")
const WalletServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WalletSystem/SystemPackage/WalletServerService"
)

const ITEM_ID = "DodgeRoll"

local Module = {}

function Module:Init()
	RollServerService:SetRule(function(player)
		return WalletServerService:Owns(player, ITEM_ID)
	end)
end

return Module
