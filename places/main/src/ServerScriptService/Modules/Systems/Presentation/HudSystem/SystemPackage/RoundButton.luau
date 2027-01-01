--!strict

--[[
	A round button for a thumb: a picture, one short word, and a ring around it that
	fills up while the player waits.
]]

const GuiService = game:GetService("GuiService")
const TweenService = game:GetService("TweenService")

type Half = { Gradient: UIGradient, Line: UIStroke, IsLeft: boolean }

export type Button = {
	Frame: TextButton,
	Scale: UIScale,
	Picture: GuiObject?,
	PictureKey: string?,
	Word: TextLabel,
	Seconds: TextLabel,
	Halves: { Half },
	Glow: UIStroke,
	Color: Color3,
	IsReady: boolean,
	LongestWait: number,
}

export type State = {
	Word: string,
	Wait: number, -- seconds, 0 when it can be used
	Charge: number?, -- 0 to 1 while it is held to charge
	IsEmpty: boolean?, -- nothing left to use
	IsSpecial: boolean?, -- glows for as long as it can be used
}

const FONT = Enum.Font.FredokaOne
const INK = Color3.fromRGB(52, 36, 48)
const CREAM = Color3.fromRGB(255, 250, 240)
const GOLD = Color3.fromRGB(255, 214, 92)
const RING_WIDTH = 5
const WAITING_TRANSPARENCY = 0.45
const PRESS_SCALE = 0.86
const CALM_PRESS_SCALE = 0.97
const POP_SCALE = 1.16
const DENY_PIXELS = 6
const PRESS_INFO = TweenInfo.new(0.04, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
const SPRING_INFO = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
const DENY_INFO = TweenInfo.new(0.05, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 3, true)
const SPECIAL_GLOW = 0.3
const SPECIAL_SWING = 0.25
const SPECIAL_SPEED = 5
const GLOW_INFO = TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local Module = {}

local function addCorner(parent: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = parent
end

-- A ring that fills needs two halves, since a gradient can only hide one side of a line.
local function addHalf(isLeft: boolean, size: number, parent: GuiObject): Half
	local window = Instance.new("Frame")
	window.Name = if isLeft then "LeftHalf" else "RightHalf"
	window.BackgroundTransparency = 1
	window.ClipsDescendants = true
	window.AnchorPoint = Vector2.new(if isLeft then 1 else 0, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.new(0.5, RING_WIDTH * 2, 1, RING_WIDTH * 4)
	local circle = Instance.new("Frame")
	circle.BackgroundTransparency = 1
	circle.AnchorPoint = Vector2.new(0.5, 0.5)
	circle.Position = UDim2.fromScale(if isLeft then 1 else 0, 0.5)
	circle.Size = UDim2.fromOffset(size, size)
	addCorner(circle)
	local line = Instance.new("UIStroke")
	line.Color = GOLD
	line.Thickness = RING_WIDTH
	local gradient = Instance.new("UIGradient")
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.499, 1),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(1, 0),
	})
	gradient.Parent = line
	line.Parent = circle
	circle.Parent = window
	window.Parent = parent
	return { Gradient = gradient, Line = line, IsLeft = isLeft }
end

local function setRing(button: Button, share: number)
	local degrees = math.clamp(share, 0, 1) * 360
	for _, half in button.Halves do
		half.Line.Enabled = degrees > 0
		half.Gradient.Rotation = if half.IsLeft
			then math.max(degrees, 180) - 180
			else math.min(degrees, 180) - 180
	end
end

local function addText(name: string, size: number, parent: GuiObject): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = FONT
	label.TextSize = size
	label.TextColor3 = CREAM
	label.Text = ""
	label.ZIndex = 4
	local edge = Instance.new("UIStroke")
	edge.Color = INK
	edge.Thickness = 2
	edge.Parent = label
	label.Parent = parent
	return label
end

