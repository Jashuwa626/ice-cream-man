--!strict

const GroundCover = require("./GroundCover")
const SceneryClientService = require("../SystemPackage/SceneryClientService")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const TreeBuilder = require("../SystemPackage/TreeBuilder")

type Group = SceneryClientService.Group

export type Look = {
	Drop: number, -- studs the land starts below the edge of the map
	RidgeFrom: number, -- studs past the edge where the mountains begin to climb
	RidgeHeight: number,
	SnowLine: number, -- math.huge for hills that never see snow
	RockLine: number,
	Low: { Color3 },
	LowMaterial: Enum.Material?, -- grass unless told otherwise
	Rock: { Color3 },
	Seed: number,
	SeaZ: number, -- no land past it, math.huge for none
}

-- Ground no tree may stand on, such as a castle yard.
export type Clearing = { Spot: Vector3, Reach: number }

export type Paint = { Color: Color3, Material: Enum.Material }

const SNOW = Color3.fromRGB(226, 232, 240)
const COLUMNS = 64
-- Studs past the edge. Weaker graphics settings stop drawing land about 600
-- studs away, so the whole range stands closer than
-- that. Far faces are bigger, so the horizon costs little.
const RINGS = { 0, 36, 84, 144, 214, 294, 384, 484 }
-- The slope of a face, as the height of its normal, that no grass clings to.
const STEEP = 0.7
const FACES_PER_FRAME = 120
const THICKNESS = 0.4
-- How far the land may fall under a tree, as a share of its height.
const STEEPEST = 0.3
const RIDGE_LENGTH = 300 -- studs from the foot of the climb to the crests

const NEAR_TREES_TO = 100
const FAR_TREES_TO = 250

const HILL_SIDES = 12
const HILL_RINGS = { 1, 0.72, 0.42, 0 }

--[[
	The land beyond the playable ground: one sheet of flat, sharp-edged faces
	that rises from the edge of the map into hills and mountains.
]]

local Module = {}

local function smooth(value: number): number
	local share = math.clamp(value, 0, 1)
	return share * share * (3 - 2 * share)
end

--[[
	Adds one flat triangle of land, made of two wedges back to back.
]]
function Module.addTriangle(parent: Instance, a: Vector3, b: Vector3, c: Vector3, paint: Paint)
	local ab, ac, bc = b - a, c - a, c - b
	-- The longest side has to be the shared base.
	if ab.Magnitude > ac.Magnitude and ab.Magnitude > bc.Magnitude then
		a, c = c, a
	elseif ac.Magnitude > bc.Magnitude and ac.Magnitude > ab.Magnitude then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab).Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	local options: Shapes.ShapeOptions = { Material = paint.Material }
	local near = Shapes.wedge(
		"Land",
		Vector3.new(THICKNESS, height, math.abs(ab:Dot(back))),
		CFrame.fromMatrix((a + b) / 2, right, up, back),
		paint.Color,
		options
	)
	local far = Shapes.wedge(
		"Land",
		Vector3.new(THICKNESS, height, math.abs(ac:Dot(back))),
		CFrame.fromMatrix((a + c) / 2, -right, up, -back),
		paint.Color,
		options
	)
	for _, piece in { near, far } do
		piece.CastShadow = false
		-- Whatever stands on the land finds it with a raycast.
		piece.CanQuery = true
		piece.Parent = parent
	end
end

