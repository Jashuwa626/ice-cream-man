--!strict

const InviteRules = require("../SystemPackage/InviteRules")
const InviteServerService = require("../SystemPackage/InviteServerService")
const WalletServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WalletSystem/SystemPackage/WalletServerService"
)

local Module = {}

function Module:Init()
	InviteServerService:Configure({
		IsLoaded = function(player)
			return WalletServerService:IsLoaded(player)
		end,
		GetMark = function(player, id)
			return WalletServerService:GetMark(player, id)
		end,
		SetMark = function(player, id, value)
			WalletServerService:SetMark(player, id, value)
		end,
		Reward = function(player, count, text)
			WalletServerService:Award(player, InviteRules.Coins * count, text)
			-- These save too, so they come last.
			for _ = 1, count do
				WalletServerService:AddBox(player)
			end
			WalletServerService:Tell(
				player,
				if count == 1 then "You got a mystery box!" else `You got {count} mystery boxes!`
			)
		end,
	})
end

return Module