--[[
	Builds a button that is hidden until it is shown.
]]
function Module.new(name: string, size: number, color: Color3, parent: Instance): Button
	local frame = Instance.new("TextButton")
	frame.Name = name
	frame.Text = ""
	frame.AutoButtonColor = false
	frame.Selectable = false
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Size = UDim2.fromOffset(size, size)
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Visible = false
	addCorner(frame)
	local edge = Instance.new("UIStroke")
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Color = INK
	edge.Thickness = 3
	edge.Parent = frame
	local glowFrame = Instance.new("Frame")
	glowFrame.Name = "Glow"
	glowFrame.BackgroundTransparency = 1
	glowFrame.Size = UDim2.fromScale(1, 1)
	addCorner(glowFrame)
	local glow = Instance.new("UIStroke")
	glow.Color = CREAM
	glow.Thickness = 8
	glow.Transparency = 1
	glow.Parent = glowFrame
	glowFrame.Parent = frame
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	local word = addText("Word", if size > 80 then 17 else 15, frame)
	word.AnchorPoint = Vector2.new(0.5, 1)
	word.Position = UDim2.new(0.5, 0, 1, -4)
	word.Size = UDim2.new(1, 0, 0, 18)
	local seconds = addText("Seconds", if size > 80 then 34 else 27, frame)
	seconds.AnchorPoint = Vector2.new(0.5, 0.5)
	seconds.Position = UDim2.fromScale(0.5, 0.42)
	seconds.Size = UDim2.fromScale(1, 0.6)
	local button: Button = {
		Frame = frame,
		Scale = scale,
		Picture = nil,
		PictureKey = nil,
		Word = word,
		Seconds = seconds,
		Halves = { addHalf(true, size, frame), addHalf(false, size, frame) },
		Glow = glow,
		Color = color,
		IsReady = true,
		LongestWait = 0,
	}
	setRing(button, 0)
	frame.Parent = parent
	return button
end

--[[
	Puts a picture on a button. The same key again keeps the one that is there.
]]
function Module.setPicture(button: Button, key: string, add: (parent: Instance) -> GuiObject?)
	if button.PictureKey == key then
		return
	end
	button.PictureKey = key
	if button.Picture then
		button.Picture:Destroy()
	end
	local picture = add(button.Frame)
	button.Picture = picture
	if picture then
		picture.AnchorPoint = Vector2.new(0.5, 0.5)
		picture.Position = UDim2.fromScale(0.5, 0.41)
		picture.Size = UDim2.fromScale(0.62, 0.62)
		picture.ZIndex = 2
	end
end

local function celebrate(button: Button)
	if not GuiService.ReducedMotionEnabled then
		button.Scale.Scale = POP_SCALE
		TweenService:Create(button.Scale, SPRING_INFO, { Scale = 1 }):Play()
	end
	if button.Glow.Color == GOLD then
		return
	end
	button.Glow.Transparency = 0
	TweenService:Create(button.Glow, GLOW_INFO, { Transparency = 1 }):Play()
end

--[[
	Shows what the button does and how long until it can. Call it every frame.
]]
function Module.update(button: Button, state: State)
	local isWaiting = state.Wait > 0
	local isReady = not isWaiting and not state.IsEmpty
	button.LongestWait = if isWaiting then math.max(button.LongestWait, state.Wait) else 0
	if isWaiting then
		setRing(button, 1 - state.Wait / button.LongestWait)
	else
		setRing(button, state.Charge or 0)
	end
	button.Seconds.Text = if isWaiting then tostring(math.ceil(state.Wait)) else ""
	button.Word.Text = state.Word
	button.Frame.BackgroundTransparency = if isReady then 0 else WAITING_TRANSPARENCY
	local picture = button.Picture
	if picture and picture:IsA("ViewportFrame") then
		picture.ImageTransparency = if isReady then 0 else 0.6
	end
	if isReady and not button.IsReady and button.Frame.Visible then
		celebrate(button)
	end
	button.IsReady = isReady
	if state.IsSpecial then
		const swing = if GuiService.ReducedMotionEnabled
			then 0
			else math.sin(os.clock() * SPECIAL_SPEED) * SPECIAL_SWING
		button.Glow.Color = GOLD
		button.Glow.Transparency = if isReady then SPECIAL_GLOW + swing else 1
	end
end

function Module.press(button: Button)
	local sunk = if GuiService.ReducedMotionEnabled then CALM_PRESS_SCALE else PRESS_SCALE
	TweenService:Create(button.Scale, PRESS_INFO, { Scale = sunk }):Play()
end

function Module.release(button: Button)
	TweenService:Create(button.Scale, SPRING_INFO, { Scale = 1 }):Play()
end

--[[
	Shakes the button a little: not yet.
]]
function Module.deny(button: Button)
	local frame = button.Frame
	if GuiService.ReducedMotionEnabled or frame:GetAttribute("IsShaking") then
		return
	end
	frame:SetAttribute("IsShaking", true)
	local home = frame.Position
	local shake = TweenService:Create(
		frame,
		DENY_INFO,
		{ Position = home + UDim2.fromOffset(DENY_PIXELS, 0) }
	)
	shake.Completed:Once(function()
		frame.Position = home
		frame:SetAttribute("IsShaking", nil)
	end)
	shake:Play()
end

return Module
