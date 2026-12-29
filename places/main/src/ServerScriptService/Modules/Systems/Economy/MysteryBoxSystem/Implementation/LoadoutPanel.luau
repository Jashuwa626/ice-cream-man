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
const SongPicker = require("./_SongPicker")
const TruckTuneClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/TruckTuneClientService"
)
const VehicleCatalog = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/VehicleSystem/SystemPackage/VehicleCatalog"
)

type Item = EquippedItems.Item
type Slot = {
	Kind: string,
	ShopTab: ShopPanel.Tab,
}
type SlotView = {
	Button: TextButton,
	Stroke: UIStroke,
	ItemName: TextLabel,
	ShownId: string?,
	Picture: ViewportFrame?,
}

const PANEL_SIZE = Vector2.new(720, 420)
const SLOT_COLOR = Color3.fromRGB(78, 58, 78)
const CREAM = Color3.fromRGB(255, 250, 240)
const FAINT = Color3.fromRGB(214, 202, 214)
const GREEN = Color3.fromRGB(150, 240, 150)
const GOLD = Color3.fromRGB(255, 205, 84)
const SLOT_SIZE = Vector2.new(105, 112)
const SLOT_GAP = 10
const SLOTS_FROM = Vector2.new(20, 66)
const CARD_SIZE = Vector2.new(158, 146)

-- One of each kind goes into a game.
const SLOTS: { Slot } = {
	{ Kind = "Truck", ShopTab = "Trucks" },
	{ Kind = "Pet", ShopTab = "Pets" },
	{ Kind = "Gadget", ShopTab = "Gear" },
	{ Kind = "Weapon", ShopTab = "Weapons" },
	{ Kind = "Suit", ShopTab = "Gear" },
	{ Kind = "Move", ShopTab = "Gear" },
}

local Module = {}

local player = Players.LocalPlayer
local lastSlot = SLOTS[1]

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

-- The last card, so what is still to get is one tap away.
local function addShopCard(slot: Slot, parent: Instance)
	local card = Instance.new("TextButton")
	card.Name = "GetMore"
	card.LayoutOrder = 1
	card.Text = "+\nGet more"
	card.Font = Enum.Font.FredokaOne
	card.TextSize = 22
	card.TextColor3 = GOLD
	card.BackgroundColor3 = SLOT_COLOR
	card.BorderSizePixel = 0
	ItemCard.addCorner(card, 12)
	card.Activated:Connect(function()
		ShopPanel.open(slot.ShopTab)
	end)
	card.Parent = parent
end

local function addCards(slot: Slot, page: Frame)
	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Size = UDim2.fromScale(1, 1)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.ScrollBarThickness = 8
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(CARD_SIZE.X, CARD_SIZE.Y)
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
	for _, item in getOwned(slot.Kind) do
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
	addShopCard(slot, list)
	local songs = if slot.Kind == "Truck" then SongPicker.build(page) else nil
	-- Only the free truck changes its song.
	local function refreshSongs()
		if not songs then
			return
		end
		local truck = EquippedItems.getEquipped(player, "Truck")
		local hasSongs = truck ~= nil and truck.Id == VehicleCatalog.Default.Id
		local top = if hasSongs then SongPicker.Height else 0
		songs.Visible = hasSongs
		list.Position = UDim2.fromOffset(0, top)
		list.Size = UDim2.new(1, 0, 1, -top)
		if not hasSongs then
			TruckTuneClientService:StopPreview()
		end
	end
	refreshSongs()
	local connection = player.AttributeChanged:Connect(function()
		refreshSongs()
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

local function addSlot(slot: Slot, index: number, parent: Instance): SlotView
	local button = Instance.new("TextButton")
	button.Name = slot.Kind
	button.Text = ""
	button.AutoButtonColor = false
	button.BackgroundColor3 = SLOT_COLOR
	button.BorderSizePixel = 0
	button.Position =
		UDim2.fromOffset(SLOTS_FROM.X + (index - 1) * (SLOT_SIZE.X + SLOT_GAP), SLOTS_FROM.Y)
	button.Size = UDim2.fromOffset(SLOT_SIZE.X, SLOT_SIZE.Y)
	ItemCard.addCorner(button, 14)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = GOLD
	stroke.Thickness = 3
	stroke.Parent = button
	ItemCard.addText(button, slot.Kind, 14, UDim2.fromOffset(0, 4), UDim2.new(1, 0, 0, 16), FAINT)
	local itemName =
		ItemCard.addText(button, "", 15, UDim2.new(0, 4, 1, -24), UDim2.new(1, -8, 0, 20))
	itemName.TextTruncate = Enum.TextTruncate.AtEnd
	itemName.TextWrapped = false
	button.Parent = parent
	return { Button = button, Stroke = stroke, ItemName = itemName }
end

local function refreshSlot(slot: Slot, view: SlotView)
	local item = EquippedItems.getEquipped(player, slot.Kind)
	view.ItemName.Text = if item then item.Name else "Empty"
	view.ItemName.TextColor3 = if item then CREAM else FAINT
	local id = if item then item.Id else nil
	if id == view.ShownId then
		return
	end
	view.ShownId = id
	if view.Picture then
		view.Picture:Destroy()
		view.Picture = nil
	end
	if item then
		local picture = ItemCard.addPicture(item, view.Button)
		picture.Position = UDim2.fromOffset(14, 20)
		picture.Size = UDim2.fromOffset(SLOT_SIZE.X - 28, SLOT_SIZE.Y - 44)
		view.Picture = picture
	end
end

--[[
	Shows what comes along into a game, one slot for each kind, and what a player
	owns to put in the open slot.
]]
function Module.toggle()
	if ModalPanel.isOpen("Loadout") then
		ModalPanel.close()
		return
	end
	local panel = ModalPanel.open("Loadout", "Your loadout", PANEL_SIZE)
	local views: { [Slot]: SlotView } = {}
	local page: Frame? = nil

	local function refresh()
		for slot, view in views do
			refreshSlot(slot, view)
		end
	end
	local function show(slot: Slot)
		lastSlot = slot
		for other, view in views do
			view.Stroke.Enabled = other == slot
		end
		if page then
			page:Destroy()
		end
		local newPage = Instance.new("Frame")
		newPage.Name = "Page"
		newPage.BackgroundTransparency = 1
		newPage.Position = UDim2.fromOffset(18, 216)
		newPage.Size = UDim2.new(1, -30, 1, -224)
		newPage.Parent = panel
		page = newPage
		addCards(slot, newPage)
	end
	for index, slot in SLOTS do
		local view = addSlot(slot, index, panel)
		view.Button.Activated:Connect(function()
			show(slot)
		end)
		views[slot] = view
	end
	ItemCard.addText(
		panel,
		"One of each comes with you, plus 3 bananas. Suits last 1 game.",
		15,
		UDim2.fromOffset(20, 186),
		UDim2.new(1, -40, 0, 22),
		FAINT
	)
	refresh()
	show(lastSlot)
	local connection = player.AttributeChanged:Connect(refresh)
	panel.Destroying:Connect(function()
		connection:Disconnect()
	end)
end

--[[
	Opens the panel with one kind's slot picked.
]]
function Module.openAt(kind: string)
	for _, slot in SLOTS do
		if slot.Kind == kind then
			lastSlot = slot
		end
	end
	ModalPanel.close()
	Module.toggle()
end

return Module
