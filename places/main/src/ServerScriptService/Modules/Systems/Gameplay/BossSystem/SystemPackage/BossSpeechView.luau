--!strict

const TextService = game:GetService("TextService")

export type SpeechBubble = {
	Frame: Frame,
	Text: TextLabel,
	Scale: UIScale,
}

const PAPER = Color3.fromRGB(255, 246, 228)
const INK = Color3.fromRGB(46, 28, 38)
const FONT = Enum.Font.FredokaOne
const TEXT_SIZE = 17
const SMALL_TEXT_SIZE = 14
const SMALL_PARENT = 520 -- a phone's width of health bar
const PADDING = Vector2.new(10, 6)
const LETTERS_PER_SECOND = 34
const POP_SECONDS = 0.18
const TIMER_ROOM = 48 -- each side of the middle, where the timer is

local Module = {}

--[[
	Builds a speech bubble that hangs from under a picture at the top left of a frame.
]]
function Module.build(parent: Frame): SpeechBubble
	local frame = Instance.new("Frame")
	frame.Name = "Speech"
	frame.BackgroundColor3 = PAPER
	frame.BorderSizePixel = 0
	frame.Position = UDim2.new(0, 0, 1, 12)
	frame.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame
	local edge = Instance.new("UIStroke")
	edge.Color = INK
	edge.Thickness = 2.5
	edge.Parent = frame
	local scale = Instance.new("UIScale")
	scale.Parent = frame

	local tail = Instance.new("Frame")
	tail.Name = "Tail"
	tail.AnchorPoint = Vector2.new(0.5, 0.5)
	tail.BackgroundColor3 = PAPER
	tail.BorderSizePixel = 0
	tail.Position = UDim2.fromOffset(30, 0)
	tail.Rotation = 45
	tail.Size = UDim2.fromOffset(12, 12)
	tail.Parent = frame

	local text = Instance.new("TextLabel")
	text.Name = "Text"
	text.BackgroundTransparency = 1
	text.Font = FONT
	text.AnchorPoint = Vector2.new(0.5, 0.5)
	text.Position = UDim2.fromScale(0.5, 0.5)
	text.Size = UDim2.new(1, -PADDING.X * 2, 1, -PADDING.Y * 2)
	text.Text = ""
	text.TextColor3 = INK
	text.TextWrapped = true
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.ZIndex = 2
	text.Parent = frame

	frame.Parent = parent
	return { Frame = frame, Text = text, Scale = scale }
end

--[[
	Shows a line as it is spoken, at a number of seconds into it, or nothing. Returns
	whether it still is speaking.
]]
function Module.show(bubble: SpeechBubble, line: string?, age: number): boolean
	bubble.Frame.Visible = line ~= nil
	if not line then
		return false
	end
	local parent = bubble.Frame.Parent :: Frame
	local size = if parent.AbsoluteSize.X < SMALL_PARENT then SMALL_TEXT_SIZE else TEXT_SIZE
	local room = Vector2.new(parent.AbsoluteSize.X / 2 - TIMER_ROOM - PADDING.X * 2, math.huge)
	local bounds = TextService:GetTextSize(line, size, FONT, room)
	bubble.Frame.Size = UDim2.fromOffset(bounds.X + PADDING.X * 2 + 2, bounds.Y + PADDING.Y * 2)
	bubble.Text.Text = line
	bubble.Text.TextSize = size
	local letters = math.floor(math.max(age, 0) * LETTERS_PER_SECOND)
	bubble.Text.MaxVisibleGraphemes = letters
	local share = math.clamp(age / POP_SECONDS, 0, 1)
	bubble.Scale.Scale = 0.6 + 0.4 * share * (2 - share)
	return letters < #line
end

return Module
