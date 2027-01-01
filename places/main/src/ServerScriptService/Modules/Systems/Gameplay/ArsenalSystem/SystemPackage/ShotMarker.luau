--!strict

const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

export type Marker = { Part: Part, Lines: { UIStroke }, Ticks: Frame, Dot: Frame, Dots: { Part } }

const CANVAS = 400 -- pixels across, whatever the size of the blast
const LINE = 16
const WHITE = Color3.fromRGB(255, 255, 255)
const RED = Color3.fromRGB(255, 64, 64)
const INK = Color3.fromRGB(40, 24, 34)
const DOT_COLOR = Color3.fromRGB(255, 250, 225)
const DOT_SIZE = 0.9
const FLOW_SPEED = 1.2
const GAP = 0.2 -- above the surface it lies on

local Module = {}

local function addCircle(name: string, size: number, color: Color3, width: number, parent: Instance)
	local circle = Instance.new("Frame")
	circle.Name = name
	circle.AnchorPoint = Vector2.new(0.5, 0.5)
	circle.Position = UDim2.fromScale(0.5, 0.5)
	circle.Size = UDim2.fromOffset(size, size)
	circle.BackgroundTransparency = 1
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = circle
	local line = Instance.new("UIStroke")
	line.Color = color
	line.Thickness = width
	line.Parent = circle
	circle.Parent = parent
	return circle, line
end

--[[
	Builds the circle that shows where a shot will land, with room for a dotted path of
	some length. Nobody else sees it.
]]
function Module.new(dotCount: number?): Marker
	local part = Shapes.block("ShotMarker", Vector3.new(1, 0.05, 1), CFrame.identity, WHITE)
	part.Transparency = 1
	part.CastShadow = false
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(CANVAS, CANVAS)
	-- The dark line keeps it clear on snow as well as on sand.
	addCircle("Shadow", CANVAS - LINE * 4, INK, LINE * 1.7, gui)
	local _, line = addCircle("Ring", CANVAS - LINE * 3.4, WHITE, LINE, gui)
	local dot = addCircle("Dot", 26, INK, 6, gui)
	dot.BackgroundTransparency = 0
	dot.BackgroundColor3 = WHITE
	-- Only a hit has these, so the color isn't the only sign.
	local ticks = Instance.new("Frame")
	ticks.Name = "Ticks"
	ticks.BackgroundTransparency = 1
	ticks.Size = UDim2.fromScale(1, 1)
	for quarter = 0, 3 do
		local arm = Instance.new("Frame")
		arm.BackgroundTransparency = 1
		arm.AnchorPoint = Vector2.new(0.5, 0.5)
		arm.Position = UDim2.fromScale(0.5, 0.5)
		arm.Size = UDim2.fromScale(1, 1)
		arm.Rotation = quarter * 90 + 45
		arm.Parent = ticks
		local tick = Instance.new("Frame")
		tick.AnchorPoint = Vector2.new(0.5, 0)
		tick.Position = UDim2.fromScale(0.5, 0.1)
		tick.Size = UDim2.fromOffset(LINE * 1.5, 92)
		tick.BackgroundColor3 = RED
		tick.BorderSizePixel = 0
		local edge = Instance.new("UIStroke")
		edge.Color = INK
		edge.Thickness = 5
		edge.Parent = tick
		tick.Parent = arm
	end
	ticks.Parent = gui
	gui.Parent = part

	local dots: { Part } = {}
	for _ = 1, dotCount or 0 do
		local bead = Shapes.puff("AimDot", Vector3.one * DOT_SIZE, CFrame.identity, DOT_COLOR)
		bead.CastShadow = false
		table.insert(dots, bead)
	end
	return { Part = part, Lines = { line }, Ticks = ticks, Dot = dot, Dots = dots }
end

--[[
	Lays the circle on a surface.
]]
function Module.show(
	marker: Marker,
	position: Vector3,
	normal: Vector3,
	radius: number,
	isHit: boolean
)
	local side = if math.abs(normal.Y) > 0.99 then Vector3.zAxis else Vector3.yAxis
	local flat = CFrame.lookAlong(position + normal * GAP, normal:Cross(side), normal)
	marker.Part.Size = Vector3.new(radius * 2, 0.05, radius * 2)
	marker.Part.CFrame = flat
	marker.Ticks.Visible = isHit
	marker.Dot.BackgroundColor3 = if isHit then RED else WHITE
	for _, line in marker.Lines do
		line.Color = if isHit then RED else WHITE
	end
	marker.Part.Parent = workspace
end

--[[
	Runs dots along the path of a shot that flies in an arc.
]]
function Module.showPath(marker: Marker, getPoint: (share: number) -> Vector3)
	local flow = os.clock() * FLOW_SPEED % 1
	for index, dot in marker.Dots do
		dot.CFrame = CFrame.new(getPoint((index - 1 + flow) / #marker.Dots))
		dot.Parent = workspace
	end
end

function Module.hide(marker: Marker)
	marker.Part.Parent = nil
	for _, dot in marker.Dots do
		dot.Parent = nil
	end
end

return Module
