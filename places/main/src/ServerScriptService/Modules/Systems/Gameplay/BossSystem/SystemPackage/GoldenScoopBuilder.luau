--!strict

const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

const GOLD = Color3.fromRGB(255, 196, 58)
const PALE = Color3.fromRGB(255, 232, 150)
const DEEP = Color3.fromRGB(198, 134, 34)

local Module = {}

--[[
	Builds the Golden Scoop, held upright: a gold scooper with a scoop of gold in it.
	Its primary part is the middle of the handle. It is about seven studs tall at a
	scale of one.
]]
function Module.build(scale: number, isWelded: boolean?): Model
	local model = Instance.new("Model")
	model.Name = "GoldenScoop"
	local options = { Material = Enum.Material.Metal, IsWelded = isWelded }
	local shine = { Material = Enum.Material.Neon, IsWelded = isWelded }
	local grip: BasePart? = nil
	local function add(part: BasePart)
		part.Reflectance = if part.Material == Enum.Material.Metal then 0.15 else 0
		part.Parent = model
		local handle = grip
		if handle and isWelded then
			Shapes.weld(part, handle)
		end
	end
	local function at(x: number, y: number, z: number): CFrame
		return CFrame.new(x * scale, y * scale, z * scale)
	end
	local handle = Shapes.column("Grip", 0.62 * scale, 3 * scale, at(0, 0, 0), DEEP, options)
	add(handle)
	grip = handle
	-- A cylinder lies along its X axis, so the pivot stands it upright.
	handle.PivotOffset = CFrame.Angles(0, 0, math.rad(-90))
	model.PrimaryPart = handle
	for ring = -1, 1 do
		add(Shapes.column("Ring", 0.82 * scale, 0.22 * scale, at(0, ring * 0.9, 0), GOLD, options))
	end
	add(Shapes.puff("Cap", Vector3.new(0.95, 0.8, 0.95) * scale, at(0, -1.6, 0), GOLD, options))
	add(Shapes.block("Trigger", Vector3.new(0.2, 1.5, 0.5) * scale, at(0.6, 0.7, 0), GOLD, options))
	add(Shapes.column("Neck", 0.44 * scale, 1 * scale, at(0, 1.9, 0), GOLD, options))
	add(Shapes.puff("Bowl", Vector3.new(3.3, 2.5, 3.3) * scale, at(0, 3.1, 0), GOLD, options))
	add(Shapes.column("Rim", 3.5 * scale, 0.3 * scale, at(0, 3.5, 0), DEEP, options))
	add(Shapes.puff("Ball", Vector3.new(3.1, 3, 3.1) * scale, at(0, 4.3, 0), PALE, shine))
	for lump = 0, 7 do
		add(
			Shapes.puff(
				"Ball",
				Vector3.new(1.2, 0.9, 1.1) * scale,
				at(0, 3.7, 0) * CFrame.Angles(0, lump * math.pi / 4, 0) * at(0, 0, 1.25),
				PALE,
				shine
			)
		)
	end
	return model
end

return Module
