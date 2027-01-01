--!strict

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const ItemLevelRules = require("../SystemPackage/ItemLevelRules")
const ItemLevelServerService = require("../SystemPackage/ItemLevelServerService")
const LoadoutCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutCatalog"
)
const VehicleCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleCatalog"
)
const WalletServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WalletSystem/SystemPackage/WalletServerService"
)

local Module = {}

local function findOwned(player: Player, id: unknown): string?
	local vehicle = VehicleCatalog.find(id)
	if vehicle then
		local isOwned = not vehicle.Price or WalletServerService:Owns(player, vehicle.Id)
		return if isOwned then vehicle.Id else nil
	end
	local item = LoadoutCatalog.find(id)
	if not item or not ItemLevelRules.canLevel(item.Kind) then
		return nil
	end
	local isOwned = LoadoutCatalog.isFree(item) or WalletServerService:Owns(player, item.Id)
	return if isOwned then item.Id else nil
end

function Module:Init()
	ReplicatedStorage.Remotes.ItemLevel.OnServerEvent:Connect(function(player: Player, id: unknown)
		local activity = player:GetAttribute("Activity")
		local itemId = findOwned(player, id)
		if itemId and (activity == "Hub" or activity == "Queued") then
			ItemLevelServerService:LevelUpAsync(player, itemId)
		end
	end)
end

return Module
