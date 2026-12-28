--!strict

const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")
const RunService = game:GetService("RunService")
const UserInputService = game:GetService("UserInputService")

const DIM = Color3.fromRGB(24, 14, 26)
const GOLD = Color3.fromRGB(255, 214, 96)
const PLUM = Color3.fromRGB(52, 36, 48)
const ROOM = 7
-- Wide enough to reach past the notch and the bar at the top of a phone.
const BEYOND = 400

local Module = {}

--[[
	Darkens the screen around one control and points at it, so there is only one
	thing to tap. getTarget runs every frame, since controls move and come and go.
	While it returns nil, nothing is dark. Returns a function that ends it.
]]
function Module.create(getTarget: () -> GuiObject?): () -> ()
	local gui = Instance.new("ScreenGui")
	gui.Name = "GuideSpotlight"
	gui.DisplayOrder = 30
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local shades: { TextButton } = {}
	for index = 1, 4 do
		-- Buttons, because they catch the taps that would miss the target.
		local shade = Instance.new("TextButton")
		shade.Name = "Shade" .. index
		shade.Text = ""
		shade.AutoButtonColor = false
		shade.Selectable = false
		shade.BackgroundColor3 = DIM
		shade.BackgroundTransparency = 0.45
		shade.BorderSizePixel = 0
		shade.Parent = gui
		shades[index] = shade
	end
	local ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.BackgroundTransparency = 1
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 18)
	corner.Parent = ring
	local stroke = Instance.new("UIStroke")
	stroke.Color = GOLD
	stroke.Thickness = 4
	stroke.Parent = ring
	ring.Parent = gui
	local arrow = Instance.new("TextLabel")
	arrow.Name = "Arrow"
	arrow.BackgroundTransparency = 1
	arrow.AnchorPoint = Vector2.new(0.5, 1)
	arrow.Size = UDim2.fromOffset(60, 44)
	arrow.Font = Enum.Font.FredokaOne
	arrow.Text = "\u{25BC}"
	arrow.TextSize = 46
	arrow.TextColor3 = GOLD
	local outline = Instance.new("UIStroke")
	outline.Color = PLUM
	outline.Thickness = 3
	outline.Parent = arrow
	arrow.Parent = gui

	local selected: GuiObject? = nil
	local function place(shade: TextButton, from: Vector2, to: Vector2)
		shade.Position = UDim2.fromOffset(from.X, from.Y)
		shade.Size = UDim2.fromOffset(math.max(to.X - from.X, 0), math.max(to.Y - from.Y, 0))
	end
	local function update()
		local target = getTarget()
		gui.Enabled = target ~= nil
		if not target then
			return
		end
		local from = target.AbsolutePosition - gui.AbsolutePosition - Vector2.one * ROOM
		local to = from + target.AbsoluteSize + Vector2.one * ROOM * 2
		local far = gui.AbsoluteSize + Vector2.one * BEYOND
		place(shades[1], Vector2.one * -BEYOND, Vector2.new(far.X, from.Y))
		place(shades[2], Vector2.new(-BEYOND, to.Y), far)
		place(shades[3], Vector2.new(-BEYOND, from.Y), Vector2.new(from.X, to.Y))
		place(shades[4], Vector2.new(to.X, from.Y), Vector2.new(far.X, to.Y))
		ring.Position = UDim2.fromOffset(from.X, from.Y)
		ring.Size = UDim2.fromOffset(to.X - from.X, to.Y - from.Y)
		local wave = if GuiService.ReducedMotionEnabled then 0 else math.sin(os.clock() * 6)
		stroke.Thickness = 4 + wave
		-- Under a control at the top of the screen there is more room.
		local isAbove = from.Y > 60
		arrow.Rotation = if isAbove then 0 else 180
		arrow.Position = UDim2.fromOffset(
			(from.X + to.X) / 2,
			if isAbove then from.Y - 4 + wave * 5 else to.Y + 48 + wave * 5
		)
		local hasGamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
		if hasGamepad and target ~= selected then
			selected = target
			GuiService.SelectedObject = target
		end
	end
	local connection = RunService.RenderStepped:Connect(update)
	gui.Enabled = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return function()
		connection:Disconnect()
		gui:Destroy()
	end
end

return Module
