--!strict

const LoadoutCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/LoadoutSystem/SystemPackage/LoadoutCatalog"
)
const VehicleCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleCatalog"
)

export type Item = LoadoutCatalog.Item

local Module = {}

local function getAll(): { Item }
	local items: { Item } = {}
	for _, vehicle in VehicleCatalog.Vehicles do
		local item: Item = {
			Id = vehicle.Id,
			Kind = "Truck",
			Name = vehicle.Name,
			Perk = vehicle.Tagline,
			Color = vehicle.TrimColor,
			Price = vehicle.Price,
		}
		table.insert(items, item)
	end
	table.move(LoadoutCatalog.Items, 1, #LoadoutCatalog.Items, #items + 1, items)
	return items
end

-- Everything a player can have, trucks included.
Module.Items = getAll()

function Module.isOwned(player: Instance, item: Item): boolean
	return LoadoutCatalog.isFree(item) or player:GetAttribute("Owns_" .. item.Id) == true
end

function Module.isEquipped(player: Instance, item: Item): boolean
	if item.Kind == "Truck" then
		return (player:GetAttribute("VehicleId") or VehicleCatalog.Default.Id) == item.Id
	elseif item.Kind == "Move" then
		-- A move is always on once it is owned.
		return Module.isOwned(player, item)
	end
	return player:GetAttribute(item.Kind .. "Id") == item.Id
end

function Module.getEquipped(player: Instance, kind: string): Item?
	for _, item in Module.Items do
		if item.Kind == kind and Module.isEquipped(player, item) then
			return item
		end
	end
	return nil
end

return Module
