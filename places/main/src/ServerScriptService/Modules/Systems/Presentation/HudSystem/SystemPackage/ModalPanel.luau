--!strict

const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")
const TweenService = game:GetService("TweenService")
const UserInputService = game:GetService("UserInputService")

const HudView = require("./HudView")
const ShopParts =
	require("@game/ServerScriptService/Modules/Systems/Core/OpnSystem/SystemPackage/ShopParts")

-- The colors and lettering of ShopParts, so every panel looks like the shop.
const PANEL_COLOR = Color3.fromRGB(34, 26, 52)
const GOLD = Color3.fromRGB(255, 205, 84)
const CLOSE_COLOR = Color3.fromRGB(255, 120, 140)
const MARGIN = 24
-- A low screen gets a lower panel rather than a tiny one.
const LEAST_HEIGHT = 250
const LOW_MARGIN = 8
const LEAST_SCALE = 0.4
const MOST_SCALE = 1.6
const SHADE = Color3.fromRGB(16, 10, 28)
const SHADE_TRANSPARENCY = 0.55
const OPEN_INFO = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
-- How far below its place a panel slides in from, as a share of the screen.
const OPEN_DROP = 0.05

type Open = { Name: string, Close: () -> () }

local Module = {}

local current: Open? = nil

local function addCorner(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

function Module.close()
	local open = current
	current = nil
	if open then
		open.Close()
	end
end

--[[
	Whether a panel is open, or any panel without a name.
]]
function Module.isOpen(name: string?): boolean
	return current ~= nil and (name == nil or current.Name == name)
end

local function fitToScreen(gui: ScreenGui, panel: Frame, size: Vector2, isWhole: boolean)
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local function refresh()
		local space = gui.AbsoluteSize
		local across = space.X / (size.X + MARGIN)
		local fit = math.min(across, space.Y / (size.Y + MARGIN))
		local height = size.Y
		if isWhole then
			fit = math.min(across, (space.Y - LOW_MARGIN) / size.Y)
		elseif fit < 1 and across > fit then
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

-- The town goes dim behind a panel, and a tap on it closes the panel.
local function addShade(gui: ScreenGui): TextButton
	local shade = Instance.new("TextButton")
	shade.Name = "Shade"
	shade.Text = ""
	shade.AutoButtonColor = false
	shade.Selectable = false
	shade.BackgroundColor3 = SHADE
	shade.BackgroundTransparency = SHADE_TRANSPARENCY
	shade.BorderSizePixel = 0
	-- Past the edges, so it covers the notch and the top bar as well.
	shade.AnchorPoint = Vector2.new(0.5, 0.5)
	shade.Position = UDim2.fromScale(0.5, 0.5)
	shade.Size = UDim2.fromScale(2, 2)
	shade.Activated:Connect(Module.close)
	shade.Parent = gui
	return shade
end

--[[
	Opens a panel in the middle of the screen in place of any other one, and
	returns it. It closes with its X, a tap beside it, or B on a gamepad. On a low screen it is
	shorter than asked, so whatever is inside should scroll or stretch. What can do
	neither asks for IsWhole, which makes all of it smaller instead.
]]
function Module.open(
	name: string,
	title: string,
	size: Vector2,
	options: { IsWhole: boolean? }?
): Frame
	-- Going from one panel to another only changes what is inside.
	local isFirst = current == nil
	Module.close()
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.DisplayOrder = 10
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local shade = addShade(gui)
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
	edge.Color = GOLD
	edge.Thickness = 3
	edge.Parent = panel
	panel.Parent = gui

	local heading = Instance.new("TextLabel")
	heading.Name = "Title"
	heading.BackgroundTransparency = 1
	heading.Font = Enum.Font.PermanentMarker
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
	exit.Font = Enum.Font.PermanentMarker
	exit.TextSize = 24
	exit.TextColor3 = PANEL_COLOR
	exit.BackgroundColor3 = CLOSE_COLOR
	exit.BorderSizePixel = 0
	exit.AnchorPoint = Vector2.new(1, 0)
	exit.Position = UDim2.new(1, -12, 0, 8)
	exit.Size = UDim2.fromOffset(52, 46)
	addCorner(exit, 12)
	HudView.addRim(exit, CLOSE_COLOR, 12)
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
	fitToScreen(gui, panel, size, options ~= nil and options.IsWhole == true)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	if isFirst and not GuiService.ReducedMotionEnabled then
		panel.Position = UDim2.fromScale(0.5, 0.5 + OPEN_DROP)
		shade.BackgroundTransparency = 1
		TweenService:Create(panel, OPEN_INFO, { Position = UDim2.fromScale(0.5, 0.5) }):Play()
		TweenService:Create(shade, OPEN_INFO, { BackgroundTransparency = SHADE_TRANSPARENCY })
			:Play()
	end
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = exit
	end
	current = {
		Name = name,
		Close = function()
			gui:Destroy()
		end,
	}
	return panel
end

--[[
	Opens a shop screen of the OPN kind in place of any other panel.
]]
function Module.openShop(name: string, title: string): ShopParts.Screen
	Module.close()
	local open: Open
	local screen = ShopParts.open(title, function()
		if current == open then
			current = nil
		end
	end)
	screen.Gui.Name = name
	open = { Name = name, Close = screen.Close }
	current = open
	return screen
end

return Module
