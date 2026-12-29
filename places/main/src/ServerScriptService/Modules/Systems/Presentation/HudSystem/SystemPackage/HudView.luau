--!strict

const UserInputService = game:GetService("UserInputService")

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
const SLOT_SIZE = UDim2.fromOffset(64, 64)
const SLOT_COLOR = Color3.fromRGB(255, 226, 158)
const DOCK_BUTTON_HEIGHT = 64
-- A screen this big shows the bottom bars at full size.
const FULL_SCREEN = Vector2.new(700, 560)
-- Below this, a button is too small for a thumb.
const LEAST_SCALE = 0.7
const TOWN_BAR_WIDTH = 536
-- The coins and the mute button left of the bar, and as much on its right.
const CORNERS_WIDTH = 440
const LIT_EDGE_COLOR = Color3.fromRGB(240, 162, 62)
const GAUGE_SWEEP = 58 -- degrees either side of straight up
const GAUGE_LOW_COLOR = Color3.fromRGB(244, 96, 88)
const GAUGE_WATER_COLOR = Color3.fromRGB(126, 204, 246)

local Module = {}

Module.GaugeSweep = GAUGE_SWEEP
Module.DockButtonHeight = DOCK_BUTTON_HEIGHT
Module.DockHeight = DOCK_BUTTON_HEIGHT + 18 -- with the gap around it

local function addCorner(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

--[[
	Gives a button a darker line around the outside and a pale one just inside it,
	like the icing on a cookie.
]]
function Module.addRim(target: GuiObject, color: Color3, radius: number)
	local edge = Instance.new("UIStroke")
	edge.Name = "Edge"
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Color = color:Lerp(PANEL_COLOR, 0.45)
	edge.Thickness = 2
	edge.Parent = target
	local icing = Instance.new("Frame")
	icing.Name = "Icing"
	icing.BackgroundTransparency = 1
	icing.AnchorPoint = Vector2.new(0.5, 0.5)
	icing.Position = UDim2.fromScale(0.5, 0.5)
	icing.Size = UDim2.new(1, -8, 1, -8)
	addCorner(icing, radius - 4)
	local line = Instance.new("UIStroke")
	line.Color = TEXT_COLOR
	line.Transparency = 0.45
	line.Thickness = 1.5
	line.Parent = icing
	icing.Parent = target
end

--[[
	Calls a handler now and whenever the player switches to or from touch.
]]
function Module.observeTouch(handler: (hasTouch: boolean) -> ())
	local function run()
		handler(UserInputService.PreferredInput == Enum.PreferredInput.Touch)
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(run)
	run()
end

--[[
	Keeps one of the town's bottom bars at the size the screen has room for. They
	share this size, so they stay lined up.
]]
function Module.fitTownBar(gui: ScreenGui, bar: GuiObject, onScale: ((scale: number) -> ())?)
	local scale = Instance.new("UIScale")
	scale.Parent = bar
	local function fit()
		local share = gui.AbsoluteSize / FULL_SCREEN
		local across = share.X
		-- On touch screens the coins are at the top.
		if UserInputService.PreferredInput ~= Enum.PreferredInput.Touch then
			across = math.min(across, (gui.AbsoluteSize.X - CORNERS_WIDTH) / TOWN_BAR_WIDTH)
		end
		scale.Scale = math.clamp(math.min(across, share.Y), LEAST_SCALE, 1)
		if onScale then
			onScale(scale.Scale)
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(fit)
	fit()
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
	local edge = Instance.new("UIStroke")
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Color = TEXT_COLOR
	edge.Transparency = 0.65
	edge.Thickness = 1.5
	edge.Parent = label
	label.Parent = parent
	return label
end

function Module.createButton(spec: ButtonSpec, parent: Instance?): TextButton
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
	Module.addRim(button, spec.Color, 14)
	button.Parent = parent
	return button
end

--[[
	Creates a button for the town's menu: an icon over a short word. Returns the
	button with the label for its word.
]]
function Module.createDockButton(
	spec: ButtonSpec,
	addIcon: (parent: Instance) -> GuiObject
): (TextButton, TextLabel)
	local button = Module.createButton({
		Name = spec.Name,
		Text = "",
		Size = UDim2.new(spec.Size.X, UDim.new(0, DOCK_BUTTON_HEIGHT)),
		Color = spec.Color,
		LayoutOrder = spec.LayoutOrder,
	})
	button.Visible = true
	local icon = addIcon(button)
	icon.AnchorPoint = Vector2.new(0.5, 0)
	icon.Position = UDim2.new(0.5, 0, 0, 5)
	icon.Size = UDim2.fromOffset(40, 38)
	local word = Instance.new("TextLabel")
	word.Name = "Word"
	word.BackgroundTransparency = 1
	word.AnchorPoint = Vector2.new(0.5, 1)
	word.Position = UDim2.new(0.5, 0, 1, -5)
	word.Size = UDim2.new(1, -4, 0, 17)
	word.Font = FONT
	word.TextColor3 = PANEL_COLOR
	word.TextSize = 15
	word.Text = spec.Text
	word.Parent = button
	return button, word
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
	if anchor.X == 0 then
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	elseif anchor.X == 1 then
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	else
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	end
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
	Creates a slot for one item, with labels named Key and Count. lightSlot shows whether it is the one in hand.
]]
function Module.createSlot(name: string, order: number, parent: Instance): TextButton
	local slot = Module.createButton({
		Name = name,
		Text = "",
		Size = SLOT_SIZE,
		Color = PANEL_COLOR,
		LayoutOrder = order,
	}, parent)
	local function addTag(tag: string, corner: Vector2, size: number): TextLabel
		local label = Instance.new("TextLabel")
		label.Name = tag
		label.BackgroundTransparency = 1
		label.AnchorPoint = corner
		label.Position = UDim2.new(corner.X, 7 - corner.X * 14, corner.Y, 4 - corner.Y * 8)
		label.Size = UDim2.fromOffset(34, size)
		label.Font = FONT
		label.TextSize = size
		label.TextXAlignment = if corner.X == 0
			then Enum.TextXAlignment.Left
			else Enum.TextXAlignment.Right
		label.Text = ""
		label.ZIndex = 3
		label.Parent = slot
		return label
	end
	addTag("Key", Vector2.zero, 14)
	addTag("Count", Vector2.one, 18)
	return slot
end

function Module.lightSlot(slot: TextButton, isLit: boolean)
	slot.BackgroundColor3 = if isLit then SLOT_COLOR else PANEL_COLOR
	slot.BackgroundTransparency = if isLit then 0 else 0.25
	for _, child in slot:GetChildren() do
		if child:IsA("TextLabel") then
			child.TextColor3 = if isLit then PANEL_COLOR else TEXT_COLOR
		elseif child:IsA("UIStroke") then
			child.Color = if isLit then LIT_EDGE_COLOR else TEXT_COLOR
			child.Transparency = if isLit then 0 else 0.65
			child.Thickness = if isLit then 3 else 1.5
		end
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
	Module.addRim(dial, TEXT_COLOR, 12)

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
