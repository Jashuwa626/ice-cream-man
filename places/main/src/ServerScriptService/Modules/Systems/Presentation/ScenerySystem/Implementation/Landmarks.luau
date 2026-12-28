--!strict

const ActorClientService = require("../SystemPackage/ActorClientService")
const SceneryClientService = require("../SystemPackage/SceneryClientService")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

type ActorPiece = ActorClientService.ActorPiece
type Group = SceneryClientService.Group

export type TowerKind = "Slab" | "Stepped" | "Spire" | "Round"

const WHITE = Color3.fromRGB(222, 217, 206)
const GLASS = Color3.fromRGB(86, 106, 122)
const DARK = Color3.fromRGB(66, 66, 72)
const STONE = Color3.fromRGB(156, 148, 138)
const LAMP = Color3.fromRGB(255, 226, 140)
const SLATE_ROOF = Color3.fromRGB(74, 84, 98)
const COASTER_STEPS = 48
const COASTER_HUMPS = 4
const COASTER_LAP_SECONDS = 26
const CASTLE_FOOTING = 40
const PAINT = {
	Color3.fromRGB(148, 62, 54),
	Color3.fromRGB(188, 150, 92),
	Color3.fromRGB(74, 106, 122),
	Color3.fromRGB(94, 112, 84),
	Color3.fromRGB(112, 98, 112),
}

--[[
	Things too big and far off to play on, which fill the horizon around a map.
	They are drawn with few parts, because nobody gets close to one.
]]
local Module = {}

