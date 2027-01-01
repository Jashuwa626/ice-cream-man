--!strict

--[[
	How a button answers a press: it sinks while held and springs back. Gold stars pop
	out of it when something was bought or put on, and it shakes when that failed.
]]

const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")
const RunService = game:GetService("RunService")
const TweenService = game:GetService("TweenService")

type Parts = { Shade: Frame, Edge: UIStroke, Shift: UIPadding? }
type Mark = { Button: GuiButton, Center: Vector2, At: number }
type Star = { Label: TextLabel, Position: Vector2, Velocity: Vector2, Spin: number, Age: number }

const PRESS_INFO = TweenInfo.new(0.05, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
const RELEASE_INFO = TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
const SINK_PIXELS = 4
const SINK_SCALE = 0.92
const CALM_SCALE = 0.98
const SHADE_COLOR = Color3.fromRGB(28, 18, 34)
const SHADE_TRANSPARENCY = 0.82
const STAR_COLOR = Color3.fromRGB(255, 205, 84)
const STAR_EDGE = Color3.fromRGB(176, 108, 22)
const STAR_SECONDS = 0.8
const STAR_FALL = 900
const FEWEST_STARS = 6
const MOST_STARS = 8
-- Fast tapping reuses the oldest ones.
const POOL_SIZE = 24
const BURST_WAIT = 0.35
const SHAKE_SECONDS = 0.3
const SHAKE_DEGREES = 3
-- An equip that comes later than this wasn't the last press.
const MARK_SECONDS = 2.5

local Module = {}

local parts: { [GuiButton]: Parts? } = setmetatable({}, { __mode = "k" }) :: any
local mark: Mark? = nil
local stars: { Star } = {}
local freeLabels: { TextLabel } = {}
local gui: ScreenGui? = nil
local burstAt = -math.huge

local function getCenter(target: GuiObject): Vector2
	return target.AbsolutePosition + target.AbsoluteSize / 2
end

local function play(target: Instance, info: TweenInfo, goal: { [string]: any })
	TweenService:Create(target, info, goal):Play()
end

-- Drawn on top instead of making the button smaller, which would move its neighbors
-- in a row.
local function getParts(button: GuiButton): Parts
	local found = parts[button]
	if found and found.Shade.Parent then
		return found
	end
	local shade = Instance.new("Frame")
	shade.Name = "PressShade"
	shade.AnchorPoint = Vector2.new(0.5, 0.5)
	shade.Position = UDim2.fromScale(0.5, 0.5)
	shade.Size = UDim2.new(1, -2 * SINK_PIXELS, 1, -2 * SINK_PIXELS)
	shade.BackgroundColor3 = SHADE_COLOR
	shade.BackgroundTransparency = 1
	shade.BorderSizePixel = 0
	shade.ZIndex = 20
	local corner = button:FindFirstChildOfClass("UICorner")
	if corner then
		local inner = Instance.new("UICorner")
		inner.CornerRadius = corner.CornerRadius
		inner.Parent = shade
	end
	local edge = Instance.new("UIStroke")
	edge.Color = SHADE_COLOR
	edge.Transparency = 0.25
	edge.Thickness = 0
	edge.Enabled = false
	edge.Parent = shade
	shade.Parent = button
	local shift: UIPadding? = nil
	if not button:FindFirstChildOfClass("UIPadding") then
		local padding = Instance.new("UIPadding")
		padding.Parent = button
		shift = padding
	end
	local created: Parts = { Shade = shade, Edge = edge, Shift = shift }
	parts[button] = created
	return created
end

local function setPressed(button: GuiButton, isPressed: boolean)
	local isCalm = GuiService.ReducedMotionEnabled
	local info = if isPressed or isCalm then PRESS_INFO else RELEASE_INFO
	local scale = button:FindFirstChildOfClass("UIScale")
	if scale then
		local sunk = if isCalm then CALM_SCALE else SINK_SCALE
		play(scale, info, { Scale = if isPressed then sunk else 1 })
		return
	end
	if not isPressed and not parts[button] then
		return
	end
	local found = getParts(button)
	local depth = if isPressed and not isCalm then SINK_PIXELS else 0
	found.Edge.Enabled = depth > 0
	play(found.Edge, info, { Thickness = depth })
	play(
		found.Shade,
		info,
		{ BackgroundTransparency = if isPressed then SHADE_TRANSPARENCY else 1 }
	)
	if found.Shift then
		play(
			found.Shift,
			info,
			{ PaddingTop = UDim.new(0, depth), PaddingBottom = UDim.new(0, -depth) }
		)
	end
end

local function getGui(): ScreenGui
	if gui then
		return gui
	end
	local created = Instance.new("ScreenGui")
	created.Name = "Stars"
	created.DisplayOrder = 200
	created.ResetOnSpawn = false
	created.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	created.ClipToDeviceSafeArea = false
	created.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = created
	return created
end

local function takeLabel(): TextLabel
	local free = table.remove(freeLabels)
	if free then
		return free
	end
	local oldest = if #stars >= POOL_SIZE then table.remove(stars, 1) else nil
	if oldest then
		return oldest.Label
	end
	local label = Instance.new("TextLabel")
	label.Name = "Star"
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.Text = "★"
	label.TextColor3 = STAR_COLOR
	local edge = Instance.new("UIStroke")
	edge.Color = STAR_EDGE
	edge.Thickness = 1.5
	edge.Parent = label
	label.Parent = getGui()
	return label
end

local function moveStars(deltaTime: number)
	for index = #stars, 1, -1 do
		local star = stars[index]
		star.Age += deltaTime
		if star.Age >= STAR_SECONDS then
			star.Label.Visible = false
			table.insert(freeLabels, star.Label)
			table.remove(stars, index)
			continue
		end
		star.Velocity += Vector2.new(0, STAR_FALL * deltaTime)
		star.Position += star.Velocity * deltaTime
		star.Label.Position = UDim2.fromOffset(star.Position.X, star.Position.Y)
		star.Label.Rotation += star.Spin * deltaTime
		local fade = math.clamp(star.Age / STAR_SECONDS * 2.5 - 1.5, 0, 1)
		star.Label.TextTransparency = fade
		const edge = star.Label:FindFirstChildOfClass("UIStroke")
		if edge then
			edge.Transparency = fade
		end
	end
end

--[[
	Makes a button sink while it is held.
]]
function Module:Watch(button: GuiButton)
	local wasPressed = false
	button:GetPropertyChangedSignal("GuiState"):Connect(function()
		local isPressed = button.GuiState == Enum.GuiState.Press
		if isPressed == wasPressed then
			return
		end
		wasPressed = isPressed
		setPressed(button, isPressed)
		if isPressed then
			Module:Mark(button)
		end
	end)
	button.Activated:Connect(function()
		Module:Mark(button)
	end)
end

--[[
	Remembers a button as the last one used, for stars and shakes. Only needed when a
	key was pressed instead of the button itself.
]]
function Module:Mark(button: GuiButton)
	mark = { Button = button, Center = getCenter(button), At = os.clock() }
end

--[[
	Returns whether the last button was used just now.
]]
function Module:HasFreshMark(): boolean
	return mark ~= nil and os.clock() - mark.At < MARK_SECONDS
end

--[[
	Pops a few gold stars out of the last button. Nothing with reduced motion on.
]]
function Module:Burst()
	local now = os.clock()
	if not mark or GuiService.ReducedMotionEnabled or now - burstAt < BURST_WAIT then
		return
	end
	burstAt = now
	local target = mark.Button
	local isShown = target:IsDescendantOf(game) and target.AbsoluteSize.X > 0
	local center = (if isShown then getCenter(target) else mark.Center) - getGui().AbsolutePosition
	local reach = if isShown then target.AbsoluteSize.X * 0.35 else 30
	local count = math.random(FEWEST_STARS, MOST_STARS)
	for index = 1, count do
		local side = (index - 0.5) / count * 2 - 1
		local label = takeLabel()
		local size = math.random(20, 34)
		label.Size = UDim2.fromOffset(size, size)
		label.TextSize = size
		label.Rotation = math.random(0, 359)
		label.TextTransparency = 0
		label.Visible = true
		table.insert(stars, {
			Label = label,
			Position = center + Vector2.new(side * reach, -6),
			Velocity = Vector2.new(side * 170 + math.random(-40, 40), -math.random(230, 380)),
			Spin = math.random(-420, 420),
			Age = 0,
		})
	end
	moveStars(0)
end

--[[
	Shakes the last button a little.
]]
function Module:Shake()
	local button = mark and mark.Button
	if not button or GuiService.ReducedMotionEnabled then
		return
	end
	local startedAt = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local share = (os.clock() - startedAt) / SHAKE_SECONDS
		if share >= 1 then
			connection:Disconnect()
			button.Rotation = 0
			return
		end
		button.Rotation = math.sin(share * math.pi * 6) * SHAKE_DEGREES * (1 - share)
	end)
end

function Module:Init()
	RunService.RenderStepped:Connect(moveStars)
end

return Module
