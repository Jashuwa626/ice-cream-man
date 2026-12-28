--!strict

const HillLayout = require("./HillLayout")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

const BASALT = {
	Color3.fromRGB(62, 56, 60),
	Color3.fromRGB(76, 68, 70),
	Color3.fromRGB(52, 47, 52),
}
const ASH = Color3.fromRGB(128, 116, 112)
const MAGMA = Color3.fromRGB(255, 112, 32)
const LAVA_ROCK = Color3.fromRGB(226, 98, 40)

const ROCK_SPACING = 4.2
const GLOW_EVERY = 7
const CRACKS = 24
const RUBBLE = 120

--[[
	The volcano's road and what lines it. Everything here is for the eye, so it
	never collides.
]]
local Module = {}

local random = Random.new(13)

local function add(parent: Instance, part: Part)
	part.CastShadow = false
	part.Parent = parent
end

local function onSlope(across: number, height: number, distance: number): CFrame
	return HillLayout.HillCFrame * CFrame.new(across, height, -distance)
end

--[[
	Hides a wall in a row of jagged rocks, a few of them still glowing.
]]
function Module.addRocks(parent: Instance, wall: Part)
	local isAlongX = wall.Size.X > wall.Size.Z
	local length = math.max(wall.Size.X, wall.Size.Z)
	local along = wall.CFrame * CFrame.Angles(0, if isAlongX then 0 else math.rad(90), 0)
	local count = math.max(math.round(length / ROCK_SPACING), 1)
	for index = 1, count do
		local x = -length / 2 + length * (index - 0.5) / count
		local height = wall.Size.Y + random:NextNumber(0.2, 2.4)
		local isGlowing = random:NextInteger(1, GLOW_EVERY) == 1
		local rock = Shapes.block(
			"Rock",
			Vector3.new(length / count + 0.9, height, random:NextNumber(2.3, 2.9)),
			along
				* CFrame.new(x, (height - wall.Size.Y) / 2 - 0.3, 0)
				* CFrame.Angles(
					random:NextNumber(-0.08, 0.08),
					random:NextNumber(-0.25, 0.25),
					random:NextNumber(-0.16, 0.16)
				),
			if isGlowing then LAVA_ROCK else BASALT[random:NextInteger(1, #BASALT)],
			{ Material = if isGlowing then Enum.Material.CrackedLava else Enum.Material.Basalt }
		)
		rock.Parent = parent
	end
end

-- A crooked glowing seam that forks across the road.
local function addCrack(parent: Instance, across: number, distance: number)
	local spot = Vector2.new(across, distance)
	local heading = random:NextNumber(0, math.pi)
	for _ = 1, random:NextInteger(3, 5) do
		local length = random:NextNumber(3, 6)
		local step = Vector2.new(math.cos(heading), math.sin(heading)) * length
		local middle = spot + step / 2
		if math.abs(middle.X) < HillLayout.getRoadWidth() / 2 - 2 then
			local turn = CFrame.Angles(0, heading, 0)
			local at = onSlope(middle.X, 0, middle.Y) * turn
			local width = random:NextNumber(0.35, 0.8)
			add(
				parent,
				Shapes.block("Crack", Vector3.new(length + 0.8, 0.1, width + 0.9), at, BASALT[3])
			)
			add(
				parent,
				Shapes.block("Crack", Vector3.new(length + 0.3, 0.16, width), at, MAGMA, {
					Material = Enum.Material.Neon,
				})
			)
		end
		spot += step
		heading += random:NextNumber(-0.9, 0.9)
	end
end

--[[
	Breaks up the bare road with glowing cracks, drifts of ash, and rubble.
]]
function Module.dress(parent: Instance)
	local half = HillLayout.getRoadWidth() / 2
	local length = HillLayout.RampLength
	for index = 1, CRACKS do
		addCrack(
			parent,
			random:NextNumber(-half + 5, half - 5),
			(index - random:NextNumber(0.2, 0.8)) * length / CRACKS
		)
	end
	for _, side in { -1, 1 } do
		for index = 0, 45 do
			local drift = Shapes.block(
				"Ash",
				Vector3.new(random:NextNumber(3, 6), 0.8, random:NextNumber(7, 13)),
				onSlope(
					side * (half + random:NextNumber(-1.4, 0.4)),
					0.02,
					(index + 0.5) * length / 46
				) * CFrame.Angles(0, random:NextNumber(-0.3, 0.3), 0),
				ASH:Lerp(BASALT[2], random:NextNumber(0, 0.5)),
				{ Material = Enum.Material.Ground }
			)
			add(parent, drift)
		end
	end
	for _ = 1, RUBBLE do
		local size = random:NextNumber(0.4, 1.4)
		local pebble = Shapes.block(
			"Rubble",
			Vector3.new(size * 1.3, size * 0.8, size),
			onSlope(random:NextNumber(-half, half), size * 0.12, random:NextNumber(2, length - 2))
				* CFrame.Angles(random:NextNumber(-0.4, 0.4), random:NextNumber(0, 6), 0),
			BASALT[random:NextInteger(1, #BASALT)],
			{ Material = Enum.Material.Basalt }
		)
		add(parent, pebble)
	end
end

return Module
