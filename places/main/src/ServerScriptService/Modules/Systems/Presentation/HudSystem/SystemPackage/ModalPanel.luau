--!strict

const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")
const UserInputService = game:GetService("UserInputService")

const HudView = require("./HudView")

const PANEL_COLOR = Color3.fromRGB(52, 36, 48)
const GOLD = Color3.fromRGB(255, 205, 84)
const PINK = Color3.fromRGB(255, 160, 185)
const EDGE_COLOR = Color3.fromRGB(236, 206, 214)
const MARGIN = 24
-- A low screen gets a lower panel rather than a tiny one.
const LEAST_HEIGHT = 250
const LOW_MARGIN = 8
const LEAST_SCALE = 0.4
const MOST_SCALE = 1.6

type Open = { Name: string, Gui: ScreenGui }

local Module = {}

local current: Open? = nil

local function addCorner(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

function Module.close()
	if current then
		current.Gui:Destroy()
		current = nil
	end
end

--[[
	Whether a panel is open, or any panel without a name.
]]
function Module.isOpen(name: string?): boolean
	return current ~= nil and (name == nil or current.Name == name)
end

local function fitToScreen(gui: ScreenGui, panel: Frame, size: Vector2)
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local function refresh()
		local space = gui.AbsoluteSize
		local across = space.X / (size.X + MARGIN)
		local fit = math.min(across, space.Y / (size.Y + MARGIN))
		local height = size.Y
		if fit < 1 and across > fit then
			local lowest = (space.Y - LOW_MARGIN) / LEAST_HEIGHT
			fit = math.min(across, 1, lowest)
			height = math.min((space.Y - LOW_MARGIN) / fit, size.Y)
		end
		scale.Scale = math.clamp(fit, LEAST_SCALE, MOST_SCALE)
		panel.Size = UDim2.fromOffset(size.X, height)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(refresh)
	refresh()
end

--[[
	Opens a panel in the middle of the screen in place of any other one, and
	returns it. It closes with its X or with B on a gamepad. On a low screen it is
	shorter than asked, so whatever is inside should scroll or stretch.
]]
function Module.open(name: string, title: string, size: Vector2): Frame
	Module.close()
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.DisplayOrder = 10
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	-- Taps on the panel must not reach the game behind it.
	panel.Active = true
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(size.X, size.Y)
	panel.BackgroundColor3 = PANEL_COLOR
	panel.BorderSizePixel = 0
	addCorner(panel, 20)
	local edge = Instance.new("UIStroke")
	edge.Color = EDGE_COLOR
	edge.Thickness = 3
	edge.Parent = panel
	panel.Parent = gui

	local heading = Instance.new("TextLabel")
	heading.Name = "Title"
	heading.BackgroundTransparency = 1
	heading.Font = Enum.Font.FredokaOne
	heading.Text = title
	heading.TextSize = 28
	heading.TextColor3 = GOLD
	heading.TextXAlignment = Enum.TextXAlignment.Left
	heading.Position = UDim2.fromOffset(24, 10)
	heading.Size = UDim2.fromOffset(200, 38)
	heading.Parent = panel

	local exit = Instance.new("TextButton")
	exit.Name = "Close"
	exit.Text = "X"
	exit.Font = Enum.Font.FredokaOne
	exit.TextSize = 24
	exit.TextColor3 = PANEL_COLOR
	exit.BackgroundColor3 = PINK
	exit.BorderSizePixel = 0
	exit.AnchorPoint = Vector2.new(1, 0)
	exit.Position = UDim2.new(1, -12, 0, 8)
	exit.Size = UDim2.fromOffset(52, 46)
	addCorner(exit, 12)
	HudView.addRim(exit, PINK, 12)
	exit.Activated:Connect(Module.close)
	exit.Parent = panel

	local connection = UserInputService.InputBegan:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.ButtonB then
			Module.close()
		end
	end)
	gui.Destroying:Connect(function()
		connection:Disconnect()
	end)
	fitToScreen(gui, panel, size)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = exit
	end
	current = { Name = name, Gui = gui }
	return panel
end

return Module
