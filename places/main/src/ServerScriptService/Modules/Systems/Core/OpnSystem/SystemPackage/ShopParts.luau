--!strict

--[[
	The parts every OPN shop screen is made of, so they all look and work the same.
	Nothing here knows what is for sale. ShopParts.open gives a panel with a title, the
	balance and an X, and the other parts go inside it. docs/opn-shop.md shows how.
]]

const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")
const RunService = game:GetService("RunService")
const TweenService = game:GetService("TweenService")
const UserInputService = game:GetService("UserInputService")

export type Screen = {
	Gui: ScreenGui,
	Body: Frame,
	SetCoins: (coins: number?) -> (),
	Close: () -> (),
}
export type Price = {
	Coins: number?,
	Robux: number?,
	IsOwned: boolean?,
	-- What to say instead of a price, such as where else the item comes from.
	Note: string?,
}
export type Row = {
	Id: string,
	Name: string,
	Color: Color3,
	Price: Price,
	-- A model for the small picture. The row keeps it.
	Model: Model?,
}
export type Preview = { View: ViewportFrame, Show: (model: Model?) -> () }
export type List = {
	Frame: ScrollingFrame,
	SetPrice: (id: string, price: Price) -> (),
	Select: (id: string) -> (),
}

-- Roblox has no Rage, and games can't bring their own fonts. This is its closest
-- brush lettering.
const TITLE_FONT = Enum.Font.PermanentMarker
const TEXT_FONT = Enum.Font.FredokaOne
const PANEL_COLOR = Color3.fromRGB(34, 26, 52)
const ROW_COLOR = Color3.fromRGB(56, 44, 82)
const GOLD = Color3.fromRGB(255, 205, 84)
const CREAM = Color3.fromRGB(255, 250, 240)
const FADED = Color3.fromRGB(190, 180, 210)
const GREEN = Color3.fromRGB(120, 220, 130)
const CLOSE_COLOR = Color3.fromRGB(255, 120, 140)
const SHADE_TRANSPARENCY = 0.5
-- The Robux sign, which Roblox's fonts hold as a letter.
const ROBUX = utf8.char(0xE002)

const PANEL_SIZE = Vector2.new(760, 420)
const MARGIN = 12
const LEAST_SCALE = 0.4
const MOST_SCALE = 1.5
const HEADER_HEIGHT = 64
const ROW_HEIGHT = 76
const ROW_GAP = 8
const TAB_GAP = 6
const PICTURE_VIEW = Vector3.new(-0.45, 0.32, -1).Unit
const FIELD_OF_VIEW = 20
const TURN_SPEED = 0.9 -- radians a second
const OPEN_INFO = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
const SCROLL_INFO = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local Module = {}

local current: Screen? = nil

