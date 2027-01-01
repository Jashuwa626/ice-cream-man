--!strict

const BoxPage = require("./_BoxPage")
const CoinPage = require("./_CoinPage")
const EquippedItems = require("./EquippedItems")
const ItemPage = require("./_ItemPage")
const TabbedScreen = require("./_TabbedScreen")

type Item = EquippedItems.Item
export type Tab = "Trucks" | "Pets" | "Gear" | "Weapons" | "Boxes" | "Coins"

const TABS = { "Trucks", "Pets", "Gear", "Weapons", "Boxes", "Coins" }
const TAB_KINDS: { [string]: { string }? } = {
	Trucks = { "Truck" },
	Pets = { "Pet" },
	Gear = { "Gadget", "Move", "Suit" },
	Weapons = { "Weapon" },
}

local Module = {}

local function getCost(item: Item): number
	return if item.Price then item.Price.Coins else 0
end

local function getItems(kinds: { string }): { Item }
	local items: { Item } = {}
	for _, item in EquippedItems.Items do
		if table.find(kinds, item.Kind) and not item.IsBoxOnly then
			table.insert(items, item)
		end
	end
	table.sort(items, function(left, right)
		if getCost(left) == getCost(right) then
			return left.Name < right.Name
		end
		return getCost(left) < getCost(right)
	end)
	return items
end

local function fill(page: Frame, tab: string): () -> ()
	local kinds = TAB_KINDS[tab]
	if kinds then
		return ItemPage.build(page, { Items = getItems(kinds) })
	elseif tab == "Boxes" then
		return BoxPage.build(page)
	end
	CoinPage.build(page)
	return function() end
end

--[[
	Opens the shop on one of its tabs.
]]
function Module.open(firstTab: Tab)
	TabbedScreen.open("Shop", "SHOP", TABS, firstTab, fill)
end

return Module
