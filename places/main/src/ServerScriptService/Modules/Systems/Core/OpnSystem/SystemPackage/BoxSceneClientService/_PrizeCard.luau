--!strict

--[[
	The button to skip a player's own scene in the world, and what they got once it is out.
]]

const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")
const UserInputService = game:GetService("UserInputService")

const ShopParts = require("../ShopParts")

export type Card = {
	Gui: ScreenGui,
	Show: (name: string, line: string, color: Color3) -> (),
	Skip: TextButton,
}

const PANEL_COLOR = Color3.fromRGB(34, 26, 52)
const QUIET = Color3.fromRGB(150, 140, 175)
const SIZE = Vector2.new(380, 84)
const FULL_SIZE_HEIGHT = 600
const LEAST_SCALE = 0.75

local Module = {}

function Module.open(): Card
	local gui = Instance.new("ScreenGui")
	gui.Name = "OpnBoxCard"
	gui.DisplayOrder = 15
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local row = Instance.new("Frame")
	row.Name = "Row"
	row.BackgroundTransparency = 1
	row.AnchorPoint = Vector2.new(0.5, 1)
	row.Position = UDim2.new(0.5, 0, 1, -14)
	row.Size = UDim2.fromOffset(SIZE.X + 142, SIZE.Y)
	local scale = Instance.new("UIScale")
	scale.Parent = row
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 12)
	layout.Parent = row

	local panel = Instance.new("Frame")
	panel.Name = "Prize"
	panel.Visible = false
	panel.LayoutOrder = 1
	panel.Size = UDim2.fromOffset(SIZE.X, SIZE.Y)
	panel.BackgroundColor3 = PANEL_COLOR
	panel.BackgroundTransparency = 0.1
	panel.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 20)
	corner.Parent = panel
	local edge = Instance.new("UIStroke")
	edge.Thickness = 4
	edge.Parent = panel
	local name =
		ShopParts.addTitle(panel, "", 32, UDim2.fromOffset(12, 8), UDim2.new(1, -24, 0, 38))
	name.TextXAlignment = Enum.TextXAlignment.Center
	local line =
		ShopParts.addText(panel, "", 19, UDim2.fromOffset(12, 48), UDim2.new(1, -24, 0, 24))
	line.TextXAlignment = Enum.TextXAlignment.Center
	panel.Parent = row
	local skip = ShopParts.addButton(row, "SKIP", QUIET, UDim2.new(), UDim2.fromOffset(130, 60))
	skip.Name = "Skip"
	skip.LayoutOrder = 2
	row.Parent = gui

	local function fit()
		scale.Scale = math.clamp(gui.AbsoluteSize.Y / FULL_SIZE_HEIGHT, LEAST_SCALE, 1)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	fit()
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = skip
	end
	return {
		Gui = gui,
		Skip = skip,
		Show = function(newName: string, newLine: string, color: Color3)
			name.Text = newName
			name.TextColor3 = color
			line.Text = newLine
			edge.Color = color
			panel.Visible = true
		end,
	}
end

return Module