local function addCorner(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

--[[
	Writes a number with a comma between the thousands.
]]
function Module.formatNumber(value: number): string
	local text = tostring(math.floor(value))
	local count = 1
	while count > 0 do
		text, count = string.gsub(text, "^(%-?%d+)(%d%d%d)", "%1,%2")
	end
	return text
end

function Module.addText(
	parent: Instance,
	text: string,
	textSize: number,
	position: UDim2,
	size: UDim2
): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = TEXT_FONT
	label.Text = text
	label.TextSize = textSize
	label.TextColor3 = CREAM
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Position = position
	label.Size = size
	label.Parent = parent
	return label
end

--[[
	Adds text in the lettering of titles, names, and prices.
]]
function Module.addTitle(
	parent: Instance,
	text: string,
	textSize: number,
	position: UDim2,
	size: UDim2
): TextLabel
	local label = Module.addText(parent, text, textSize, position, size)
	label.Font = TITLE_FONT
	return label
end

--[[
	Adds the sign for OPN Coins. Every game draws it through here, so the finished
	picture only has to go in once.
]]
function Module.addCoinIcon(parent: Instance, size: number): Frame
	local icon = Instance.new("Frame")
	icon.Name = "CoinIcon"
	icon.Size = UDim2.fromOffset(size, size)
	icon.BackgroundColor3 = GOLD
	icon.BorderSizePixel = 0
	addCorner(icon, math.ceil(size / 2))
	local edge = Instance.new("UIStroke")
	edge.Color = Color3.fromRGB(196, 130, 30)
	edge.Thickness = math.max(size / 12, 1)
	edge.Parent = icon
	icon.Parent = parent
	return icon
end

--[[
	Adds a price: the coins, the Robux, both, or that the item is owned. Setting a new
	price on the same parent replaces it.
]]
function Module.setPrice(parent: Instance, price: Price, textSize: number)
	local old = parent:FindFirstChild("Price")
	if old then
		old:Destroy()
	end
	local row = Instance.new("Frame")
	row.Name = "Price"
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromScale(1, 1)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 7)
	layout.Parent = row
	local function add(text: string, color: Color3, order: number)
		local label = Module.addTitle(row, text, textSize, UDim2.new(), UDim2.fromScale(0, 1))
		label.AutomaticSize = Enum.AutomaticSize.X
		label.TextTruncate = Enum.TextTruncate.None
		label.TextColor3 = color
		label.LayoutOrder = order
	end
	if price.IsOwned then
		add("OWNED", GREEN, 1)
	elseif not price.Coins and not price.Robux then
		add(price.Note or "", FADED, 1)
	else
		if price.Coins then
			Module.addCoinIcon(row, textSize * 0.85).LayoutOrder = 1
			add(Module.formatNumber(price.Coins), GOLD, 2)
		end
		if price.Robux then
			add(`{ROBUX}{Module.formatNumber(price.Robux)}`, CREAM, 3)
		end
	end
	row.Parent = parent
end

--[[
	Adds a big button, tall enough for a thumb on the smallest phone.
]]
function Module.addButton(
	parent: Instance,
	text: string,
	color: Color3,
	position: UDim2,
	size: UDim2
): TextButton
	local button = Instance.new("TextButton")
	button.Font = TITLE_FONT
	button.Text = text
	button.TextSize = 28
	button.TextColor3 = PANEL_COLOR
	button.BackgroundColor3 = color
	button.BorderSizePixel = 0
	button.Position = position
	button.Size = size
	addCorner(button, 14)
	local press = Instance.new("UIScale")
	press.Parent = button
	local function setPressed(isPressed: boolean)
		press.Scale = if isPressed then 0.95 else 1
	end
	button.InputBegan:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
			or input.KeyCode == Enum.KeyCode.ButtonA
		then
			setPressed(true)
		end
	end)
	button.InputEnded:Connect(function()
		setPressed(false)
	end)
	button.Parent = parent
	return button
end

