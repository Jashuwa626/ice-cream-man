--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const BoxRules = require("../SystemPackage/BoxRules")
const EquippedItems = require("./EquippedItems")
const ItemCard = require("./_ItemCard")
const ItemLevelRules = require(
	"@game/ServerScriptService/Modules/Systems/Progression/ItemLevelSystem/SystemPackage/ItemLevelRules"
)
const LevelBadge = require(
	"@game/ServerScriptService/Modules/Systems/Progression/ItemLevelSystem/Implementation/LevelBadge"
)
const ModalPanel = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/ModalPanel"
)
const ShopPanel = require("./ShopPanel")

type Item = EquippedItems.Item
type Category = {
	Name: string,
	Kind: string,
	ShopTab: ShopPanel.Tab,
}

const PANEL_SIZE = Vector2.new(720, 400)
const PANEL_COLOR = Color3.fromRGB(52, 36, 48)
const TAB_COLOR = Color3.fromRGB(78, 58, 78)
const CREAM = Color3.fromRGB(255, 250, 240)
const FAINT = Color3.fromRGB(214, 202, 214)
const GREEN = Color3.fromRGB(150, 240, 150)
const GOLD = Color3.fromRGB(255, 205, 84)
const TABS_FROM = 146
const TAB_SIZE = Vector2.new(94, 46)
const TAB_GAP = 6

const CATEGORIES: { Category } = {
	{ Name = "Trucks", Kind = "Truck", ShopTab = "Trucks" },
	{ Name = "Pets", Kind = "Pet", ShopTab = "Pets" },
	{ Name = "Suits", Kind = "Suit", ShopTab = "Gear" },
	{ Name = "Gear", Kind = "Gadget", ShopTab = "Gear" },
	{ Name = "Moves", Kind = "Move", ShopTab = "Gear" },
}

local Module = {}

local player = Players.LocalPlayer
local lastCategory = CATEGORIES[1]

local function getOwned(kind: string): { Item }
	local items: { Item } = {}
	for _, item in EquippedItems.Items do
		if item.Kind == kind and EquippedItems.isOwned(player, item) then
			table.insert(items, item)
		end
	end
	return items
end

-- The rarest come first. Equipping never moves a card out from under a finger.
local function getOrder(item: Item): number
	for index, tier in BoxRules.Tiers do
		if tier.Name == item.Rarity then
			return -index
		end
	end
	return 0
end

-- A green outline marks what is equipped, along with the word.
local function refreshCard(card: Instance, item: Item)
	local isOn = EquippedItems.isEquipped(player, item)
	local detail = card:FindFirstChild("Detail")
	if detail and detail:IsA("TextLabel") then
		detail.Text = if isOn then "On" else ""
		detail.TextColor3 = GREEN
	end
	local outline = card:FindFirstChild("Outline")
	if outline and outline:IsA("UIStroke") then
		outline.Enabled = isOn
	end
end

local function addButton(parent: Instance, text: string, size: Vector2): TextButton
	local button = Instance.new("TextButton")
	button.Name = text
	button.Text = text
	button.Font = Enum.Font.FredokaOne
	button.TextSize = 18
	button.BorderSizePixel = 0
	button.Size = UDim2.fromOffset(size.X, size.Y)
	ItemCard.addCorner(button, 12)
	button.Parent = parent
	return button
end

local function addEmptyPage(category: Category, page: Frame)
	ItemCard.addText(
		page,
		`No {string.lower(category.Name)} yet`,
		24,
		UDim2.new(0, 0, 0.5, -60),
		UDim2.new(1, 0, 0, 30),
		FAINT
	)
	local shop = addButton(page, "Go to shop", Vector2.new(180, 50))
	shop.AnchorPoint = Vector2.new(0.5, 0)
	shop.Position = UDim2.new(0.5, 0, 0.5, -14)
	shop.BackgroundColor3 = GOLD
	shop.TextColor3 = PANEL_COLOR
	shop.Activated:Connect(function()
		ShopPanel.open(category.ShopTab)
	end)
end

local function addCards(items: { Item }, page: Frame)
	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Size = UDim2.fromScale(1, 1)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.ScrollBarThickness = 8
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(158, 146)
	grid.CellPadding = UDim2.fromOffset(12, 12)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = list
	-- Room for the outlines, which the list would cut off at its edges.
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 4)
	padding.PaddingLeft = UDim.new(0, 4)
	padding.PaddingBottom = UDim.new(0, 4)
	padding.Parent = list
	list.Parent = page

	local cards: { [Item]: TextButton } = {}
	local refreshLevels: { () -> () } = {}
	for _, item in items do
		local card = ItemCard.build(item, "", list)
		card.LayoutOrder = getOrder(item)
		local outline = Instance.new("UIStroke")
		outline.Name = "Outline"
		outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		outline.Color = GREEN
		outline.Thickness = 3
		outline.Parent = card
		refreshCard(card, item)
		card.Activated:Connect(function()
			if item.Kind ~= "Move" then
				ReplicatedStorage.Remotes.Equip:FireServer(item.Id)
			end
		end)
		if ItemLevelRules.canLevel(item.Kind) then
			table.insert(refreshLevels, LevelBadge.add(item.Id, card))
		end
		cards[item] = card
	end
	local connection = player.AttributeChanged:Connect(function()
		for item, card in cards do
			refreshCard(card, item)
		end
		for _, refreshLevel in refreshLevels do
			refreshLevel()
		end
	end)
	list.Destroying:Connect(function()
		connection:Disconnect()
	end)
end

--[[
	Shows what a player owns, one kind at a time. What is still to get is in the
	shop, chances included.
]]
function Module.toggle()
	if ModalPanel.isOpen("Collection") then
		ModalPanel.close()
		return
	end
	local panel = ModalPanel.open("Collection", "My stuff", PANEL_SIZE)
	local tabs: { [Category]: TextButton } = {}
	local page: Frame? = nil

	local function show(category: Category)
		lastCategory = category
		for other, tab in tabs do
			local isOpen = other == category
			tab.BackgroundColor3 = if isOpen then CREAM else TAB_COLOR
			tab.TextColor3 = if isOpen then PANEL_COLOR else CREAM
		end
		if page then
			page:Destroy()
		end
		local newPage = Instance.new("Frame")
		newPage.Name = "Page"
		newPage.BackgroundTransparency = 1
		newPage.Position = UDim2.fromOffset(18, 68)
		newPage.Size = UDim2.new(1, -30, 1, -80)
		newPage.Parent = panel
		page = newPage
		local items = getOwned(category.Kind)
		if #items > 0 then
			addCards(items, newPage)
		else
			addEmptyPage(category, newPage)
		end
	end
	for index, category in CATEGORIES do
		local tab = addButton(panel, category.Name, TAB_SIZE)
		tab.Position = UDim2.fromOffset(TABS_FROM + (index - 1) * (TAB_SIZE.X + TAB_GAP), 8)
		tab.Activated:Connect(function()
			show(category)
		end)
		tabs[category] = tab
	end
	show(lastCategory)
end

return Module
