--!strict

const LoadoutCatalog = require("../SystemPackage/LoadoutCatalog")

type Kind = "Pet" | "Gadget" | "Weapon"

local Module = {}

local function findFree(kind: Kind): LoadoutCatalog.Item?
	for _, item in LoadoutCatalog.Items do
		if item.Kind == kind and LoadoutCatalog.isFree(item) then
			return item
		end
	end
	return nil
end

--[[
	Returns what somebody who joins has in a slot: what they had last time, or the
	free item when they never touched the slot. An empty slot stays empty, and an
	item they do not own is replaced by the free one.
]]
function Module.pick(
	kind: Kind,
	savedId: string?,
	isOwned: (id: string) -> boolean
): LoadoutCatalog.Item?
	if savedId == "" then
		return nil
	end
	local item = LoadoutCatalog.find(savedId)
	if item and item.Kind == kind and (LoadoutCatalog.isFree(item) or isOwned(item.Id)) then
		return item
	end
	return findFree(kind)
end

return Module
