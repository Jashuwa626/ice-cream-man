--!strict

const IconKit = require("@game/ServerScriptService/Modules/Utilities/IconKit")

export type Icon = "Heart" | "Truck"

export type Meter = {
	Track: Frame,
	Edge: UIStroke,
	Trail: Frame,
	Fill: Frame,
	Label: TextLabel,
	Number: TextLabel,
	TrailShare: number,
}

export type Vitals = {
	Panel: Frame,
	Health: Meter,
	Rage: Meter,
}

-- The boss's bar wears the same ink and gold.
const INK = Color3.fromRGB(30, 20, 28)
const TILE_COLOR = Color3.fromRGB(74, 48, 68)
const GOLD = Color3.fromRGB(240, 190, 84)
const TRAIL_COLOR = Color3.fromRGB(255, 240, 220)
const HEALTHY = Color3.fromRGB(92, 200, 108)
const LOW = Color3.fromRGB(232, 66, 74)
const HEART = Color3.fromRGB(236, 74, 92)
const CREAM = Color3.fromRGB(255, 244, 224)
const PINK = Color3.fromRGB(250, 148, 176)
const GLASS = Color3.fromRGB(110, 180, 214)
const FONT = Enum.Font.FredokaOne

const TILE_SIZE = 46
const TRACK_WIDTH = 288
const HEALTH_HEIGHT = 26
const RAGE_HEIGHT = 17
const GAP = 3
const LOW_SHARE = 0.34
const EDGE_WIDTH = 2
const BEAT_SPEED = 7
const TRAIL_RESPONSE = 5

const ICONS: { [Icon]: (model: Model) -> () } = {
	Heart = function(model)
		const SIDE = 1.9
		const LOBE = SIDE * 0.354
		IconKit.block(model, Vector3.new(SIDE, SIDE, 0.8), IconKit.at(0, 0, 0, 45), HEART)
		for _, side in { -1, 1 } do
			IconKit.disc(model, SIDE, 0.8, IconKit.at(side * LOBE, LOBE), HEART)
		end
		IconKit.disc(model, 0.5, 0.2, IconKit.at(-0.8, 0.95, 0.45), CREAM)
	end,
	Truck = function(model)
		IconKit.block(model, Vector3.new(2.5, 1.9, 1), IconKit.at(-0.55, 0.2), CREAM)
		IconKit.block(model, Vector3.new(1.3, 1.3, 1), IconKit.at(1.25, -0.1), PINK)
		IconKit.block(model, Vector3.new(0.8, 0.6, 0.2), IconKit.at(1.35, 0.15, 0.5), GLASS)
		IconKit.block(model, Vector3.new(2.7, 0.4, 1.3), IconKit.at(-0.55, 1.15), PINK)
		IconKit.block(model, Vector3.new(1.3, 0.7, 0.2), IconKit.at(-0.6, 0.35, 0.5), GLASS)
		for _, x in { -1, 1.1 } do
			IconKit.disc(model, 0.95, 1.3, IconKit.at(x, -0.9, 0.1), INK)
			IconKit.disc(model, 0.4, 1.4, IconKit.at(x, -0.9, 0.1), CREAM)
		end
	end,
}

-- Shares of the tile.
const ICON_SIZES: { [Icon]: number } = { Heart = 1.3, Truck = 0.96 }

local Module = {}

local function createFrame(name: string, size: UDim2, color: Color3, parent: Instance): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Size = size
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Parent = parent
	return frame
end

local function addEdge(frame: Frame): UIStroke
	local edge = Instance.new("UIStroke")
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.LineJoinMode = Enum.LineJoinMode.Miter
	edge.Color = GOLD
	edge.Thickness = EDGE_WIDTH
	edge.Parent = frame
	return edge
end

local function createText(name: string, size: number, parent: Frame): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(8, 0)
	label.Size = UDim2.new(1, -16, 1, 0)
	label.Font = FONT
	label.TextSize = size
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextXAlignment = if name == "Label"
		then Enum.TextXAlignment.Left
		else Enum.TextXAlignment.Right
	label.Text = ""
	label.ZIndex = 5
	local stroke = Instance.new("UIStroke")
	stroke.Color = INK
	stroke.Thickness = 2
	stroke.Parent = label
	label.Parent = parent
	return label
end

