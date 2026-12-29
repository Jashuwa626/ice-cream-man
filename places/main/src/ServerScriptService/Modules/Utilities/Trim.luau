--!strict

const Shapes = require("./Shapes")

export type ArchOptions = {
	Width: number,
	SpringHeight: number, -- where the straight sides end and the curve begins
	WallTop: number, -- the wall above the curve is filled up to here
	Depth: number,
	WallColor: Color3,
	TrimColor: Color3,
}

export type WindowOptions = {
	Width: number,
	Height: number,
	IsArched: boolean,
	FrameColor: Color3,
	GlassColor: Color3,
}

const ARCH_SLICES = 10
const ARCH_STONES = 13

--[[
	Architectural details for walls. Every function takes the wall's front: a
	CFrame at the foot of the wall, on its face, looking out at the viewer.
]]
local Module = {}

--[[
	Lays one straight strip on a wall. Proud is how far it stands out.
]]
function Module.strip(
	parent: Instance,
	front: CFrame,
	center: Vector2,
	size: Vector3, -- width, height, and how far it stands out
	color: Color3
): Part
	local part = Shapes.block(
		"Trim",
		size,
		front * CFrame.new(center.X, center.Y, -size.Z / 2 + 0.05),
		color
	)
	part.CastShadow = false
	part.Parent = parent
	return part
end

--[[
	Lets ice cream run down a wall from a line along its top: flat drips cut like
	trim, some longer, each with a round end. The line's back faces the viewer.
]]
function Module.icing(parent: Instance, line: CFrame, width: number, longest: number, color: Color3)
	local count = math.max(math.round(width / 3.6), 2)
	local pitch = width / count
	local function add(part: Part)
		part.CastShadow = false
		part.Parent = parent
	end
	add(Shapes.block("Icing", Vector3.new(width + 1, 1.1, 0.9), line, color))
	for drip = 1, count do
		local length = longest * (0.2 + (drip * 0.618 + 0.2) % 1 * 0.7)
		local wide = pitch * 0.72
		local foot = line * CFrame.new(-width / 2 + pitch * (drip - 0.5), -0.5, 0)
		add(
			Shapes.block(
				"Icing",
				Vector3.new(wide, length, 0.7),
				foot * CFrame.new(0, -length / 2, 0),
				color
			)
		)
		add(
			Shapes.column(
				"Icing",
				wide,
				0.7,
				foot * CFrame.new(0, -length, 0) * CFrame.Angles(math.pi / 2, 0, 0),
				color
			)
		)
	end
end

--[[
	Crowns a wall with a molding that steps outward, over a row of teeth.
]]
function Module.cornice(
	parent: Instance,
	front: CFrame,
	width: number,
	height: number,
	color: Color3
)
	Module.strip(parent, front, Vector2.new(0, height), Vector3.new(width + 0.6, 0.6, 0.5), color)
	Module.strip(
		parent,
		front,
		Vector2.new(0, height + 1.3),
		Vector3.new(width + 1.4, 0.6, 1.1),
		color
	)
	Module.strip(
		parent,
		front,
		Vector2.new(0, height + 1.9),
		Vector3.new(width + 2.2, 0.7, 1.7),
		color
	)
	local teeth = math.floor(width / 2)
	for tooth = 1, teeth do
		local x = -width / 2 + width * (tooth - 0.5) / teeth
		Module.strip(
			parent,
			front,
			Vector2.new(x, height + 0.65),
			Vector3.new(width / teeth * 0.5, 0.8, 0.8),
			color
		)
	end
end

