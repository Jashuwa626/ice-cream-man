--!strict

export type ShapeOptions = {
	Material: Enum.Material?,
	Transparency: number?,
	IsWelded: boolean?, -- true leaves it unanchored for the caller to weld
}

-- A plain cone that Roblox itself published, two studs wide and one tall.
const CONE_MESH = "rbxassetid://1033714"

local Module = {}

local function finish(
	part: BasePart,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	options: ShapeOptions?
): BasePart
	local settings: ShapeOptions = options or {}
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = settings.Material or Enum.Material.SmoothPlastic
	part.Transparency = settings.Transparency or 0
	part.Anchored = not settings.IsWelded
	part.Massless = settings.IsWelded == true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

local function create(
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	options: ShapeOptions?
): Part
	return finish(Instance.new("Part"), name, size, cframe, color, options) :: Part
end

function Module.block(
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	options: ShapeOptions?
): Part
	return create(name, size, cframe, color, options)
end

--[[
	Creates a rounded blob that can be stretched on each axis.
]]
function Module.puff(
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	options: ShapeOptions?
): Part
	local part = create(name, size, cframe, color, options)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

--[[
	Creates an upright cylinder.
]]
function Module.column(
	name: string,
	diameter: number,
	height: number,
	cframe: CFrame,
	color: Color3,
	options: ShapeOptions?
): Part
	local part = create(
		name,
		Vector3.new(height, diameter, diameter),
		cframe * CFrame.Angles(0, 0, math.rad(90)),
		color,
		options
	)
	part.Shape = Enum.PartType.Cylinder
	return part
end

--[[
	Creates an upright cone.
]]
function Module.cone(
	name: string,
	diameter: number,
	height: number,
	cframe: CFrame,
	color: Color3,
	options: ShapeOptions?
): Part
	local part = create(name, Vector3.new(diameter, height, diameter), cframe, color, options)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId = CONE_MESH
	mesh.Scale = Vector3.new(diameter / 2, height, diameter / 2)
	mesh.Parent = part
	return part
end

--[[
	Creates a wedge, as tall as its back (+Z) and sharp at its front.
]]
function Module.wedge(
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	options: ShapeOptions?
): WedgePart
	return finish(Instance.new("WedgePart"), name, size, cframe, color, options) :: WedgePart
end

function Module.weld(part: BasePart, to: BasePart)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = to
	weld.Part1 = part
	weld.Parent = part
end

return Module
