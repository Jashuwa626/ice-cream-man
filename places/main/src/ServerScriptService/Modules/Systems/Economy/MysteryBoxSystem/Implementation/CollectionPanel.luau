--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const BoxRules = require("../SystemPackage/BoxRules")
const EquippedItems = require("./EquippedItems")
const ItemCard = require("./_ItemCard")
const ModalPanel = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/ModalPanel"
)
const formatNumber = require("@game/ServerScriptService/Modules/Utilities/formatNumber")

type Item = EquippedItems.Item

const PANEL_SIZE = Vector2.new(720, 400)
const GREEN = Color3.fromRGB(150, 240, 150)
const LOCKED_SHADE = 0.55

local Module = {}

local player = Players.LocalPlayer

local function hasItem(item: Item): boolean
	return EquippedItems.isOwned(player, item)
end

local function getLine(item: Item): string
	if hasItem(item) then
		if item.Kind == "Move" then
			return "Always on"
		end
		return if EquippedItems.isEquipped(player, item) then "Equipped" else "Tap to equip"
	end
	if item.Kind == "Truck" and item.Price then
		return `{formatNumber(item.Price.Coins)} coins`
	end
	return `{item.Rarity} {ItemCard.getChanceText(item) or ""}`
end

local function getOrder(item: Item): number
	if EquippedItems.isEquipped(player, item) then
		return -100
	end
	-- Things to use come first, then the rarest things to win.
	local rank = 0
	for index, tier in BoxRules.Tiers do
		if tier.Name == item.Rarity then
			rank = index
		end
	end
	return (if hasItem(item) then 0 else 100) - rank
end

-- A green outline marks what is equipped, along with the words.
local function refreshCard(card: GuiObject, item: Item)
	local detail = card:FindFirstChild("Detail")
	if detail and detail:IsA("TextLabel") then
		detail.Text = getLine(item)
	end
	local outline = card:FindFirstChild("Outline")
	if outline and outline:IsA("UIStroke") then
		outline.Enabled = EquippedItems.isEquipped(player, item)
	end
end

--[[
	Shows everything a player has and everything a mystery box can hold, with the
	exact chance of each.
]]
function Module.toggle()
	if ModalPanel.isOpen("Collection") then
		ModalPanel.close()
		return
	end
	local panel = ModalPanel.open("Collection", "My stuff", PANEL_SIZE)
	ItemCard.addText(
		panel,
		"Win a game to get a mystery box! The % is your chance.",
		16,
		UDim2.fromOffset(170, 12),
		UDim2.new(1, -260, 0, 38)
	)
	local list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.fromOffset(16, 60)
	list.Size = UDim2.new(1, -24, 1, -72)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.ScrollBarThickness = 10
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(126, 152)
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = list
	-- Room for the outlines, which the list would cut off at its edges.
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 4)
	padding.PaddingLeft = UDim.new(0, 4)
	padding.PaddingBottom = UDim.new(0, 4)
	padding.Parent = list
	list.Parent = panel

	for _, item in EquippedItems.Items do
		local card = ItemCard.build(item, getLine(item), list)
		card.LayoutOrder = getOrder(item)
		local outline = Instance.new("UIStroke")
		outline.Name = "Outline"
		outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		outline.Color = GREEN
		outline.Thickness = 3
		outline.Parent = card
		refreshCard(card, item)
		local picture = card:FindFirstChild("Picture")
		if picture and picture:IsA("ViewportFrame") and not hasItem(item) then
			picture.ImageTransparency = LOCKED_SHADE
		end
		card.Activated:Connect(function()
			if hasItem(item) and item.Kind ~= "Move" then
				ReplicatedStorage.Remotes.Equip:FireServer(item.Id)
			end
		end)
	end
	local connection = player.AttributeChanged:Connect(function()
		for _, item in EquippedItems.Items do
			local card = list:FindFirstChild(item.Id)
			if card and card:IsA("GuiObject") then
				refreshCard(card, item)
			end
		end
	end)
	panel.Destroying:Connect(function()
		connection:Disconnect()
	end)
end

return Module
