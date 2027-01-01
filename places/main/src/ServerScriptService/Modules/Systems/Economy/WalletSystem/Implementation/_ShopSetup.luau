--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const LoadoutCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutCatalog"
)
const LoadoutServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutServerService"
)
const MysteryBoxServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MysteryBoxSystem/SystemPackage/MysteryBoxServerService"
)
const ShopServerService = require("../SystemPackage/ShopServerService")
const VehicleCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleCatalog"
)
const VehicleServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleServerService"
)
const WalletServerService = require("../SystemPackage/WalletServerService")

local Module = {}

local function onShopAction(player: Player, action: unknown, id: unknown)
	-- The only thing that also works in the middle of a game.
	if action == "OpenBox" then
		MysteryBoxServerService:Open(player)
		return
	end
	local activity = player:GetAttribute("Activity")
	if activity ~= "Hub" and activity ~= "Queued" then
		return
	end
	if action == "FreeBox" then
		MysteryBoxServerService:TakeFree(player)
	elseif typeof(id) ~= "string" then
		return
	elseif action == "Coins" then
		ShopServerService:BuyWithCoinsAsync(player, id)
	elseif action == "Robux" then
		ShopServerService:BuyWithRobux(player, id)
	end
end

local function registerItems()
	for _, vehicle in VehicleCatalog.Vehicles do
		ShopServerService:Register({
			Id = vehicle.Id,
			Name = vehicle.Name,
			Price = vehicle.Price,
			Equip = function(player)
				VehicleServerService:Choose(player, vehicle)
			end,
		})
	end
	for _, item in LoadoutCatalog.Items do
		ShopServerService:Register({
			Id = item.Id,
			Name = item.Name,
			Price = item.Price,
			Equip = function(player)
				if item.Kind == "Move" then
					-- A move is always on once it is owned.
					WalletServerService:Tell(player, item.Perk)
				elseif item.Kind == "Pet" then
					WalletServerService:TogglePet(player, item.Id)
				else
					LoadoutServerService:Toggle(player, item)
				end
			end,
		})
	end
end

function Module:Init()
	registerItems()
	ReplicatedStorage.Remotes.Shop.OnServerEvent:Connect(onShopAction)
end

return Module
