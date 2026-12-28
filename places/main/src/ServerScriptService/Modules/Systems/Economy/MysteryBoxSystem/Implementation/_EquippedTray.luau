--!strict

const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")
const TweenService = game:GetService("TweenService")

const EquippedItems = require("./EquippedItems")
const HudView = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/HudSystem/SystemPackage/HudView"
)
const ItemCard = require("./_ItemCard")

type Tile = {
	Kind: string,
	Frame: Frame,
	Stroke: UIStroke,
	Scale: UIScale,
	ShownId: string?,
	Picture: GuiObject?,
}

-- The gadget has its own place in the hotbar.
const KINDS = { "Truck", "Pet", "Move" }
const TILE_SIZE = 64
-- From the middle of the screen, clear of a full hotbar.
const OFFSET = 158
const PANEL_COLOR = Color3.fromRGB(52, 36, 48)
const GOLD = Color3.fromRGB(255, 205, 84)
const CREAM = Color3.fromRGB(255, 250, 240)
const EDGE_TRANSPARENCY = 0.65
const GLOW_SECONDS = 3
const PICTURE_RETRY_SECONDS = 1

local Module = {}

local player = Players.LocalPlayer

local function addTile(kind: string, order: number, parent: Instance): Tile
	-- A plain frame lets a thumb on the left still steer.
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
	ItemCard.addText(frame, kind, 13, UDim2.new(0, 0, 1, -18), UDim2.new(1, 0, 0, 15)).ZIndex = 3
	frame.Parent = parent
	return { Kind = kind, Frame = frame, Stroke = stroke, Scale = scale }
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

local function refresh(tile: Tile, canCelebrate: boolean)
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
	Shows the truck, pet, and move the player has on, left of the hotbar. A tile
	glows when its item changes, so a purchase shows up at once.
]]
function Module.build(gui: ScreenGui): Frame
	local tray = HudView.createRow("Equipped", gui)
	tray.AnchorPoint = Vector2.new(1, 1)
	HudView.fitTownBar(gui, tray, function(scale)
		tray.Position = UDim2.new(0.5, -OFFSET * scale, 1, -HudView.DockHeight * scale)
	end)
	local tiles: { Tile } = {}
	for order, kind in KINDS do
		local tile = addTile(kind, order, tray)
		table.insert(tiles, tile)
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
