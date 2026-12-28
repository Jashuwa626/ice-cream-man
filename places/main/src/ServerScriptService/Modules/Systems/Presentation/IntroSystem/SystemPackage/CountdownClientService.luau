--!strict

const Players = game:GetService("Players")
const TweenService = game:GetService("TweenService")

-- The same brush script as the map's name.
const FONT = Font.fromEnum(Enum.Font.PermanentMarker)
const SHADOW = Color3.fromRGB(28, 14, 20)
const PALE = Color3.fromRGB(255, 246, 224)
const HEIGHT = 0.36 -- of the screen
-- Roblox draws no text larger than this, so a scale does the rest.
const TEXT_SIZE = 100
const LAND_SECONDS = 0.22
const LEAVE_SECONDS = 0.2
const GO_COLOR = Color3.fromRGB(92, 214, 96)
-- Hotter with every second.
const COLORS: { [string]: Color3? } = {
	["3"] = Color3.fromRGB(255, 206, 74),
	["2"] = Color3.fromRGB(255, 146, 40),
	["1"] = Color3.fromRGB(240, 70, 44),
}

local Module = {}

local current: ScreenGui? = nil

local function addLabel(parent: Instance, text: string, order: number): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = FONT
	label.Text = text
	label.TextSize = TEXT_SIZE
	label.ZIndex = order
	label.Parent = parent
	return label
end

--[[
	Slams a word onto the middle of the screen in place of the last one. Plain
	keeps it still.
]]
function Module:ShowAsync(text: string, seconds: number, isPlain: boolean)
	if current then
		current:Destroy()
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "Countdown"
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 21
	current = gui

	local holder = Instance.new("CanvasGroup")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.4)
	holder.Size = UDim2.fromOffset(TEXT_SIZE * 3.4, TEXT_SIZE * 1.8)
	holder.Parent = gui
	local size = workspace.CurrentCamera.ViewportSize.Y * HEIGHT / TEXT_SIZE
	local scale = Instance.new("UIScale")
	scale.Scale = size
	scale.Parent = holder
	local shadow = addLabel(holder, text, 1)
	shadow.TextColor3 = SHADOW
	shadow.Position = UDim2.new(0.5, 4, 0.5, 5)
	local face = addLabel(holder, text, 2)
	face.TextColor3 = Color3.new(1, 1, 1)
	local ink = Instance.new("UIGradient")
	ink.Rotation = 90
	ink.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, PALE),
		ColorSequenceKeypoint.new(0.3, PALE),
		ColorSequenceKeypoint.new(0.7, COLORS[text] or GO_COLOR),
		ColorSequenceKeypoint.new(1, COLORS[text] or GO_COLOR),
	})
	ink.Parent = face
	local outline = Instance.new("UIStroke")
	outline.Color = SHADOW
	outline.Thickness = 3
	outline.Parent = face

	if not isPlain then
		scale.Scale = size * 1.7
		holder.Rotation = -7
		holder.GroupTransparency = 0.6
		local landing = TweenInfo.new(LAND_SECONDS, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		TweenService:Create(scale, landing, { Scale = size }):Play()
		TweenService:Create(holder, landing, { Rotation = 0, GroupTransparency = 0 }):Play()
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	task.wait(seconds - LEAVE_SECONDS)
	if current == gui then
		TweenService:Create(holder, TweenInfo.new(LEAVE_SECONDS), { GroupTransparency = 1 }):Play()
		task.wait(LEAVE_SECONDS)
	end
	gui:Destroy()
	if current == gui then
		current = nil
	end
end

return Module
