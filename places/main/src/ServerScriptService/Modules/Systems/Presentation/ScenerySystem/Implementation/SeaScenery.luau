--!strict

const SceneryClientService = require("../SystemPackage/SceneryClientService")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const TreeBuilder = require("../SystemPackage/TreeBuilder")

type Group = SceneryClientService.Group

export type SeaLook = {
	Deep: Color3,
	Shallow: Color3,
	Foam: Color3,
}

const SHORE_Z = 142
const INLET_FROM = 190
const INLET_WIDTH = 910
const INLET_LENGTH = 220

local Module = {}

local random = Random.new(12)

Module.ShoreZ = SHORE_Z

--[[
	Lays water behind the start, with foam that breathes along the shore.
]]
function Module.add(group: Group, look: SeaLook)
	local function addWater(name: string, from: number, length: number, top: number, color: Color3)
		Shapes.block(
			name,
			Vector3.new(2200, 1, length),
			CFrame.new(0, top - 0.5, from + length / 2),
			color,
			{
				Material = Enum.Material.Glass,
				Transparency = if name == "Shallows" then 0.15 else 0,
			}
		).Parent =
			group.Folder
	end
	addWater("Sea", SHORE_Z + 46, 1700, -0.2, look.Deep)
	addWater("Shallows", SHORE_Z, 60, -0.12, look.Shallow)

	-- The hills beside the beach dip below the waterline short of the shore.
	for _, side in { -1, 1 } do
		local inlet = Shapes.block(
			"Inlet",
			Vector3.new(INLET_WIDTH, 1, INLET_LENGTH),
			CFrame.new(side * (INLET_FROM + INLET_WIDTH / 2), -0.62, SHORE_Z - INLET_LENGTH / 2),
			look.Shallow,
			{ Material = Enum.Material.Glass, Transparency = 0.15 }
		)
		inlet.Parent = group.Folder
	end

	-- Foam and swells sit on the tree springs, so the shoreline breathes.
	for index = -14, 14 do
		local home = CFrame.new(index * 15 + random:NextNumber(-3, 3), -0.1, SHORE_Z + index % 2)
		local foam = Shapes.puff("Foam", Vector3.new(19, 0.7, 3), home, look.Foam)
		foam.CastShadow = false
		foam.Parent = group.Folder
		SceneryClientService:AddTree(
			group,
			TreeBuilder.wrap(home * CFrame.new(0, -30, 0), { foam })
		)
	end
	for index = 1, 14 do
		local home =
			CFrame.new(random:NextNumber(-260, 260), -0.3, SHORE_Z + 30 + random:NextNumber(0, 280))
		local swell = Shapes.puff(
			"Swell",
			Vector3.new(random:NextNumber(12, 24), 0.7, 1.6),
			home,
			if index % 2 == 0 then look.Shallow else look.Foam
		)
		swell.CastShadow = false
		swell.Parent = group.Folder
	end
end

return Module
