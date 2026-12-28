--!strict

export type ButtonSpec = {
	Name: string,
	Text: string,
	Size: UDim2,
	Color: Color3,
	LayoutOrder: number?,
}

const FONT = Enum.Font.FredokaOne
const PANEL_COLOR = Color3.fromRGB(52, 36, 48)
const TEXT_COLOR = Color3.fromRGB(255, 250, 240)
const SLOT_SIZE = UDim2.fromOffset(92, 52)
const SLOT_COLOR = Color3.fromRGB(255, 205, 84)
const GAUGE_SWEEP = 58 -- degrees either side of straight up
const GAUGE_LOW_COLOR = Color3.fromRGB(244, 96, 88)
const GAUGE_WATER_COLOR = Color3.fromRGB(126, 204, 246)

local Module = {}

Module.GaugeSweep = GAUGE_SWEEP

local function addCorner(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

function Module.createLabel(name: string, textSize: number, parent: Instance): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.AutomaticSize = Enum.AutomaticSize.XY
	label.BackgroundColor3 = PANEL_COLOR
	label.BackgroundTransparency = 0.2
	label.BorderSizePixel = 0
	label.Font = FONT
	label.TextColor3 = TEXT_COLOR
	label.TextSize = textSize
	label.Text = ""
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 14)
	padding.PaddingRight = UDim.new(0, 14)
	padding.PaddingTop = UDim.new(0, 6)
	padding.PaddingBottom = UDim.new(0, 6)
	padding.Parent = label
	addCorner(label, 12)
	label.Parent = parent
	return label
end

function Module.createButton(spec: ButtonSpec, parent: Instance): TextButton
	local button = Instance.new("TextButton")
	button.Name = spec.Name
	button.Text = spec.Text
	button.Size = spec.Size
	button.BackgroundColor3 = spec.Color
	button.BorderSizePixel = 0
	button.Font = FONT
	button.TextColor3 = PANEL_COLOR
	button.TextSize = 19
	button.TextWrapped = true
	button.LayoutOrder = spec.LayoutOrder or 0
	button.Visible = false
	addCorner(button, 14)
	button.Parent = parent
	return button
end

function Module.createStack(name: string, position: UDim2, anchor: Vector2, parent: Instance): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = anchor
	frame.Position = position
	frame.AutomaticSize = Enum.AutomaticSize.XY
	frame.BackgroundTransparency = 1
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.HorizontalAlignment = if anchor.X == 1
		then Enum.HorizontalAlignment.Right
		else Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = frame
	frame.Parent = parent
	return frame
end

function Module.createRow(name: string, parent: Instance): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AutomaticSize = Enum.AutomaticSize.XY
	frame.BackgroundTransparency = 1
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = frame
	frame.Parent = parent
	return frame
end

--[[
	Creates a slot for one item. lightSlot shows whether it is the one in hand.
]]
function Module.createSlot(name: string, order: number, parent: Instance): TextButton
	local slot = Module.createButton({
		Name = name,
		Text = "",
		Size = SLOT_SIZE,
		Color = PANEL_COLOR,
		LayoutOrder = order,
	}, parent)
	slot.TextSize = 16
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = TEXT_COLOR
	stroke.Thickness = 3
	stroke.Parent = slot
	return slot
end

function Module.lightSlot(slot: TextButton, isLit: boolean)
	slot.BackgroundColor3 = if isLit then SLOT_COLOR else PANEL_COLOR
	slot.BackgroundTransparency = if isLit then 0 else 0.25
	slot.TextColor3 = if isLit then PANEL_COLOR else TEXT_COLOR
	local stroke = slot:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Enabled = isLit
	end
end

--[[
	Creates a health bar and returns it with its fill and its number.
]]
function Module.createHealthBar(parent: Instance): (Frame, Frame, TextLabel)
	local bar = Instance.new("Frame")
	bar.Name = "Health"
	bar.Size = UDim2.fromOffset(240, 26)
	bar.BackgroundColor3 = PANEL_COLOR
	bar.BackgroundTransparency = 0.2
	bar.BorderSizePixel = 0
	addCorner(bar, 13)

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BorderSizePixel = 0
	addCorner(fill, 13)
	fill.Parent = bar

	local number = Instance.new("TextLabel")
	number.Name = "Number"
	number.Size = UDim2.fromScale(1, 1)
	number.BackgroundTransparency = 1
	number.Font = FONT
	number.TextSize = 18
	number.TextColor3 = TEXT_COLOR
	number.TextStrokeTransparency = 0.4
	number.Parent = bar
	bar.Parent = parent
	return bar, fill, number
