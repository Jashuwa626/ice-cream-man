--!strict

const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")
const TweenService = game:GetService("TweenService")

const EquippedItems = require("./EquippedItems")
const ItemCard = require("./_ItemCard")

type Row = {
	Kind: string,
	Frame: Frame,
	Name: TextLabel,
	Stroke: UIStroke,
	Scale: UIScale,
	Caption: TextLabel,
	ShownId: string?,
	Picture: ViewportFrame?,
}

const KINDS = { "Truck", "Pet", "Gadget", "Move" }
const ROW_SIZE = Vector2.new(176, 44)
const ROW_GAP = 4
const TOP = 120
-- Shorter than this the full list would reach the thumbstick, so it becomes a
-- row of pictures.
const LOW_SCREEN = 400
const PICTURE_SIZE = 46
const PANEL_COLOR = Color3.fromRGB(52, 36, 48)
const GOLD = Color3.fromRGB(255, 205, 84)
const FAINT = Color3.fromRGB(190, 176, 190)
const CREAM = Color3.fromRGB(255, 250, 240)
const GLOW_SECONDS = 3
const PICTURE_RETRY_SECONDS = 1

local Module = {}

local player = Players.LocalPlayer

local function addRow(kind: string, order: number, parent: Instance): Row
	-- A plain frame lets a thumb on the left still steer.
	local frame = Instance.new("Frame")
	frame.Name = kind
	frame.LayoutOrder = order
	frame.Size = UDim2.fromOffset(ROW_SIZE.X, ROW_SIZE.Y)
	frame.BackgroundColor3 = PANEL_COLOR
	frame.BackgroundTransparency = 0.2
	frame.BorderSizePixel = 0
	ItemCard.addCorner(frame, 12)
	local stroke = Instance.new("UIStroke")
	stroke.Color = GOLD
	stroke.Thickness = 3
	stroke.Transparency = 1
	stroke.Parent = frame
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	local textArea = UDim2.new(1, -56, 0, 16)
	local caption = ItemCard.addText(frame, kind, 13, UDim2.fromOffset(50, 5), textArea, FAINT)
	caption.TextXAlignment = Enum.TextXAlignment.Left
	local name = ItemCard.addText(frame, "", 17, UDim2.fromOffset(50, 21), UDim2.new(1, -56, 0, 18))
	name.Name = "ItemName"
	name.TextXAlignment = Enum.TextXAlignment.Left
	-- A long name shrinks to fit.
	name.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 17
	limit.Parent = name
	frame.Parent = parent
	return {
		Kind = kind,
		Frame = frame,
		Name = name,
		Caption = caption,
		Stroke = stroke,
		Scale = scale,
	}
end

local function celebrate(row: Row)
	row.Stroke.Transparency = 0
	TweenService:Create(
		row.Stroke,
		TweenInfo.new(GLOW_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Transparency = 1 }
	):Play()
	if not GuiService.ReducedMotionEnabled then
		row.Scale.Scale = 1.15
		TweenService:Create(row.Scale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 })
			:Play()
	end
end

local function drawPicture(row: Row, item: EquippedItems.Item)
	if row.Picture then
		row.Picture:Destroy()
	end
	local picture = ItemCard.addPicture(item, row.Frame)
	picture.Position = UDim2.fromOffset(4, 2)
	picture.Size = UDim2.fromOffset(42, 40)
	row.Picture = picture
	if not picture.CurrentCamera then
		-- Pictures of trucks copy the hub's displays, which can load later.
		task.delay(PICTURE_RETRY_SECONDS, function()
			if row.Picture == picture then
				drawPicture(row, item)
			end
		end)
	end
end

local function refresh(row: Row, canCelebrate: boolean, isLow: boolean)
	local item = EquippedItems.getEquipped(player, row.Kind)
	-- A move is bought once and stays on, so its row waits until then.
	row.Frame.Visible = item ~= nil or (row.Kind ~= "Move" and not isLow)
	row.Frame.Size = if isLow
		then UDim2.fromOffset(PICTURE_SIZE + 4, ROW_SIZE.Y)
		else UDim2.fromOffset(ROW_SIZE.X, ROW_SIZE.Y)
	row.Name.Visible = not isLow
	row.Caption.Visible = not isLow
	row.Name.Text = if item then item.Name else "None"
	row.Name.TextColor3 = if item then CREAM else FAINT
	local id = if item then item.Id else nil
	if id == row.ShownId then
		return
	end
	row.ShownId = id
	if item then
		drawPicture(row, item)
		if canCelebrate then
			celebrate(row)
		end
	elseif row.Picture then
		row.Picture:Destroy()
		row.Picture = nil
	end
end

--[[
	Lists what the player has equipped, under the "My stuff" button. A row glows
	when its item changes, so a purchase shows up at once.
]]
function Module.build(gui: ScreenGui): Frame
	local tray = Instance.new("Frame")
	tray.Name = "Equipped"
	tray.BackgroundTransparency = 1
	tray.Position = UDim2.fromOffset(12, TOP)
	tray.AutomaticSize = Enum.AutomaticSize.XY
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, ROW_GAP)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = tray
	local scale = Instance.new("UIScale")
	scale.Parent = tray
	tray.Parent = gui

	const fullHeight = #KINDS * (ROW_SIZE.Y + ROW_GAP)
	local rows: { Row } = {}
	local isLow = false
	local function fit()
		isLow = gui.AbsoluteSize.Y < LOW_SCREEN
		layout.FillDirection = if isLow
			then Enum.FillDirection.Horizontal
			else Enum.FillDirection.Vertical
		for _, row in rows do
			refresh(row, false, isLow)
		end
		if isLow then
			scale.Scale = 1
			return
		end
		scale.Scale = math.clamp((gui.AbsoluteSize.Y - TOP - 8) / fullHeight, 0.75, 1)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	for order, kind in KINDS do
		local row = addRow(kind, order, tray)
		table.insert(rows, row)
	end
	fit()
	player.AttributeChanged:Connect(function()
		for _, row in rows do
			refresh(row, true, isLow)
		end
	end)
	return tray
end

return Module
