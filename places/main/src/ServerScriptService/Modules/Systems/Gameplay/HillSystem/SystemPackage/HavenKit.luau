--!strict

const HillLayout = require("./HillLayout")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

-- What a haven's builder needs to place things. The front is its doorway, with the
-- room behind it along +Z.
export type Kit = {
	Parent: Instance,
	Front: CFrame,
	Cubby: HillLayout.Cubby,
	Random: Random,
}

local Module = {}

function Module.block(
	kit: Kit,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local part = Shapes.block("Decor", size, kit.Front * offset, color, { Material = material })
	part.Parent = kit.Parent
	return part
end

--[[
	Adds an upright cylinder.
]]
function Module.column(
	kit: Kit,
	diameter: number,
	height: number,
	offset: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local part =
		Shapes.column("Decor", diameter, height, kit.Front * offset, color, { Material = material })
	part.Parent = kit.Parent
	return part
end

--[[
	Makes a part glow and light up what is around it.
]]
function Module.addLight(part: Part, color: Color3, range: number)
	part.Material = Enum.Material.Neon
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = 0.55
	light.Parent = part
end

return Module
