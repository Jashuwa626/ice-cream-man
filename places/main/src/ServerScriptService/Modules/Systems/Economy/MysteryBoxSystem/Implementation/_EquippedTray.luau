--!strict

const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const TweenService = game:GetService("TweenService")

const EquippedItems = require("./EquippedItems")
const HudView = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/HudView"
)
const ItemCard = require("./_ItemCard")
const LoadoutPanel = require("./LoadoutPanel")

type Tile = {
	Kind: string,
	Frame: Frame,
	Stroke: UIStroke,
	Scale: UIScale,
	ShownId: string?,
	Picture: GuiObject?,
	Label: TextLabel,
}

-- The gadget has its own place in the hotbar.
const KINDS = { "Suit", "Weapon", "Truck", "Pet", "Move" }
const TILE_SIZE = 64
const PANEL_COLOR = Color3.fromRGB(52, 36, 48)
const GOLD = Color3.fromRGB(255, 205, 84)
const CREAM = Color3.fromRGB(255, 250, 240)
const EDGE_TRANSPARENCY = 0.65
const GLOW_SECONDS = 3
const PICTURE_RETRY_SECONDS = 1
const OFF_TRANSPARENCY = 0.5

local Module = {}

local player = Players.LocalPlayer

local function addTile(kind: string, order: number, parent: Instance): Tile
	local frame = Instance.new("Frame")
	frame.Name = kind
	frame.LayoutOrder = order
	frame.Size = UDim2.fromOffset(TILE_SIZE, TILE_SIZE)
	frame.BackgroundColor3 = PANEL_COLOR
	frame.BackgroundTransparency = 0.25
	frame.BorderSizePixel = 0
	ItemCard.addCorner(frame, 14)
	local stroke = Instance.new("UIStroke")
	stroke.Color = CREAM
	stroke.Thickness = 1.5
	stroke.Transparency = EDGE_TRANSPARENCY
	stroke.Parent = frame
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	local label = ItemCard.addText(frame, kind, 13, UDim2.new(0, 0, 1, -18), UDim2.new(1, 0, 0, 15))
	label.ZIndex = 3
	frame.Parent = parent
	return { Kind = kind, Frame = frame, Stroke = stroke, Scale = scale, Label = label }
end

local function celebrate(tile: Tile)
	tile.Stroke.Color = GOLD
	tile.Stroke.Transparency = 0
	TweenService:Create(
		tile.Stroke,
		TweenInfo.new(GLOW_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Transparency = EDGE_TRANSPARENCY, Color = CREAM }
	):Play()
	if not GuiService.ReducedMotionEnabled then
		tile.Scale.Scale = 1.15
		TweenService:Create(tile.Scale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 })
			:Play()
	end
end

local function drawPicture(tile: Tile, item: EquippedItems.Item)
	if tile.Picture then
		tile.Picture:Destroy()
	end
	local picture = ItemCard.addPicture(item, tile.Frame)
	picture.Position = UDim2.fromOffset(8, 3)
	picture.Size = UDim2.fromOffset(TILE_SIZE - 16, TILE_SIZE - 20)
	tile.Picture = picture
	if not picture.CurrentCamera then
		-- Pictures of trucks copy the hub's displays, which can load later.
		task.delay(PICTURE_RETRY_SECONDS, function()
			if tile.Picture == picture then
				drawPicture(tile, item)
			end
		end)
	end
end

-- A suit comes off after every game, so its tile stays as the button that puts
-- it back on.
local function findOwnedSuit(): EquippedItems.Item?
	for _, item in EquippedItems.Items do
		if item.Kind == "Suit" and EquippedItems.isOwned(player, item) then
			return item
		end
	end
	return nil
end

local function wearSuit()
	local suit = findOwnedSuit()
	if suit then
		ReplicatedStorage.Remotes.Equip:FireServer(suit.Id)
	end
end

local function addButton(tile: Tile, onTapped: () -> ())
	local button = Instance.new("TextButton")
	button.Name = "Button"
	button.Text = ""
	button.BackgroundTransparency = 1
	button.Size = UDim2.fromScale(1, 1)
	button.ZIndex = 4
	button.Activated:Connect(onTapped)
	button.Parent = tile.Frame
end

local function refreshSuit(tile: Tile)
	local suit = findOwnedSuit()
	tile.Frame.Visible = suit ~= nil
	if not suit then
		return
	end
	if tile.ShownId ~= suit.Id then
		tile.ShownId = suit.Id
		drawPicture(tile, suit)
	end
	local isWorn = EquippedItems.isEquipped(player, suit)
	local wasWorn = tile.Label.Text == "Suit on"
	tile.Label.Text = if isWorn then "Suit on" else "Put on"
	tile.Label.TextColor3 = if isWorn then CREAM else GOLD
	local picture = tile.Picture
	if picture and picture:IsA("ViewportFrame") then
		picture.ImageTransparency = if isWorn then 0 else OFF_TRANSPARENCY
	end
	if isWorn and not wasWorn then
		celebrate(tile)
	end
end

local function refresh(tile: Tile, canCelebrate: boolean)
	if tile.Kind == "Suit" then
		refreshSuit(tile)
		return
	end
	local item = EquippedItems.getEquipped(player, tile.Kind)
	tile.Frame.Visible = item ~= nil
	local id = if item then item.Id else nil
	if id == tile.ShownId then
		return
	end
	tile.ShownId = id
	if item then
		drawPicture(tile, item)
		if canCelebrate then
			celebrate(tile)
		end
	end
end

--[[
	Shows the suit, weapon, truck, pet, and move the player has on, in the corner on the
	right. A tile glows when its item changes, so a purchase shows up at once. A tap
	opens the loadout at that kind.
]]
function Module.build(gui: ScreenGui): Frame
	local tray = HudView.createRow("Equipped", gui)
	HudView.fitTownBar(gui, tray)
	-- On a touch screen the bottom corner belongs to the jump button.
	HudView.observeTouch(function(hasTouch)
		tray.AnchorPoint = Vector2.new(1, if hasTouch then 0 else 1)
		tray.Position = if hasTouch then UDim2.new(1, -12, 0, 6) else UDim2.new(1, -12, 1, -12)
	end)
	local tiles: { Tile } = {}
	for order, kind in KINDS do
		local tile = addTile(kind, order, tray)
		table.insert(tiles, tile)
		if kind == "Suit" then
			addButton(tile, wearSuit)
		else
			addButton(tile, function()
				LoadoutPanel.openAt(kind)
			end)
		end
		refresh(tile, false)
	end
	player.AttributeChanged:Connect(function()
		for _, tile in tiles do
			refresh(tile, true)
		end
	end)
	return tray
end

return Module