local function createMeter(name: string, height: number, order: number, parent: Frame): Meter
	local track = createFrame(name, UDim2.fromOffset(TRACK_WIDTH, height), INK, parent)
	track.LayoutOrder = order
	local trail = createFrame("Trail", UDim2.fromScale(1, 1), TRAIL_COLOR, track)
	local fill = createFrame("Fill", UDim2.fromScale(1, 1), HEALTHY, track)
	fill.ZIndex = 2
	-- Two flat tones with a hard line between, as in a drawn cartoon.
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	shade.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.55, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.56, Color3.fromRGB(196, 190, 208)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(196, 190, 208)),
	})
	shade.Parent = fill
	for quarter = 1, 3 do
		local tick = createFrame("Tick", UDim2.new(0, 2, 1, 0), INK, track)
		tick.Position = UDim2.new(quarter / 4, -1, 0, 0)
		tick.BackgroundTransparency = 0.45
		tick.ZIndex = 3
	end
	return {
		Track = track,
		Edge = addEdge(track),
		Trail = trail,
		Fill = fill,
		Label = createText("Label", height - 6, track),
		Number = createText("Number", height - 6, track),
		TrailShare = 1,
	}
end

--[[
	Builds the health of whoever plays, with a meter for rage under it.
]]
function Module.build(name: string, icon: Icon, parent: Instance): Vitals
	local panel = Instance.new("Frame")
	panel.Name = name
	panel.BackgroundTransparency = 1
	panel.Size = UDim2.fromOffset(TILE_SIZE + GAP + TRACK_WIDTH, TILE_SIZE)
	panel.Visible = false

	local tile = createFrame("Tile", UDim2.fromOffset(TILE_SIZE, TILE_SIZE), TILE_COLOR, panel)
	addEdge(tile)
	local picture = IconKit.addIcon(ICONS[icon], tile)
	picture.AnchorPoint = Vector2.new(0.5, 0.5)
	picture.Position = UDim2.fromScale(0.5, 0.5)
	picture.Size = UDim2.fromScale(ICON_SIZES[icon], ICON_SIZES[icon])

	local meters = createFrame("Meters", UDim2.fromOffset(TRACK_WIDTH, TILE_SIZE), INK, panel)
	meters.BackgroundTransparency = 1
	meters.Position = UDim2.fromOffset(TILE_SIZE + GAP, 0)
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, GAP)
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = meters
	local health = createMeter("Health", HEALTH_HEIGHT, 1, meters)
	local rage = createMeter("Rage", RAGE_HEIGHT, 2, meters)
	rage.Label.Text = "RAGE"
	rage.Track.Visible = false
	panel.Parent = parent
	return { Panel = panel, Health = health, Rage = rage }
end

--[[
	Shows a share of health. What was just lost stays pale for a moment, then drains.
	Call it every frame.
]]
function Module.setHealth(vitals: Vitals, current: number, most: number, deltaTime: number)
	local meter = vitals.Health
	local share = math.clamp(current / math.max(most, 1), 0, 1)
	local ease = 1 - math.exp(-TRAIL_RESPONSE * deltaTime)
	meter.TrailShare = math.max(math.lerp(meter.TrailShare, share, ease), share)
	meter.Trail.Size = UDim2.fromScale(meter.TrailShare, 1)
	meter.Fill.Size = UDim2.fromScale(share, 1)
	local isLow = share <= LOW_SHARE
	meter.Fill.BackgroundColor3 = if isLow then LOW else HEALTHY
	meter.Edge.Color = if isLow then LOW else GOLD
	meter.Number.Text = tostring(math.ceil(current))
end

--[[
	Shows a share of rage in the color of a weapon, or hides the meter without one.
]]
function Module.setRage(vitals: Vitals, share: number?, color: Color3?)
	local meter = vitals.Rage
	meter.Track.Visible = share ~= nil
	if not share then
		return
	end
	local isFull = share >= 1
	meter.Trail.Visible = false
	meter.Fill.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
	-- It beats for as long as it waits to be used.
	local beat = if isFull then (math.sin(os.clock() * BEAT_SPEED) + 1) / 2 else 0
	local usual = if isFull or not color then GOLD else color
	meter.Fill.BackgroundColor3 = usual:Lerp(Color3.new(1, 1, 1), beat * 0.55)
	meter.Edge.Thickness = EDGE_WIDTH + beat * 2
	meter.Number.Text = if isFull then "FULL!" else `{math.floor(share * 100)}%`
end

return Module
