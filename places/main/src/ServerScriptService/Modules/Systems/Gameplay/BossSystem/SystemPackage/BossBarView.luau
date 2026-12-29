--!strict

const BossSculpture = require("./BossSculpture")
const BossTypes = require("./BossTypes")
const ModelPicture = require("@game/ServerScriptService/Modules/Utilities/ModelPicture")

export type BossBar = {
	Gui: ScreenGui,
	Name: TextLabel,
	Count: TextLabel,
	Fill: Frame,
	Under: Frame,
	Trail: Frame,
	Portrait: Frame,
}

-- The health is a stack of bars, each with its own color, and the one on top drains
-- first.
const LAYERS = 3
const COLORS = {
	Color3.fromRGB(226, 52, 60),
	Color3.fromRGB(240, 124, 40),
	Color3.fromRGB(240, 196, 52),
	Color3.fromRGB(96, 200, 88),
	Color3.fromRGB(64, 156, 226),
	Color3.fromRGB(164, 92, 220),
}
const INK = Color3.fromRGB(30, 20, 28)
const GOLD = Color3.fromRGB(240, 190, 84)
const FONT = Enum.Font.FredokaOne
const LARGEST_WIDTH = 620
const PORTRAIT_SIZE = 62

local Module = {}

-- How far down the rest of the screen's top has to start to clear the bar.
Module.Height = 72

local function createFrame(name: string, size: UDim2, position: UDim2, color: Color3): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Size = size
	frame.Position = position
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	return frame
end

local function addEdge(frame: GuiObject, color: Color3, thickness: number)
	local edge = Instance.new("UIStroke")
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Color = color
	edge.Thickness = thickness
	edge.Parent = frame
end

local function createText(name: string, size: number, parent: Instance): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = FONT
	label.TextSize = size
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = ""
	local stroke = Instance.new("UIStroke")
	stroke.Color = INK
	stroke.Thickness = 2.5
	stroke.Parent = label
	label.Parent = parent
	return label
end

--[[
	Builds the bar across the top of the screen, with a place for the boss's picture.
]]
function Module.build(parent: Instance): BossBar
	local gui = Instance.new("ScreenGui")
	gui.Name = "BossBar"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = 2
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false

	local holder =
		createFrame("Holder", UDim2.new(0.66, 0, 0, PORTRAIT_SIZE), UDim2.new(0.5, 0, 0, 6), INK)
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.BackgroundTransparency = 1
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(LARGEST_WIDTH, PORTRAIT_SIZE)
	limit.Parent = holder
	holder.Parent = gui

	local portrait =
		createFrame("Portrait", UDim2.fromOffset(PORTRAIT_SIZE, PORTRAIT_SIZE), UDim2.new(), INK)
	portrait.ZIndex = 3
	portrait.ClipsDescendants = true
	addEdge(portrait, GOLD, 3)
	local shade = Instance.new("UIGradient")
	shade.Color = ColorSequence.new(Color3.fromRGB(255, 180, 190), Color3.fromRGB(90, 50, 80))
	shade.Rotation = 90
	shade.Parent = portrait
	portrait.BackgroundColor3 = Color3.fromRGB(150, 70, 96)
	portrait.Parent = holder

	local name = createText("Name", 20, holder)
	name.Size = UDim2.new(1, -PORTRAIT_SIZE - 70, 0, 26)
	name.Position = UDim2.fromOffset(PORTRAIT_SIZE + 10, 0)
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.TextTruncate = Enum.TextTruncate.AtEnd
	local count = createText("Count", 20, holder)
	count.AnchorPoint = Vector2.new(1, 0)
	count.Size = UDim2.fromOffset(60, 26)
	count.Position = UDim2.fromScale(1, 0)
	count.TextXAlignment = Enum.TextXAlignment.Right

	local track = createFrame(
		"Track",
		UDim2.new(1, -PORTRAIT_SIZE - 3, 0, 26),
		UDim2.fromOffset(PORTRAIT_SIZE + 3, 30),
		INK
	)
	addEdge(track, GOLD, 2)
	track.Parent = holder
	local under = createFrame("Under", UDim2.fromScale(1, 1), UDim2.new(), INK)
	under.Parent = track
	local trail =
		createFrame("Trail", UDim2.fromScale(1, 1), UDim2.new(), Color3.fromRGB(255, 240, 220))
	trail.Parent = track
	local fill = createFrame("Fill", UDim2.fromScale(1, 1), UDim2.new(), COLORS[1])
	fill.Parent = track
	-- A light band along the top half, like a glass tube.
	local shine = createFrame("Shine", UDim2.fromScale(1, 0.4), UDim2.new(), Color3.new(1, 1, 1))
	shine.BackgroundTransparency = 0.72
	shine.Parent = track

	gui.Parent = parent
	return {
		Gui = gui,
		Name = name,
		Count = count,
		Fill = fill,
		Under = under,
		Trail = trail,
		Portrait = portrait,
	}
end

function Module.setBoss(bar: BossBar, look: BossTypes.Look)
	bar.Name.Text = look.Name
	local old = bar.Portrait:FindFirstChild("Picture")
	if old then
		old:Destroy()
	end
	local model = BossSculpture.build(look, true).Model
	-- A braid down to its knees would make its face tiny.
	local hair = model:FindFirstChild("Hair")
	if hair then
		hair.Parent = nil
	end
	local picture = ModelPicture.add(model, Vector3.new(-0.3, 0.02, -1), 0.8, bar.Portrait)
	if hair then
		hair.Parent = model
	end
	picture.Size = UDim2.fromScale(1, 1)
end

--[[
	Shows a share of health, and the share the pale trail behind it still has.
]]
function Module.setHealth(bar: BossBar, share: number, trailShare: number)
	local layers = math.clamp(share, 0, 1) * LAYERS
	local left = math.ceil(layers)
	local part = if left > 0 then layers - (left - 1) else 0
	bar.Fill.Size = UDim2.fromScale(part, 1)
	bar.Fill.BackgroundColor3 = COLORS[math.max(left, 1)]
	bar.Under.BackgroundColor3 = if left > 1 then COLORS[left - 1] else INK
	local below = math.max(left - 1, 0)
	bar.Trail.Size = UDim2.fromScale(math.clamp(trailShare * LAYERS - below, 0, 1), 1)
	bar.Count.Text = `x{left}`
end

return Module
