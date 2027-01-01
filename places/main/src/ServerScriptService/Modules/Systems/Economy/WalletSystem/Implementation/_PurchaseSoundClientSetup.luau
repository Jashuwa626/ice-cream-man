--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const PurchaseSoundClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/PurchaseSoundClientService"
)

local Module = {}

function Module:Init()
	-- Comes for every purchase that went through: in a screen or at a stand, for coins
	-- or Robux. Also for one that failed, which makes no sound.
	ReplicatedStorage.Remotes.Purchase.OnClientEvent:Connect(function(hasBought: boolean)
		if hasBought then
			PurchaseSoundClientService:Play()
		end
	end)
end

return Module