local function getPaint(a: Vector3, b: Vector3, c: Vector3, look: Look, random: Random): Paint
	local normal = (b - a):Cross(c - a).Unit
	local isSteep = math.abs(normal.Y) < STEEP
	local height = (a.Y + b.Y + c.Y) / 3 + random:NextNumber(-14, 14)
	if height > look.SnowLine and (not isSteep or height > look.SnowLine * 1.5) then
		return { Color = SNOW, Material = Enum.Material.Snow }
	elseif height > look.RockLine or isSteep then
		return {
			Color = look.Rock[random:NextInteger(1, #look.Rock)],
			Material = Enum.Material.Slate,
		}
	end
	return {
		Color = look.Low[random:NextInteger(1, #look.Low)],
		Material = look.LowMaterial or Enum.Material.Grass,
	}
end

local function getBeyond(x: number, z: number): number
	local across = math.max(math.abs(x) - GroundCover.HalfWidth, 0)
	local along = math.max(GroundCover.FarZ - z, z - GroundCover.NearZ, 0)
	return math.sqrt(across * across + along * along)
end

--[[
	Returns how high the land is at a spot, for whatever stands on it.
]]
function Module.getHeight(x: number, z: number, look: Look): number
	local beyond = getBeyond(x, z)
	local rolling = math.noise(x / 90, z / 90, look.Seed) * math.min(beyond, 260) * 0.12
	local climb = smooth((beyond - look.RidgeFrom) / RIDGE_LENGTH)
	-- One minus the size of the noise turns its zero lines into sharp crests.
	local crest = 1 - math.abs(math.noise(x / 250, z / 250, look.Seed + 9)) * 2
	local spur = 1 - math.abs(math.noise(x / 105, z / 105, look.Seed + 20)) * 2
	local ridge = climb * look.RidgeHeight * (0.25 + 0.55 * crest * crest + 0.3 * spur * crest)
	return GroundCover.getGroundHeight(z) - look.Drop + rolling + ridge
end

--[[
	Returns how high the faceted land is at a spot, once it is raised. Faces cut
	corners, so this can be studs away from getHeight. Off the land it is nil.
]]
function Module.findGround(group: Group, x: number, z: number): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { group.Folder }
	local hit = workspace:Raycast(Vector3.new(x, 900, z), Vector3.yAxis * -1000, params)
	return if hit then hit.Position.Y else nil
end

--[[
	Returns the lowest land within reach of a spot, so nothing built there hangs
	in the air on the downhill side.
]]
function Module.findFooting(group: Group, x: number, z: number, reach: number): number?
	local lowest = Module.findGround(group, x, z)
	for step = 1, 4 do
		local angle = step * math.pi / 2
		local ground =
			Module.findGround(group, x + math.cos(angle) * reach, z + math.sin(angle) * reach)
		if not lowest or not ground then
			return nil
		end
		lowest = math.min(lowest, ground)
	end
	return lowest
end

-- Walks around the map's edge, pushed out by some studs. Its corners fan open.
local function getSpot(share: number, beyond: number): Vector2
	local width = GroundCover.HalfWidth * 2
	local length = GroundCover.NearZ - GroundCover.FarZ
	local middle = (GroundCover.NearZ + GroundCover.FarZ) / 2
	local angle = share * math.pi * 2
	local out = Vector2.new(math.cos(angle), math.sin(angle))
	-- A squircle hugs the box closely and never bunches its points up.
	local reach = (math.abs(out.X) ^ 6 + math.abs(out.Y) ^ 6) ^ (-1 / 6)
	local x = out.X * reach * width / 2
	local z = out.Y * reach * length / 2
	return Vector2.new(x + out.X * beyond, middle + z + out.Y * beyond)
end

--[[
	Raises the land all around the map, over several frames.
]]
function Module.addRangeAsync(group: Group, look: Look)
	local random = Random.new(look.Seed)
	local rings: { { Vector3 } } = {}
	for ringIndex, beyond in RINGS do
		local ring: { Vector3 } = {}
		for column = 0, COLUMNS - 1 do
			local isLoose = ringIndex > 1
			local spot = getSpot(
				(column + (if isLoose then random:NextNumber(-0.3, 0.3) else 0)) / COLUMNS,
				if isLoose then beyond * random:NextNumber(0.92, 1.08) else -6
			)
			ring[column + 1] = Vector3.new(spot.X, Module.getHeight(spot.X, spot.Y, look), spot.Y)
		end
		rings[ringIndex] = ring
	end
	local faces = 0
	local function addFace(a: Vector3, b: Vector3, c: Vector3)
		if math.max(a.Z, b.Z, c.Z) > look.SeaZ then
			return
		end
		Module.addTriangle(group.Folder, a, b, c, getPaint(a, b, c, look, random))
		faces += 1
		if faces % FACES_PER_FRAME == 0 then
			task.wait()
		end
	end
	for ringIndex = 2, #rings do
		local inner = rings[ringIndex - 1]
		local outer = rings[ringIndex]
		for column = 1, COLUMNS do
			if not SceneryClientService:IsOpen(group) then
				return
			end
			local after = column % COLUMNS + 1
			-- Turning every other square's diagonal keeps rows from showing.
			if (column + ringIndex) % 2 == 0 then
				addFace(inner[column], outer[column], outer[after])
				addFace(inner[column], outer[after], inner[after])
			else
				addFace(inner[column], outer[column], inner[after])
				addFace(outer[column], outer[after], inner[after])
			end
		end
	end
end

local function isCleared(x: number, z: number, clearings: { Clearing }?): boolean
	if not clearings then
		return false
	end
	for _, clearing in clearings do
		local offset = Vector2.new(x - clearing.Spot.X, z - clearing.Spot.Z)
		if offset.Magnitude < clearing.Reach then
			return true
		end
	end
	return false
end

--[[
	Sets single evergreens on the hills past the map, thinning out toward the
	rocks.
]]
function Module.plantRangeAsync(group: Group, look: Look, spacing: number, clearings: { Clearing }?)
	local random = Random.new(look.Seed + 1)
	local planted = 0
	for _, band in
		{
			{ From = 6, To = NEAR_TREES_TO, Step = 1 },
			{ From = NEAR_TREES_TO, To = FAR_TREES_TO, Step = 1.9 },
		}
	do
		local step = spacing * band.Step
		for z = GroundCover.FarZ - band.To, math.min(GroundCover.NearZ + band.To, look.SeaZ), step do
			for x = -GroundCover.HalfWidth - band.To, GroundCover.HalfWidth + band.To, step do
				local plantX = x + random:NextNumber(-0.4, 0.4) * step
				local plantZ = z + random:NextNumber(-0.4, 0.4) * step
				local beyond = getBeyond(plantX, plantZ)
				if beyond < band.From or beyond >= band.To then
					continue
				end
				local ground = Module.findGround(group, plantX, plantZ)
				-- Bare rock above, and the sea below.
				if not ground or ground > look.RockLine or ground < 1 then
					continue
				end
				if not SceneryClientService:IsOpen(group) then
					return
				end
				local width = 13 * math.sqrt(band.Step) * random:NextNumber(0.8, 1.25)
				local height = width * random:NextNumber(2, 2.7)
				local footing = Module.findFooting(group, plantX, plantZ, width * 0.4)
				local isTooSteep = not footing or ground - footing > height * STEEPEST
				if not footing or isTooSteep or isCleared(plantX, plantZ, clearings) then
					continue
				end
				local tree = Shapes.cone(
					"FarTree",
					width,
					height,
					CFrame.new(plantX, footing + height * 0.47, plantZ),
					TreeBuilder.Needles[random:NextInteger(1, #TreeBuilder.Needles)]
				)
				tree.CastShadow = false
				tree.Parent = group.Folder
				planted += 1
				if planted % FACES_PER_FRAME == 0 then
					task.wait()
				end
			end
		end
	end
end

--[[
	Raises one faceted hill on its own, such as a headland or an island.
]]
function Module.addHill(
	group: Group,
	foot: Vector3,
	size: Vector3, -- across, up, and along
	look: Look,
	random: Random
)
	local rings: { { Vector3 } } = {}
	for ringIndex, reach in HILL_RINGS do
		local ring: { Vector3 } = {}
		for side = 1, HILL_SIDES do
			local angle = side / HILL_SIDES * math.pi * 2 + random:NextNumber(-0.16, 0.16)
			local out = reach * random:NextNumber(0.84, 1.1) / 2
			local rise = (1 - reach) ^ 0.8
				* (if reach == 0 then 1 else random:NextNumber(0.8, 1.15))
			ring[side] = foot
				+ Vector3.new(math.cos(angle) * out, rise, math.sin(angle) * out) * size
		end
		rings[ringIndex] = ring
	end
	for ringIndex = 2, #rings do
		local inner = rings[ringIndex]
		local outer = rings[ringIndex - 1]
		local isPeak = ringIndex == #rings
		for side = 1, HILL_SIDES do
			local after = side % HILL_SIDES + 1
			local peak = if isPeak then inner[1] else inner[side]
			Module.addTriangle(
				group.Folder,
				outer[side],
				outer[after],
				peak,
				getPaint(outer[side], outer[after], peak, look, random)
			)
			if not isPeak then
				Module.addTriangle(
					group.Folder,
					outer[after],
					inner[after],
					inner[side],
					getPaint(outer[after], inner[after], inner[side], look, random)
				)
			end
		end
	end
end

return Module