end

--[[
	Creates a fuel-style dial that reads E to F, and returns it with its needle.
	The needle turns by its Rotation, from -GaugeSweep at E to GaugeSweep at F.
]]
function Module.createWaterGauge(parent: Instance): (Frame, Frame)
	local dial = Instance.new("Frame")
	dial.Name = "Water"
	dial.Size = UDim2.fromOffset(170, 96)
	dial.BackgroundColor3 = PANEL_COLOR
	dial.BackgroundTransparency = 0.1
	dial.BorderSizePixel = 0
	addCorner(dial, 12)

	-- An arm pivots at the middle of the dial's foot, since a frame can only turn
	-- around its own center.
	local function addArm(name: string, angle: number): Frame
		local arm = Instance.new("Frame")
		arm.Name = name
		arm.AnchorPoint = Vector2.new(0.5, 0.5)
		arm.Position = UDim2.new(0.5, 0, 1, -18)
		arm.Size = UDim2.fromOffset(6, 136)
		arm.BackgroundTransparency = 1
		arm.Rotation = angle
		arm.Parent = dial
		return arm
	end
	local function addMark(arm: Frame, top: number, size: Vector2, color: Color3)
		local mark = Instance.new("Frame")
		mark.AnchorPoint = Vector2.new(0.5, 0)
		mark.Position = UDim2.new(0.5, 0, 0, top)
		mark.Size = UDim2.fromOffset(size.X, size.Y)
		mark.BackgroundColor3 = color
		mark.BorderSizePixel = 0
		mark.Parent = arm
	end
	for tick = 0, 8 do
		local arm = addArm("Tick", GAUGE_SWEEP * (tick / 4 - 1))
		local isLong = tick % 4 == 0
		addMark(
			arm,
			0,
			Vector2.new(if isLong then 5 else 3, if isLong then 13 else 8),
			if tick <= 1 then GAUGE_LOW_COLOR else TEXT_COLOR
		)
	end
	for index, letter in { "E", "F" } do
		local label = Instance.new("TextLabel")
		label.Name = letter
		label.AnchorPoint = Vector2.new(0.5, 1)
		label.Position = UDim2.new(if index == 1 then 0.12 else 0.88, 0, 1, -4)
		label.Size = UDim2.fromOffset(28, 26)
		label.BackgroundTransparency = 1
		label.Font = FONT
		label.TextSize = 24
		label.TextColor3 = if index == 1 then GAUGE_LOW_COLOR else TEXT_COLOR
		label.Text = letter
		label.Parent = dial
	end
	local caption = Instance.new("TextLabel")
	caption.Name = "Caption"
	caption.AnchorPoint = Vector2.new(0.5, 0)
	caption.Position = UDim2.new(0.5, 0, 0, 30)
	caption.Size = UDim2.fromOffset(90, 18)
	caption.BackgroundTransparency = 1
	caption.Font = FONT
	caption.TextSize = 15
	caption.TextColor3 = GAUGE_WATER_COLOR
	caption.Text = "WATER"
	caption.Parent = dial

	local needle = addArm("Needle", GAUGE_SWEEP)
	needle.ZIndex = 2
	addMark(needle, 10, Vector2.new(5, 62), GAUGE_LOW_COLOR)
	local hub = Instance.new("Frame")
	hub.Name = "Hub"
	hub.AnchorPoint = Vector2.new(0.5, 0.5)
	hub.Position = UDim2.new(0.5, 0, 1, -18)
	hub.Size = UDim2.fromOffset(16, 16)
	hub.BackgroundColor3 = TEXT_COLOR
	hub.BorderSizePixel = 0
	hub.ZIndex = 3
	addCorner(hub, 8)
	hub.Parent = dial
	dial.Visible = false
	dial.Parent = parent
	return dial, needle
end

return Module
