--!strict

const LoadoutCatalog = require("./LoadoutCatalog")

const ATTRIBUTES = {
	Pet = "PetId",
	Gadget = "GadgetId",
	Move = "MoveId",
	Suit = "SuitId",
	Weapon = "WeaponId",
	Truck = "VehicleId",
}

local Module = {}

--[[
	Equips an item in its slot, or puts it away when it is already equipped.
	Ownership is the caller's to check.
]]
function Module:Toggle(player: Player, item: LoadoutCatalog.Item)
	local attribute = ATTRIBUTES[item.Kind]
	local isEquipped = player:GetAttribute(attribute) == item.Id
	player:SetAttribute(attribute, if isEquipped then nil else item.Id)
end

--[[
	Equips an item in its slot, whatever was there. Ownership is the caller's to
	check.
]]
function Module:Equip(player: Player, item: LoadoutCatalog.Item)
	player:SetAttribute(ATTRIBUTES[item.Kind], item.Id)
end

--[[
	Gives a pet to a character that belongs to no player.
]]
function Module:GivePet(character: Model, pet: LoadoutCatalog.Item)
	character:SetAttribute(ATTRIBUTES.Pet, pet.Id)
	character:AddTag("PetOwner")
end

--[[
	Returns the pet of a player, or of a character without one.
]]
function Module:GetPet(owner: Instance): LoadoutCatalog.Item?
	return LoadoutCatalog.find(owner:GetAttribute(ATTRIBUTES.Pet))
end

function Module:GetGadget(player: Player): LoadoutCatalog.Item?
	return LoadoutCatalog.find(player:GetAttribute(ATTRIBUTES.Gadget))
end

return Module