local function addArchRing(
	parent: Instance,
	front: CFrame,
	radius: number,
	springHeight: number,
	depth: number,
	color: Color3
)
	-- Thick enough to hide the stepped slices of wall behind it.
	local thickness = math.max(0.6, radius * 0.22)
	local middle = radius + thickness / 2
	local length = (radius + thickness) * math.pi / ARCH_STONES * 1.1
	for stone = 1, ARCH_STONES do
		local angle = math.pi * (stone - 0.5) / ARCH_STONES
		local offset = CFrame.new(
			math.cos(angle) * middle,
			springHeight + math.sin(angle) * middle,
			depth / 2 - 0.2
		) * CFrame.Angles(0, 0, angle)
		local part = Shapes.block(
			"ArchStone",
			Vector3.new(thickness, length, depth + 0.5),
			front * offset,
			color
		)
		part.CastShadow = false
		part.Parent = parent
	end
	Module.strip(
		parent,
		front,
		Vector2.new(0, springHeight + radius + thickness * 0.6),
		Vector3.new(thickness * 1.3, thickness * 1.7, 0.9),
		color
	)
end

--[[
	Builds an arched opening: side columns with capitals, a stone ring, and the
	wall above the curve. Nothing collides, so gameplay walls stay separate.
]]
function Module.arch(parent: Instance, front: CFrame, options: ArchOptions)
	local radius = options.Width / 2
	local sliceWidth = options.Width / ARCH_SLICES
	for slice = 1, ARCH_SLICES do
		local inner = math.abs(slice - (ARCH_SLICES + 1) / 2) - 0.5
		local x = (slice - (ARCH_SLICES + 1) / 2) * sliceWidth
		local bottom = options.SpringHeight + math.sqrt(radius ^ 2 - (inner * sliceWidth) ^ 2)
		if options.WallTop > bottom then
			Shapes.block(
				"ArchFill",
				Vector3.new(sliceWidth + 0.02, options.WallTop - bottom, options.Depth),
				front * CFrame.new(x, (options.WallTop + bottom) / 2, options.Depth / 2),
				options.WallColor
			).Parent =
				parent
		end
	end
	addArchRing(parent, front, radius, options.SpringHeight, options.Depth, options.TrimColor)

	for _, side in { -1, 1 } do
		local x = side * (radius + 0.45)
		local column = Shapes.column(
			"ArchColumn",
			1.1,
			options.SpringHeight,
			front * CFrame.new(x, options.SpringHeight / 2, -0.1),
			options.TrimColor
		)
		column.Parent = parent
		Module.strip(
			parent,
			front,
			Vector2.new(x, options.SpringHeight),
			Vector3.new(1.7, 0.6, 1),
			options.TrimColor
		)
		Module.strip(
			parent,
			front,
			Vector2.new(x, 0.35),
			Vector3.new(1.7, 0.7, 1),
			options.TrimColor
		)
	end
end

--[[
	Adds a framed window with a sill and cross bars. Center is the middle of the
	straight part.
]]
function Module.window(parent: Instance, front: CFrame, center: Vector2, options: WindowOptions)
	local width = options.Width
	local height = options.Height
	Module.strip(parent, front, center, Vector3.new(width, height, 0.15), options.GlassColor).Reflectance =
		0.12

	local top = center.Y + height / 2
	if options.IsArched then
		local glass = Shapes.block(
			"Glass",
			Vector3.new(0.15, width, width),
			front * CFrame.new(center.X, top, -0.02) * CFrame.Angles(0, math.rad(90), 0),
			options.GlassColor
		)
		glass.Shape = Enum.PartType.Cylinder
		glass.CastShadow = false
		glass.Parent = parent
		addArchRing(
			parent,
			front * CFrame.new(center.X, 0, 0),
			width / 2,
			top,
			0.4,
			options.FrameColor
		)
	else
		Module.strip(
			parent,
			front,
			Vector2.new(center.X, top + 0.25),
			Vector3.new(width + 1.4, 0.6, 0.7),
			options.FrameColor
		)
	end
	for _, side in { -1, 1 } do
		Module.strip(
			parent,
			front,
			Vector2.new(center.X + side * (width / 2 + 0.2), center.Y),
			Vector3.new(0.5, height, 0.45),
			options.FrameColor
		)
	end
	Module.strip(parent, front, center, Vector3.new(0.22, height, 0.3), options.FrameColor)
	Module.strip(
		parent,
		front,
		Vector2.new(center.X, center.Y + height * 0.12),
		Vector3.new(width, 0.22, 0.3),
		options.FrameColor
	)
	Module.strip(
		parent,
		front,
		Vector2.new(center.X, center.Y - height / 2 - 0.25),
		Vector3.new(width + 1.6, 0.5, 1),
		options.FrameColor
	)
