--!strict

const Players = game:GetService("Players")

const BoxRules = require("../SystemPackage/BoxRules")
const EquippedItems = require("./EquippedItems")
const ItemPage = require("./_ItemPage")
const ModalPanel = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/ModalPanel"
)
const ShopPanel = require("./ShopPanel")
const TabbedScreen = require("./_TabbedScreen")

type Item = EquippedItems.Item

const TABS = { "Trucks", "Pets", "Gear", "Weapons" }
const KIND_TABS: { [string]: string? } = {
	Truck = "Trucks",
	Pet = "Pets",
	Gadget = "Gear",
	Move = "Gear",
	Suit = "Gear",
	Weapon = "Weapons",
}

local Module = {}

local player = Players.LocalPlayer
local lastTab: string = "Trucks"

-- The rarest come first. Equipping never moves a row out from under a finger.
local function getOrder(item: Item): number
	for index, tier in BoxRules.Tiers do
		if tier.Name == item.Rarity then
			return -index
		end
	end
	return 0
end

local function getOwned(tab: string): { Item }
	local items: { Item } = {}
	for _, item in EquippedItems.Items do
		if KIND_TABS[item.Kind] == tab and EquippedItems.isOwned(player, item) then
			table.insert(items, item)
		end
	end
	table.sort(items, function(left, right)
		if getOrder(left) == getOrder(right) then
			return left.Name < right.Name
		end
		return getOrder(left) < getOrder(right)
	end)
	return items
end

local function fill(page: Frame, tab: string): () -> ()
	lastTab = tab
	return ItemPage.build(page, {
		Items = getOwned(tab),
		IsLoadout = true,
		More = {
			Name = "Get more",
			Note = "See what the shop has",
			Button = "TO THE SHOP",
			OnPicked = function()
				ShopPanel.open(tab :: any)
			end,
		},
	})
end

--[[
	Shows what the player owns and what of it comes along into a game.
]]
function Module.toggle()
	if ModalPanel.isOpen("Loadout") then
		ModalPanel.close()
		return
	end
	TabbedScreen.open("Loadout", "LOADOUT", TABS, lastTab, fill)
end

--[[
	Opens the screen with one kind's tab picked.
]]
function Module.openAt(kind: string)
	lastTab = KIND_TABS[kind] or lastTab
	ModalPanel.close()
	Module.toggle()
end

return Module