--[[
	Adds a row of tabs, for a shop with more than one kind of item. L1 and R1 go
	through them on a controller. Returns what picks one, which also calls onPicked.
]]
function Module.addTabs(
	parent: Instance,
	names: { string },
	position: UDim2,
	size: UDim2,
	onPicked: (name: string) -> ()
): (name: string) -> ()
	local row = Instance.new("Frame")
	row.Name = "Tabs"
	row.BackgroundTransparency = 1
	row.Position = position
	row.Size = size
	row.Parent = parent
	local buttons: { [string]: TextButton } = {}
	local picked = 1
	local function pick(name: string)
		picked = table.find(names, name) or picked
		for other, button in buttons do
			local isPicked = other == name
			button.BackgroundColor3 = if isPicked then GOLD else ROW_COLOR
			button.TextColor3 = if isPicked then PANEL_COLOR else CREAM
		end
		onPicked(name)
	end
	for index, name in names do
		local button = Module.addButton(
			row,
			string.upper(name),
			ROW_COLOR,
			UDim2.new((index - 1) / #names, TAB_GAP / 2, 0, 0),
			UDim2.new(1 / #names, -TAB_GAP, 1, 0)
		)
		button.Name = name
		button.TextSize = 19
		button.Activated:Connect(function()
			pick(name)
		end)
		buttons[name] = button
	end
	local connection = UserInputService.InputBegan:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.ButtonL1 then
			pick(names[(picked - 2) % #names + 1])
		elseif input.KeyCode == Enum.KeyCode.ButtonR1 then
			pick(names[picked % #names + 1])
		end
	end)
	row.Destroying:Connect(function()
		connection:Disconnect()
	end)
	return pick
end

-- Puts a camera where all of a model fits in the view, however it is turned.
local function frameModel(view: ViewportFrame, model: Model)
	local center, size = model:GetBoundingBox()
	local reach = size.Magnitude / 2 / math.sin(math.rad(FIELD_OF_VIEW / 2))
	local camera = view.CurrentCamera or Instance.new("Camera")
	camera.FieldOfView = FIELD_OF_VIEW
	camera.CFrame = CFrame.lookAt(center.Position + PICTURE_VIEW * reach * 0.9, center.Position)
	camera.Parent = view
	view.CurrentCamera = camera
end

local function createView(parent: Instance): ViewportFrame
	local view = Instance.new("ViewportFrame")
	view.BackgroundTransparency = 1
	view.Ambient = Color3.fromRGB(205, 200, 212)
	view.LightColor = Color3.fromRGB(255, 244, 240)
	view.LightDirection = Vector3.new(-0.4, -1, 0.8)
	view.Parent = parent
	return view
end

--[[
	Adds the big view that shows the selected item and turns it slowly. Show takes a
	model and keeps it, or clears the view with nil.
]]
function Module.addPreview(parent: Instance, position: UDim2, size: UDim2): Preview
	local view = createView(parent)
	view.Name = "Preview"
	view.Position = position
	view.Size = size
	local shown: Model? = nil
	local rest = CFrame.identity
	local turn = 0
	local connection = RunService.RenderStepped:Connect(function(deltaTime: number)
		if shown and not GuiService.ReducedMotionEnabled then
			turn += deltaTime * TURN_SPEED
			shown:PivotTo(CFrame.Angles(0, turn, 0) * rest)
		end
	end)
	view.Destroying:Connect(function()
		connection:Disconnect()
	end)
	return {
		View = view,
		Show = function(model: Model?)
			if shown then
				shown:Destroy()
			end
			shown = model
			turn = 0
			if model then
				-- Turning about the middle of the item, whatever its own pivot is.
				local center = model:GetBoundingBox()
				rest = CFrame.new(-center.Position) * model:GetPivot()
				model:PivotTo(rest)
				model.Parent = view
				frameModel(view, model)
			end
		end,
	}
end

local function buildRow(row: Row, order: number): TextButton
	local button = Instance.new("TextButton")
	button.Name = row.Id
	button.Text = ""
	button.AutoButtonColor = false
	button.LayoutOrder = order
	button.Size = UDim2.new(1, -24, 0, ROW_HEIGHT)
	button.BackgroundColor3 = ROW_COLOR
	button.BorderSizePixel = 0
	addCorner(button, 12)
	local edge = Instance.new("UIStroke")
	edge.Name = "Edge"
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Color = row.Color
	edge.Thickness = 3
	edge.Enabled = false
	edge.Parent = button
	local stripe = Instance.new("Frame")
	stripe.Name = "Stripe"
	stripe.BackgroundColor3 = row.Color
	stripe.BorderSizePixel = 0
	stripe.Position = UDim2.fromOffset(8, 12)
	stripe.Size = UDim2.new(0, 5, 1, -24)
	addCorner(stripe, 3)
	stripe.Parent = button
	local left = 24
	local model = row.Model
	if model then
		local picture = createView(button)
		picture.Name = "Picture"
		picture.Position = UDim2.fromOffset(18, 4)
		picture.Size = UDim2.fromOffset(ROW_HEIGHT - 8, ROW_HEIGHT - 8)
		model.Parent = picture
		frameModel(picture, model)
		left = ROW_HEIGHT + 20
	end
	Module.addTitle(button, row.Name, 24, UDim2.fromOffset(left, 8), UDim2.new(1, -left - 8, 0, 30))
	local price = Instance.new("Frame")
	price.Name = "PriceSpot"
	price.BackgroundTransparency = 1
	price.Position = UDim2.fromOffset(left, 40)
	price.Size = UDim2.new(1, -left - 8, 0, 26)
	price.Parent = button
	Module.setPrice(price, row.Price, 20)
	return button
end

--[[
	Adds a list to scroll through. Whatever row is in the middle is selected, so the
	preview follows along while scrolling, and a tap brings a row to the middle. The
	first and the last row reach it too, so none is ever cut off. The size has to be in
	offset.
]]
function Module.addList(
	parent: Instance,
	rows: { Row },
	position: UDim2,
	size: UDim2,
	onSelected: (id: string) -> ()
): List
	local frame = Instance.new("ScrollingFrame")
	frame.Name = "List"
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Position = position
	frame.Size = size
	-- Half a list of room above and below, or the outer rows never reach the middle.
	local roomHeight = (size.Y.Offset - ROW_HEIGHT) / 2
	local rowsHeight = #rows * (ROW_HEIGHT + ROW_GAP) - ROW_GAP
	frame.CanvasSize = UDim2.fromOffset(0, rowsHeight + roomHeight * 2)
	frame.ScrollingDirection = Enum.ScrollingDirection.Y
	frame.ScrollBarThickness = 6
	frame.ScrollBarImageColor3 = FADED
	-- The rows themselves are what a gamepad moves between.
	frame.Selectable = false
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, ROW_GAP)
	layout.Parent = frame
	local room = Instance.new("UIPadding")
	room.PaddingTop = UDim.new(0, roomHeight)
	room.Parent = frame

	local buttons: { [string]: TextButton } = {}
	local selected: string? = nil
	local scrolling: Tween? = nil

	local function light(id: string)
		if id == selected then
			return
		end
		for rowId, button in buttons do
			local isLit = rowId == id
			button.BackgroundTransparency = if isLit then 0 else 0.45
			(button :: any).Edge.Enabled = isLit
		end
		selected = id
		onSelected(id)
	end

	local function getOffset(button: TextButton): number
		local middle = frame.AbsolutePosition.Y + frame.AbsoluteSize.Y / 2
		return button.AbsolutePosition.Y + button.AbsoluteSize.Y / 2 - middle
	end

	local function moveTo(id: string, isInstant: boolean?)
		local button = buttons[id]
		if not button then
			return
		end
		if scrolling then
			scrolling:Cancel()
		end
		local goal = frame.CanvasPosition + Vector2.new(0, getOffset(button))
		if isInstant or GuiService.ReducedMotionEnabled then
			frame.CanvasPosition = goal
		else
			local tween = TweenService:Create(frame, SCROLL_INFO, { CanvasPosition = goal })
			scrolling = tween
			tween:Play()
		end
		light(id)
	end

	for order, row in rows do
		local button = buildRow(row, order)
		button.Activated:Connect(function()
			moveTo(row.Id)
		end)
		button.SelectionGained:Connect(function()
			moveTo(row.Id)
		end)
		button.Parent = frame
		buttons[row.Id] = button
	end

	frame:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		-- On its way to a row, the ones it passes don't count.
		if scrolling and scrolling.PlaybackState == Enum.PlaybackState.Playing then
			return
		end
		local nearest: string? = nil
		local least = math.huge
		for id, button in buttons do
			local distance = math.abs(getOffset(button))
			if distance < least then
				nearest = id
				least = distance
			end
		end
		if nearest then
			light(nearest)
		end
	end)
	frame.Parent = parent

	return {
		Frame = frame,
		SetPrice = function(id: string, price: Price)
			local button = buttons[id]
			if button then
				Module.setPrice((button :: any).PriceSpot, price, 20)
			end
		end,
		Select = function(id: string)
			-- Rows have no place on screen until the list was laid out once.
			RunService.RenderStepped:Wait()
			if not frame:IsDescendantOf(game) then
				return
			end
			moveTo(id, true)
			if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
				GuiService.SelectedObject = buttons[id]
			end
		end,
	}
end

function Module.close()
	if current then
		current.Close()
	end
end

function Module.isOpen(): boolean
	return current ~= nil
end

--[[
	Opens a shop panel in the middle of the screen, in place of any other one. It
	closes with its X, a tap beside it, or B on a controller. Body is a 760 by 356 area
	for the other parts, scaled to the screen.
]]
function Module.open(title: string, onClosed: (() -> ())?): Screen
	Module.close()
	local gui = Instance.new("ScreenGui")
	gui.Name = "OpnShop"
	gui.DisplayOrder = 20
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets

	local shade = Instance.new("TextButton")
	shade.Name = "Shade"
	shade.Text = ""
	shade.AutoButtonColor = false
	shade.Selectable = false
	shade.BackgroundColor3 = Color3.fromRGB(16, 10, 28)
	shade.BackgroundTransparency = SHADE_TRANSPARENCY
	shade.BorderSizePixel = 0
	-- Past the edges, so it covers the notch and the top bar as well.
	shade.AnchorPoint = Vector2.new(0.5, 0.5)
	shade.Position = UDim2.fromScale(0.5, 0.5)
	shade.Size = UDim2.fromScale(2, 2)
	shade.Parent = gui

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	-- Taps on the panel must not reach the shade behind it.
	panel.Active = true
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(PANEL_SIZE.X, PANEL_SIZE.Y)
	panel.BackgroundColor3 = PANEL_COLOR
	panel.BorderSizePixel = 0
	addCorner(panel, 20)
	local edge = Instance.new("UIStroke")
	edge.Color = GOLD
	edge.Thickness = 3
	edge.Parent = panel
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	panel.Parent = gui

	local function fit()
		local space = gui.AbsoluteSize - Vector2.one * MARGIN
		local share = math.min(space.X / PANEL_SIZE.X, space.Y / PANEL_SIZE.Y)
		scale.Scale = math.clamp(share, LEAST_SCALE, MOST_SCALE)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	local heading =
		Module.addTitle(panel, title, 36, UDim2.fromOffset(24, 10), UDim2.fromOffset(340, 48))
	heading.Name = "Title"
	heading.TextColor3 = GOLD
	local balance = Instance.new("Frame")
	balance.Name = "Balance"
	balance.BackgroundTransparency = 1
	balance.Position = UDim2.fromOffset(470, 12)
	balance.Size = UDim2.fromOffset(200, 44)
	balance.Parent = panel

	local exit =
		Module.addButton(panel, "X", CLOSE_COLOR, UDim2.new(1, -76, 0, 6), UDim2.fromOffset(68, 54))
	exit.Name = "Close"

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromOffset(0, HEADER_HEIGHT)
	body.Size = UDim2.new(1, 0, 1, -HEADER_HEIGHT)
	body.Parent = panel

	local connection: RBXScriptConnection
	local screen: Screen
	screen = {
		Gui = gui,
		Body = body,
		SetCoins = function(coins: number?)
			Module.setPrice(
				balance,
				if coins then { Coins = coins } else { Note = "Loading coins..." },
				24
			)
		end,
		Close = function()
			if current ~= screen then
				return
			end
			current = nil
			connection:Disconnect()
			if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
				GuiService.SelectedObject = nil
			end
			gui:Destroy()
			if onClosed then
				onClosed()
			end
		end,
	}
	connection = UserInputService.InputBegan:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.ButtonB then
			screen.Close()
		end
	end)
	exit.Activated:Connect(screen.Close)
	shade.Activated:Connect(screen.Close)
	current = screen
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	fit()
	if not GuiService.ReducedMotionEnabled then
		panel.Position = UDim2.fromScale(0.5, 0.54)
		shade.BackgroundTransparency = 1
		TweenService:Create(panel, OPEN_INFO, { Position = UDim2.fromScale(0.5, 0.5) }):Play()
		TweenService:Create(shade, OPEN_INFO, { BackgroundTransparency = SHADE_TRANSPARENCY })
			:Play()
	end
	return screen
end

return Module
