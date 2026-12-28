--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const BoxPrizes = require("./BoxPrizes")
const HubServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HubSystem/SystemPackage/HubServerService"
)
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
		AddBox = function(player)
			WalletServerService:AddBox(player)
			WalletServerService:Tell(player, "You got a mystery box!")
		end,
		TakeBox = function(player)
			return WalletServerService:TakeBox(player)
		end,
		Save = function(player)
			WalletServerService:Save(player)
		end,
		OnCutShort = function(player, itemId)
			local item = LoadoutCatalog.find(itemId)
			if item then
				WalletServerService:Tell(player, `Your box had {item.Name}!`)
			end
		end,
		CanOpen = function(player)
			local activity = player:GetAttribute("Activity")
			return activity == "Hub" or activity == "Queued"
		end,
	})
	HubServerService:OnLeaving(function(player)
		MysteryBoxServerService:CutShort(player)
	end)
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
