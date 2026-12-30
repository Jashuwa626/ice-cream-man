--!strict

--[[
	The button that skips a scene. It has to be held, by a key, a gamepad button,
	a mouse, or a finger.
]]

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")
const UserInputService = game:GetService("UserInputService")

const SkipRules = require("./SkipRules")

-- Escape isn't here because Roblox keeps it for its own menu.
const HOLD_KEYS = { Enum.KeyCode.Space, Enum.KeyCode.Return, Enum.KeyCode.ButtonB }
const BACK_COLOR = Color3.fromRGB(20, 18, 28)
const FILL_COLOR = Color3.fromRGB(255, 214, 64)
const MARGIN = 24
const WAITING_TEXT = "WAITING FOR THE OTHERS"

type Parts = { Gui: ScreenGui, Button: TextButton, Fill: Frame, Label: TextLabel }

local Module = {}

local parts: Parts? = nil
local onSkipped: (() -> ())? = nil
-- What holds the button down: a key, or the finger or mouse on it.
local holder: InputObject? = nil
local heldSince = 0
local hasSkipped = false

local function getText(): string
	if hasSkipped then
		return WAITING_TEXT
	end
	local input = UserInputService.PreferredInput
	return if input == Enum.PreferredInput.Touch
		then "HOLD TO SKIP"
		elseif input == Enum.PreferredInput.Gamepad then "HOLD B TO SKIP"
		else "HOLD SPACE TO SKIP"
end

local function layOut()
	if not parts then
		return
	end
	-- A touch screen has its jump button in the lower corner.
	local isTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local edge = if isTouch then 0 else 1
	parts.Button.AnchorPoint = Vector2.new(1, edge)
	parts.Button.Position = UDim2.new(1, -MARGIN, edge, if isTouch then MARGIN else -MARGIN)
	parts.Label.Text = getText()
end

local function press(input: InputObject)
	if onSkipped and not hasSkipped and not holder then
		holder = input
		heldSince = os.clock()
	end
end

local function build(): Parts
	local gui = Instance.new("ScreenGui")
	gui.Name = "SkipHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 40
	gui.Enabled = false

	local button = Instance.new("TextButton")
	button.Name = "Skip"
	button.Size = UDim2.fromOffset(250, 52)
	button.BackgroundColor3 = BACK_COLOR
	button.BackgroundTransparency = 0.25
	button.AutoButtonColor = false
	button.ClipsDescendants = true
	button.Text = ""
	-- A held key must not press it a second time as the selected button.
	button.Selectable = false
	button.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = button

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = FILL_COLOR
	fill.BackgroundTransparency = 0.35
	fill.BorderSizePixel = 0
	fill.Parent = button
	corner:Clone().Parent = fill

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextSize = 18
	label.ZIndex = 2
	label.Parent = button
	local outline = Instance.new("UIStroke")
	outline.Thickness = 1.5
	outline.Parent = label

	button.InputBegan:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			press(input)
		end
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return { Gui = gui, Button = button, Fill = fill, Label = label }
end

local function onInputEnded(input: InputObject)
	if input == holder then
		holder = nil
	end
end

local function onRenderStepped()
	if not parts or not onSkipped or hasSkipped then
		return
	end
	local progress = if holder
		then math.min((os.clock() - heldSince) / SkipRules.HoldSeconds, 1)
		else 0
	parts.Fill.Size = UDim2.fromScale(progress, 1)
	if progress < 1 then
		return
	end
	hasSkipped = true
	holder = nil
	layOut()
	local remote = ReplicatedStorage:FindFirstChild(SkipRules.RemoteName)
	if remote and remote:IsA("RemoteEvent") then
		remote:FireServer()
	end
	task.spawn(onSkipped)
end

--[[
	Offers to skip the scene that just started, and calls back once the player has.
	The scene goes on for the others until they have too.
]]
function Module:Show(callback: () -> ())
	hasSkipped = false
	holder = nil
	onSkipped = callback
	if parts then
		layOut()
		parts.Gui.Enabled = true
	end
end

function Module:Hide()
	onSkipped = nil
	holder = nil
	if parts then
		parts.Gui.Enabled = false
	end
end

function Module:Start()
	UserInputService.InputBegan:Connect(function(input)
		-- The jump key counts as used by the game, so typing is what to rule out.
		if table.find(HOLD_KEYS, input.KeyCode) and not UserInputService:GetFocusedTextBox() then
			press(input)
		end
	end)
	UserInputService.InputEnded:Connect(onInputEnded)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layOut)
	RunService.RenderStepped:Connect(onRenderStepped)
	task.spawn(function()
		parts = build()
		layOut()
		if parts and onSkipped then
			parts.Gui.Enabled = true
		end
	end)
end

return Module
