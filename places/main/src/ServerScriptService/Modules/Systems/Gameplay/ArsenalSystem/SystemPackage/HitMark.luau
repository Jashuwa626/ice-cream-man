--!strict

--[[
	The mark and the number that whoever lands a hit sees on top of their target. Each kind
	has a shape of its own, so it does not take telling colors apart.
]]

const Players = game:GetService("Players")
const RunService = game:GetService("RunService")
const TweenService = game:GetService("TweenService")

const HitTypes = require("./HitTypes")

type HitKind = HitTypes.HitKind

-- Something on the screen that stays over a spot in the world.
type Holder = { Frame: Frame, Position: Vector3, EndsAt: number }

type Style = {
	Color: Color3,
	Size: number, -- pixels
	Spikes: number, -- strokes around the middle
	HasRing: boolean,
	TextSize: number,
	Seconds: number,
}

const FONT = Enum.Font.FredokaOne
const WHITE = Color3.fromRGB(255, 255, 255)
const GOLD = Color3.fromRGB(255, 206, 60)
const INK = Color3.fromRGB(40, 28, 40)
const STYLES: { [HitKind]: Style } = {
	Normal = {
		Color = WHITE,
		Size = 54,
		Spikes = 4,
		HasRing = false,
		TextSize = 24,
		Seconds = 0.28,
	},
	Critical = {
		Color = GOLD,
		Size = 74,
		Spikes = 8,
		HasRing = false,
		TextSize = 36,
		Seconds = 0.42,
	},
	Final = {
		Color = GOLD,
		Size = 112,
		Spikes = 8,
		HasRing = true,
		TextSize = 44,
		Seconds = 0.75,
	},
}
const POP_INFO = TweenInfo.new(0.09, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
const NUMBER_SECONDS = 0.8

local Module = {}

local random = Random.new()
local holders: { Holder } = {}
local screen: ScreenGui? = nil

local function place(holder: Holder)
	local camera = workspace.CurrentCamera
	local point, isOnScreen = camera:WorldToViewportPoint(holder.Position)
	holder.Frame.Visible = isOnScreen
	holder.Frame.Position = UDim2.fromOffset(point.X, point.Y)
end

local function update()
	local now = os.clock()
	for index = #holders, 1, -1 do
		local holder = holders[index]
		if now >= holder.EndsAt then
			holder.Frame:Destroy()
			table.remove(holders, index)
		else
			place(holder)
		end
	end
end

local function getScreen(): ScreenGui
	if screen then
		return screen
	end
	local new = Instance.new("ScreenGui")
	new.Name = "HitMarks"
	new.ResetOnSpawn = false
	new.ScreenInsets = Enum.ScreenInsets.None
	new.DisplayOrder = -1
	new.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	screen = new
	RunService.PreRender:Connect(update)
	return new
end

local function createHolder(position: Vector3, size: number, seconds: number): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromOffset(size, size)
	local holder = { Frame = frame, Position = position, EndsAt = os.clock() + seconds }
	table.insert(holders, holder)
	place(holder)
	frame.Parent = getScreen()
	return frame
end

local function addSpike(degrees: number, length: number, color: Color3, parent: GuiObject)
	local angle = math.rad(degrees)
	local out = Vector2.new(math.cos(angle), math.sin(angle)) * 0.31
	local spike = Instance.new("Frame")
	spike.AnchorPoint = Vector2.new(0.5, 0.5)
	spike.Position = UDim2.fromScale(0.5 + out.X, 0.5 + out.Y)
	spike.Size = UDim2.fromScale(length, 0.09)
	spike.Rotation = degrees
	spike.BackgroundColor3 = color
	spike.BorderSizePixel = 0
	local outline = Instance.new("UIStroke")
	outline.Color = INK
	outline.Thickness = 1.5
	outline.Parent = spike
	spike.Parent = parent
end

local function showMark(position: Vector3, style: Style)
	local holder = createHolder(position, style.Size * 1.6, style.Seconds + 0.3)
	local mark = Instance.new("CanvasGroup")
	mark.BackgroundTransparency = 1
	mark.AnchorPoint = Vector2.new(0.5, 0.5)
	mark.Position = UDim2.fromScale(0.5, 0.5)
	mark.Size = UDim2.fromScale(1, 1)
	for index = 0, style.Spikes - 1 do
		-- The X stays the longest part, whatever else is around it.
		local isCross = style.Spikes == 4 or index % 2 == 0
		local degrees = 45 + index * 360 / style.Spikes
		addSpike(degrees, if isCross then 0.34 else 0.13, style.Color, mark)
	end
	if style.HasRing then
		local ring = Instance.new("Frame")
		ring.BackgroundTransparency = 1
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.fromScale(0.5, 0.5)
		ring.Size = UDim2.fromScale(0.3, 0.3)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = ring
		local line = Instance.new("UIStroke")
		line.Color = WHITE
		line.Thickness = 5
		line.Parent = ring
		ring.Parent = mark
		TweenService:Create(ring, TweenInfo.new(0.35, Enum.EasingStyle.Quart), {
			Size = UDim2.fromScale(0.94, 0.94),
		}):Play()
	end
	local scale = Instance.new("UIScale")
	scale.Scale = 0.35
	scale.Parent = mark
	mark.Parent = holder
	TweenService:Create(scale, POP_INFO, { Scale = 0.7 }):Play()
	task.delay(style.Seconds, function()
		TweenService:Create(mark, TweenInfo.new(0.16), { GroupTransparency = 1 }):Play()
	end)
end

local function showNumber(position: Vector3, damage: number, style: Style)
	local holder = createHolder(position, 120, NUMBER_SECONDS + 0.2)
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = FONT
	label.Text = tostring(damage)
	label.TextSize = style.TextSize
	label.TextColor3 = style.Color
	local outline = Instance.new("UIStroke")
	outline.Color = INK
	outline.Thickness = 2.5
	outline.Parent = label
	label.Parent = holder
	-- Each one leaves its own way, so the next never covers it.
	local side = random:NextNumber(-70, 70)
	TweenService:Create(label, TweenInfo.new(NUMBER_SECONDS, Enum.EasingStyle.Quart), {
		Position = UDim2.fromOffset(side, random:NextNumber(-90, -60)),
	}):Play()
	task.delay(NUMBER_SECONDS * 0.6, function()
		local fade = TweenInfo.new(NUMBER_SECONDS * 0.4)
		TweenService:Create(label, fade, { TextTransparency = 1 }):Play()
		TweenService:Create(outline, fade, { Transparency = 1 }):Play()
	end)
end

--[[
	Shows a hit at a spot. Without damage, as with a stun, there is no number.
]]
function Module.show(position: Vector3, damage: number, kind: HitKind)
	local style = STYLES[kind]
	showMark(position, style)
	if damage > 0 then
		showNumber(position, damage, style)
	end
end

return Module
