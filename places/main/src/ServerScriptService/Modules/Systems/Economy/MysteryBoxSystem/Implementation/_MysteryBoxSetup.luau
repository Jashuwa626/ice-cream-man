--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const BoxPrizes = require("./BoxPrizes")
const LoadoutCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutCatalog"
)
const LoadoutServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutServerService"
)
const MysteryBoxServerService = require("../SystemPackage/MysteryBoxServerService")
const VehicleCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleCatalog"
)
const VehicleServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleServerService"
)
const WalletServerService = require("../../WalletSystem/SystemPackage/WalletServerService")

local Module = {}

function Module:Init()
	MysteryBoxServerService:Configure(BoxPrizes, {
		Owns = function(player, itemId)
			return WalletServerService:Owns(player, itemId)
		end,
		Grant = function(player, itemId)
			WalletServerService:Grant(player, itemId)
		end,
		PayDuplicate = function(player, coins)
			WalletServerService:AddQuietly(player, coins)
		end,
		IsWatchable = function(player)
			local activity = player:GetAttribute("Activity")
			return (activity == "Hub" or activity == "Queued") and player.Character ~= nil
		end,
	})
	ReplicatedStorage.Remotes.Equip.OnServerEvent:Connect(function(player: Player, itemId: unknown)
		local vehicle = VehicleCatalog.find(itemId)
		if vehicle then
			if not vehicle.Price or WalletServerService:Owns(player, vehicle.Id) then
				VehicleServerService:Choose(player, vehicle)
			end
			return
		end
		local item = LoadoutCatalog.find(itemId)
		if not item or item.Kind == "Move" then
			return
		end
		if LoadoutCatalog.isFree(item) or WalletServerService:Owns(player, item.Id) then
			LoadoutServerService:Toggle(player, item)
		end
	end)
end

return Module