end

--[[
	Hangs a canvas awning with a straight valance.
]]
function Module.awning(
	parent: Instance,
	front: CFrame,
	center: Vector2,
	width: number,
	colors: { Color3 }
)
	local stripes = math.max(math.round(width / 2), 1)
	local stripeWidth = width / stripes
	for stripe = 1, stripes do
		local x = center.X - width / 2 + stripeWidth * (stripe - 0.5)
		local color = colors[stripe % #colors + 1]
		local slope = front * CFrame.new(x, center.Y, 0) * CFrame.Angles(math.rad(-28), 0, 0)
		Shapes.block(
			"Awning",
			Vector3.new(stripeWidth, 0.35, 4.6),
			slope * CFrame.new(0, 0, -2.3),
			color
		).Parent =
			parent
		local valance = Shapes.block(
			"Valance",
			Vector3.new(stripeWidth, 1, 0.2),
			CFrame.new((slope * CFrame.new(0, -0.4, -4.55)).Position) * front.Rotation,
			color
		)
		valance.CastShadow = false
		valance.Parent = parent
	end
end

--[[
	Puts a pointed roof over a wall, with a trimmed gable facing the viewer.
]]
function Module.gable(
	parent: Instance,
	front: CFrame,
	size: Vector3, -- width, rise, and how far the roof runs back
	base: number,
	roofColor: Color3,
	trimColor: Color3
)
	local half = size.X / 2
	local pitch = math.atan2(size.Y, half)
	for _, side in { -1, 1 } do
		local wedge = Instance.new("WedgePart")
		wedge.Name = "Gable"
		wedge.Anchored = true
		wedge.CanCollide = false
		wedge.CanQuery = false
		wedge.CanTouch = false
		wedge.Material = Enum.Material.Slate
		wedge.Color = roofColor
		wedge.Size = Vector3.new(size.Z, size.Y, half)
		wedge.CFrame = front
			* CFrame.new(side * half / 2, base + size.Y / 2, size.Z / 2)
			* CFrame.Angles(0, -side * math.pi / 2, 0)
		wedge.Parent = parent
		local board = Shapes.block(
			"GableTrim",
			Vector3.new(math.sqrt(half ^ 2 + size.Y ^ 2) + 0.8, 0.8, 1.2),
			front
				* CFrame.new(side * half / 2, base + size.Y / 2 + 0.2, -0.4)
				* CFrame.Angles(0, 0, -side * pitch),
			trimColor
		)
		board.CastShadow = false
		board.Parent = parent
	end
end

--[[
	Hangs a sign with live text on it.
]]
function Module.sign(
	parent: Instance,
	front: CFrame,
	center: Vector2,
	size: Vector2,
	text: string,
	boardColor: Color3,
	textColor: Color3
)
	Module.strip(parent, front, center, Vector3.new(size.X + 0.8, size.Y + 0.8, 0.5), textColor)
	local board = Module.strip(parent, front, center, Vector3.new(size.X, size.Y, 0.7), boardColor)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 24
	gui.LightInfluence = 0.4
	gui.MaxDistance = 350
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.94, 0.86)
	label.Position = UDim2.fromScale(0.03, 0.07)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.Oswald
	label.TextScaled = true
	label.TextColor3 = textColor
	label.Text = text
	label.Parent = gui
	gui.Parent = board
end

return Module