local function pick<T>(list: { T }, index: number): T
	return list[index % #list + 1]
end

local function add(group: Group, part: Part): Part
	part.CastShadow = false
	part.Parent = group.Folder
	return part
end

local function addBlock(
	group: Group,
	cframe: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material?
): Part
	return add(
		group,
		Shapes.block("Landmark", size, cframe, color, {
			Material = material or Enum.Material.Concrete,
		})
	)
end

local function addColumn(
	group: Group,
	cframe: CFrame,
	diameter: number,
	height: number,
	color: Color3
): Part
	return add(
		group,
		Shapes.column("Landmark", diameter, height, cframe, color, {
			Material = Enum.Material.Concrete,
		})
	)
end

local function addDome(group: Group, cframe: CFrame, size: Vector3, color: Color3): Part
	return add(group, Shapes.puff("Landmark", size, cframe, color))
end

local function addCone(
	group: Group,
	foot: CFrame,
	diameter: number,
	height: number,
	color: Color3
): Part
	return add(
		group,
		Shapes.cone("Landmark", diameter, height, foot * CFrame.new(0, height / 2, 0), color)
	)
end

-- A straight bar between two points.
local function addBar(group: Group, from: Vector3, to: Vector3, thickness: number, color: Color3)
	addBlock(
		group,
		CFrame.lookAt((from + to) / 2, to),
		Vector3.new(thickness, thickness, (to - from).Magnitude + thickness * 0.6),
		color,
		Enum.Material.Metal
	)
end

--[[
	Builds one high-rise, standing on its position.
]]
function Module.addTower(
	group: Group,
	position: Vector3,
	size: Vector3,
	kind: TowerKind,
	color: Color3
)
	local base = CFrame.new(position)
	local function addBands(width: number, depth: number, from: number, to: number)
		local bands = math.max(math.floor((to - from) / 17), 2)
		for band = 1, bands do
			local y = from + (to - from) * (band - 0.5) / bands
			addBlock(
				group,
				base * CFrame.new(0, y, 0),
				Vector3.new(width + 0.8, (to - from) / bands * 0.46, depth + 0.8),
				GLASS
			)
		end
	end
	if kind == "Spire" then
		-- Shrinking floors make a needle that no other tower has the outline of.
		local steps = 9
		for step = 0, steps - 1 do
			local share = 1 - step / steps
			addBlock(
				group,
				base * CFrame.new(0, size.Y * (step + 0.5) / steps, 0),
				Vector3.new(size.X * share, size.Y / steps + 0.5, size.Z * share),
				if step % 2 == 0 then color else color:Lerp(GLASS, 0.5)
			)
		end
		addColumn(group, base * CFrame.new(0, size.Y * 1.08, 0), 1.6, size.Y * 0.2, WHITE)
		return
	elseif kind == "Round" then
		addColumn(group, base * CFrame.new(0, size.Y / 2, 0), size.X, size.Y, color)
		for band = 1, 6 do
			addColumn(
				group,
				base * CFrame.new(0, size.Y * band / 7, 0),
				size.X + 0.8,
				size.Y * 0.06,
				GLASS
			)
		end
		addCone(group, base * CFrame.new(0, size.Y, 0), size.X, size.X * 0.7, color:Lerp(DARK, 0.4))
		return
	end
	local shoulder = if kind == "Stepped" then size.Y * 0.62 else size.Y
	addBlock(
		group,
		base * CFrame.new(0, shoulder / 2, 0),
		Vector3.new(size.X, shoulder, size.Z),
		color
	)
	addBands(size.X, size.Z, 6, shoulder - 4)
	if kind == "Stepped" then
		local rest = size.Y - shoulder
		addBlock(
			group,
			base * CFrame.new(0, shoulder + rest / 2, 0),
			Vector3.new(size.X * 0.62, rest, size.Z * 0.62),
			color
		)
		addBands(size.X * 0.62, size.Z * 0.62, shoulder + 3, size.Y - 3)
	end
	local top = if kind == "Stepped" then size.X * 0.5 else size.X * 0.7
	addBlock(group, base * CFrame.new(0, size.Y + 2.5, 0), Vector3.new(top, 5, top), WHITE)
	addColumn(group, base * CFrame.new(0, size.Y + 14, 0), 1.4, 22, DARK)
end

const TOWER_KINDS: { TowerKind } =
	{ "Slab", "Stepped", "Round", "Slab", "Spire", "Stepped", "Slab" }

--[[
	Builds a downtown: a clump of high-rises that is tallest in its middle.
]]
function Module.addDowntown(
	group: Group,
	center: Vector3,
	width: number,
	height: number,
	colors: { Color3 },
	random: Random
)
	local columns = math.max(math.floor(width / 46), 3)
	for row = 0, 1 do
		for column = 0, columns - 1 do
			local share = (column + 0.5 + row * 0.4) / columns
			local crown = math.sin(math.clamp(share, 0, 1) * math.pi)
			local index = column * 2 + row * 3
			local thick = random:NextNumber(28, 40)
			Module.addTower(
				group,
				center
					+ Vector3.new((share - 0.5) * width, 0, -row * 62 + random:NextNumber(-12, 12)),
				Vector3.new(
					thick,
					height * (0.34 + 0.66 * crown) * random:NextNumber(0.72, 1.08),
					thick * 0.9
				),
				TOWER_KINDS[index % #TOWER_KINDS + 1],
				pick(colors, index)
			)
		end
	end
end

--[[
	Builds a suspension bridge whose deck runs between two points.
]]
function Module.addBridge(
	group: Group,
	from: Vector3,
	to: Vector3,
	towerHeight: number,
	color: Color3
)
	local frame = CFrame.lookAt(from, to)
	local length = (to - from).Magnitude
	local half = 11
	local function at(side: number, height: number, along: number): Vector3
		return frame * Vector3.new(side * half, height, -along)
	end
	addBlock(
		group,
		frame * CFrame.new(0, 0, -length / 2),
		Vector3.new(half * 2 + 6, 5, length),
		color:Lerp(DARK, 0.25)
	)
	local towers = { length * 0.24, length * 0.76 }
	for _, along in towers do
		for _, side in { -1, 1 } do
			for tier = 0, 2 do
				local tall = (towerHeight + 60) / 3
				addBlock(
					group,
					frame * CFrame.new(side * half, -60 + tall * (tier + 0.5), -along),
					Vector3.new(7 - tier * 1.2, tall + 0.4, 9 - tier * 1.4),
					color
				)
			end
		end
		for _, share in { 0.36, 0.66, 0.96 } do
			addBlock(
				group,
				frame * CFrame.new(0, towerHeight * share, -along),
				Vector3.new(half * 2, 7, 4),
				color
			)
		end
	end
	-- Each cable sags to just above the deck in the middle of the bridge.
	local function getCableHeight(along: number): number
		if along < towers[1] then
			return 4 + (towerHeight - 4) * (along / towers[1]) ^ 1.6
		elseif along > towers[2] then
			return 4 + (towerHeight - 4) * ((length - along) / (length - towers[2])) ^ 1.6
		end
		local share = (along - length / 2) / (towers[2] - length / 2)
		return 8 + (towerHeight - 8) * share * share
	end
	local steps = 28
	for _, side in { -1, 1 } do
		for step = 1, steps do
			local low = length * (step - 1) / steps
			local high = length * step / steps
			addBar(
				group,
				at(side, getCableHeight(low), low),
				at(side, getCableHeight(high), high),
				2,
				color
			)
			if getCableHeight(high) > 10 then
				addBar(group, at(side, 0, high), at(side, getCableHeight(high), high), 0.7, color)
			end
		end
	end
end

--[[
	Builds a big wheel that turns slowly, facing along the frame.
]]
function Module.addFerrisWheel(group: Group, base: CFrame, radius: number)
	local hub = base * CFrame.new(0, radius + 8, 0)
	for _, z in { -5, 5 } do
		for _, side in { -1, 1 } do
			addBar(
				group,
				base * Vector3.new(side * radius * 0.55, 0, z),
				hub * Vector3.new(0, 0, z),
				2.4,
				WHITE
			)
		end
	end
	local pieces: { ActorPiece } = {
		{
			Size = Vector3.new(9, 9, 12),
			Offset = CFrame.identity,
			Color = PAINT[1],
			Shape = "Block",
		},
	}
	local cabins = 12
	for index = 1, cabins do
		local turn = CFrame.Angles(0, 0, index / cabins * math.pi * 2)
		table.insert(pieces, {
			Size = Vector3.new(1.8, radius * 2.1, 1.8),
			Offset = turn,
			Color = WHITE,
			Shape = "Block",
		})
		table.insert(pieces, {
			Size = Vector3.new(9, 9, 8),
			Offset = turn * CFrame.new(0, radius + 3, 0),
			Color = pick(PAINT, index),
			Shape = "Block",
		})
		for half = 0, 1 do
			local arc = CFrame.Angles(0, 0, (index + 0.25 + half * 0.5) / cabins * math.pi * 2)
			table.insert(pieces, {
				Size = Vector3.new(radius * 0.29, 2.4, 2.4),
				Offset = arc * CFrame.new(0, radius, 0),
				Color = DARK,
				Shape = "Block",
			})
		end
	end
	ActorClientService:Add(group.Folder, pieces, 0, function(seconds: number): CFrame
		return hub * CFrame.Angles(0, 0, seconds * 0.22)
	end)
end

--[[
	Builds a wooden coaster that runs around an oval, all humps and trestles,
	with a train that never stops. Its center is on the deck it stands on.
]]
function Module.addCoaster(group: Group, center: Vector3, size: Vector3, color: Color3)
	local function getSpot(lap: number): Vector3
		local angle = lap * math.pi * 2
		local hump = 0.5 + 0.5 * math.cos(angle * COASTER_HUMPS)
		-- One end stands tall and the far one stays low.
		local rise = 0.62 + 0.38 * math.cos(angle)
		return center
			+ Vector3.new(
				math.cos(angle) * size.X / 2,
				5 + (size.Y - 5) * hump * rise,
				math.sin(angle) * size.Z / 2
			)
	end
	for step = 1, COASTER_STEPS do
		local low = getSpot((step - 1) / COASTER_STEPS)
		local high = getSpot(step / COASTER_STEPS)
		addBar(group, low, high, 2, color)
		local foot = Vector3.new(high.X, center.Y, high.Z)
		addBar(group, foot, high, 1.1, WHITE)
		if step % 2 == 0 then
			addBar(group, foot, low, 0.7, WHITE)
		end
	end
	for car = 0, 2 do
		ActorClientService:Add(
			group.Folder,
			{
				{
					Size = Vector3.new(5, 4, 6),
					Offset = CFrame.new(0, 3, 0),
					Color = pick(PAINT, car),
					Shape = "Block",
				},
			},
			0,
			function(seconds: number): CFrame
				local lap = seconds / COASTER_LAP_SECONDS - car * 0.022
				return CFrame.lookAt(getSpot(lap), getSpot(lap + 0.004))
			end
		)
	end
end

function Module.addLighthouse(group: Group, position: Vector3, height: number, stripe: Color3)
	local base = CFrame.new(position)
	for turn = 0, 2 do
		addBlock(
			group,
			base * CFrame.Angles(turn * 0.14, turn * 1.1, 0.1),
			Vector3.new(height * 0.8, height * 0.24, height * 0.6),
			STONE,
			Enum.Material.Slate
		)
	end
	local bands = 6
	for band = 0, bands - 1 do
		addColumn(
			group,
			base * CFrame.new(0, height * (0.12 + (band + 0.5) / bands * 0.8), 0),
			height * (0.24 - band * 0.017),
			height / bands * 0.82,
			if band % 2 == 0 then WHITE else stripe
		)
	end
	addColumn(group, base * CFrame.new(0, height * 0.93, 0), height * 0.22, 2, DARK)
	addColumn(group, base * CFrame.new(0, height, 0), height * 0.12, height * 0.12, LAMP).Material =
		Enum.Material.Neon
	addCone(group, base * CFrame.new(0, height * 1.05, 0), height * 0.2, height * 0.12, DARK)
end

--[[
	Builds an old stone castle of round towers with slate roofs.
]]
function Module.addCastle(group: Group, base: CFrame, scale: number)
	-- The walls carry on underground, so a slope never shows their feet.
	local function addSpire(x: number, z: number, width: number, height: number)
		local foot = base * CFrame.new(x * scale, 0, z * scale)
		addColumn(
			group,
			foot * CFrame.new(0, (height - CASTLE_FOOTING) * scale / 2, 0),
			width * scale,
			(height + CASTLE_FOOTING) * scale,
			STONE
		).Material =
			Enum.Material.Brick
		addColumn(
			group,
			foot * CFrame.new(0, height * scale * 0.94, 0),
			width * scale * 1.16,
			height * scale * 0.07,
			STONE:Lerp(DARK, 0.3)
		)
		for window = 1, 2 do
			addBlock(
				group,
				foot * CFrame.new(0, height * scale * (0.3 + window * 0.24), -width * scale * 0.48),
				Vector3.new(0.24, 0.4, 0.16) * width * scale,
				DARK
			)
		end
		addCone(
			group,
			foot * CFrame.new(0, height * scale, 0),
			width * scale * 1.35,
			height * scale * 0.42,
			SLATE_ROOF
		)
	end
	addBlock(
		group,
		base * CFrame.new(0, (52 - CASTLE_FOOTING) / 2 * scale, 0),
		Vector3.new(96, 52 + CASTLE_FOOTING, 50) * scale,
		STONE,
		Enum.Material.Brick
	)
	for tooth = -5, 5 do
		addBlock(
			group,
			base * CFrame.new(tooth * 9 * scale, 55 * scale, -23 * scale),
			Vector3.new(4.6, 7, 4) * scale,
			STONE
		)
	end
	addBlock(
		group,
		base * CFrame.new(0, 14 * scale, -25 * scale),
		Vector3.new(18, 30, 3) * scale,
		DARK
	)
	addSpire(-48, -20, 22, 84)
	addSpire(48, -20, 22, 84)
	addSpire(-24, 14, 20, 118)
	addSpire(26, 12, 20, 106)
	addSpire(0, 4, 26, 158)
end

--[[
	Builds a stone bridge on tall arches, with a small train going across.
]]
function Module.addViaduct(group: Group, from: Vector3, to: Vector3, depth: number)
	local frame = CFrame.lookAt(from, to)
	local length = (to - from).Magnitude
	addBlock(group, frame * CFrame.new(0, 0, -length / 2), Vector3.new(20, 9, length), STONE)
	addBlock(
		group,
		frame * CFrame.new(0, 5.4, -length / 2),
		Vector3.new(22, 2.4, length),
		STONE:Lerp(WHITE, 0.5)
	)
	local arches = math.round(length / 62)
	local span = length / arches
	for pier = 0, arches do
		addBlock(
			group,
			frame * CFrame.new(0, -depth / 2, -pier * span),
			Vector3.new(16, depth, 13),
			STONE
		)
		if pier == arches then
			break
		end
		for slice = 0, 4 do
			-- Slabs that follow a half circle fill in the corners of each arch.
			local along = ((slice + 0.5) / 5 - 0.5) * (span - 13)
			local reach = (span - 13) / 2
			local drop = reach - math.sqrt(math.max(reach ^ 2 - along ^ 2, 0))
			addBlock(
				group,
				frame * CFrame.new(0, -4 - drop / 2, -(pier + 0.5) * span + along),
				Vector3.new(15, drop + 2, (span - 13) / 5 + 0.4),
				STONE
			)
		end
	end
	local pieces: { ActorPiece } = {}
	for carriage = 0, 5 do
		table.insert(pieces, {
			Size = Vector3.new(11, 13, 19),
			Offset = CFrame.new(0, 13, carriage * 18),
			Color = if carriage == 0 then DARK else PAINT[1],
			Shape = "Block",
		})
	end
	table.insert(pieces, {
		Size = Vector3.new(5, 12, 5),
		Offset = CFrame.new(0, 21, -4),
		Color = DARK,
		Shape = "Block",
	})
	ActorClientService:Add(group.Folder, pieces, 0, function(seconds: number): CFrame
		return frame * CFrame.new(0, 0, -((seconds * 24) % length))
	end)
end

--[[
	Builds a white observatory with one big dome and two small ones.
]]
function Module.addObservatory(group: Group, base: CFrame, scale: number)
	-- A stone terrace levels the slope it stands on.
	addBlock(group, base * CFrame.new(0, -14 * scale, 0), Vector3.new(92, 28, 40) * scale, STONE)
	addBlock(group, base * CFrame.new(0, 9 * scale, 0), Vector3.new(80, 18, 24) * scale, WHITE)
	for column = -7, 7 do
		addColumn(
			group,
			base * CFrame.new(column * 5.2 * scale, 9 * scale, -12.6 * scale),
			2 * scale,
			17 * scale,
			STONE
		)
	end
	for _, dome in { Vector3.new(0, 30, 34), Vector3.new(-34, 22, 17), Vector3.new(34, 22, 17) } do
		addColumn(
			group,
			base * CFrame.new(dome.X * scale, dome.Y * scale * 0.5, 0),
			dome.Z * scale,
			dome.Y * scale,
			WHITE
		)
		addDome(
			group,
			base * CFrame.new(dome.X * scale, dome.Y * scale, 0),
			Vector3.one * dome.Z * scale * 0.98,
			Color3.fromRGB(104, 128, 120)
		)
	end
end

--[[
	Builds a three-legged radio mast in red and white.
]]
function Module.addRadioTower(group: Group, position: Vector3, height: number, color: Color3)
	for leg = 0, 2 do
		local angle = leg / 3 * math.pi * 2
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local foot = position + out * height * 0.16
		local waist = position + out * height * 0.055 + Vector3.yAxis * height * 0.6
		local tip = position + out * height * 0.1 + Vector3.yAxis * height
		addBar(group, foot, waist, 5, color)
		addBar(group, waist, waist:Lerp(tip, 0.5), 4, WHITE)
		addBar(group, waist:Lerp(tip, 0.5), tip, 3, color)
	end
	for _, share in { 0.25, 0.45, 0.62, 0.8 } do
		addColumn(
			group,
			CFrame.new(position + Vector3.yAxis * height * share),
			height * (0.3 - math.min(share, 0.6) * 0.28),
			4,
			if share == 0.45 then WHITE else color
		)
	end
end

return Module
