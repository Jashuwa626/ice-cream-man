--!strict

const GeometryService = game:GetService("GeometryService")

const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

const SECTORS = 22
-- How far out and how high each ring is, as shares of the crater, from the middle.
const RINGS = { { 0.13, 0.006 }, { 0.36, 0.01 }, { 0.42, 0.018 }, { 0.68, 0.022 } }
const LIP = 0.026 -- how high the torn edge stands
const THICKNESS = 0.012
const RUBBLE = 9
const PEBBLES = 14
const SUN = Vector3.new(-0.75, 0, -0.66)
const INK = Color3.fromRGB(44, 32, 46)
const SHADOW = Color3.fromRGB(84, 62, 104)
const OCHRE = Color3.fromRGB(204, 160, 96)
const YELLOW = Color3.fromRGB(206, 170, 84)

export type Sculpture = {
	Part: BasePart,
	Offset: Vector3, -- from the middle of the crater on the floor to the part's own
}

local Module = {}

-- How wide a sculpted crater is, for whoever scales it. Unions keep more detail when
-- they are not tiny.
Module.Radius = 20

local function put(parts: { BasePart }, part: BasePart)
	part.CastShadow = false
	table.insert(parts, part)
end

-- Two wedges back to back make any triangle.
local function addTriangle(
	parts: { BasePart },
	first: Vector3,
	second: Vector3,
	third: Vector3,
	color: Color3
)
	local a, b, c = first, second, third
	local ab, ac, bc = b - a, c - a, c - b
	local abLength, acLength, bcLength = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abLength > acLength and abLength > bcLength then
		c, a = a, c
	elseif acLength > bcLength and acLength > abLength then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab).Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	local thickness = THICKNESS * Module.Radius
	-- Slivers thinner than this break the union.
	local function addWedge(depth: number, cframe: CFrame)
		if depth > 0.05 and height > 0.05 then
			put(parts, Shapes.wedge("Crater", Vector3.new(thickness, height, depth), cframe, color))
		end
	end
	addWedge(math.abs(ab:Dot(back)), CFrame.fromMatrix((a + b) / 2, right, up, back))
	addWedge(math.abs(ac:Dot(back)), CFrame.fromMatrix((a + c) / 2, -right, up, -back))
end

local function addQuad(
	parts: { BasePart },
	a: Vector3,
	b: Vector3,
	c: Vector3,
	d: Vector3,
	color: Color3
)
	addTriangle(parts, a, b, c, color)
	addTriangle(parts, a, c, d, color)
end

local function addCrack(parts: { BasePart }, points: { Vector3 }, width: number)
	for index = 1, #points - 1 do
		local from, to = points[index], points[index + 1]
		local thinned = width * (1 - (index - 1) / (#points - 0.6))
		put(
			parts,
			Shapes.block(
				"Crack",
				Vector3.new(thinned, THICKNESS * Module.Radius, (to - from).Magnitude + thinned),
				CFrame.lookAt((from + to) / 2, to),
				INK
			)
		)
	end
end

-- Broken slabs that stay leaning around the edge, and pebbles past them.
local function addRubble(parts: { BasePart }, random: Random, ground: Color3, dark: Color3)
	local radius = Module.Radius
	for index = 1, RUBBLE + PEBBLES do
		local isSlab = index <= RUBBLE
		local size = if isSlab then random:NextNumber(0.1, 0.24) else random:NextNumber(0.02, 0.05)
		local reach = if isSlab then random:NextNumber(0.9, 1.12) else random:NextNumber(0.95, 1.6)
		local place = CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0)
			* CFrame.new(0, size * radius * 0.12, -reach * radius)
			* CFrame.Angles(random:NextNumber(0.2, 0.6), random:NextNumber(-0.6, 0.6), 0)
		local shape = Vector3.new(size, size * 0.42, size * random:NextNumber(0.7, 1.1)) * radius
		local color = ground:Lerp(if index % 2 == 0 then OCHRE else dark, 0.28)
		put(
			parts,
			if index % 3 == 0
				then Shapes.wedge("Rubble", shape, place, color)
				else Shapes.block("Rubble", shape, place, color)
		)
	end
end

--[[
	Sculpts a torn crater, painted in flat shades the way an anime background is. The
	floor can't be dug into, so the paint makes the hollow: every ring is darker than the
	one around it, and the side away from the sun is lit. Returns nil when Roblox can't
	join it.
]]
function Module.sculptAsync(ground: Color3, seed: number): Sculpture?
	local random = Random.new(seed)
	local radius = Module.Radius
	local lit = ground:Lerp(OCHRE, 0.5)
	local dark = ground:Lerp(SHADOW, 0.6):Lerp(INK, 0.35)
	local parts: { BasePart } = {}
	-- The joined part takes its axes from the first one, so that one lies straight.
	put(parts, Shapes.block("Crater", Vector3.one * 0.1, CFrame.identity, dark))

	-- Each spoke goes from the middle to the floor outside.
	local spokes: { { Vector3 } } = {}
	for sector = 1, SECTORS do
		local angle = (sector + random:NextNumber(-0.3, 0.3)) * math.pi * 2 / SECTORS
		local along = Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius
		local spoke: { Vector3 } = {}
		for _, ring in RINGS do
			table.insert(
				spoke,
				along * ring[1] * random:NextNumber(0.88, 1.12) + Vector3.yAxis * radius * ring[2]
			)
		end
		-- A long tear now and then, between short ones.
		local reach = if random:NextNumber() < 0.3
			then random:NextNumber(1.05, 1.32)
			else random:NextNumber(0.76, 1)
		table.insert(spoke, along * reach + Vector3.yAxis * radius * LIP)
		table.insert(spoke, along * (reach + 0.05) - Vector3.yAxis * radius * 0.012)
		table.insert(spokes, spoke)
	end

	local middle = Vector3.yAxis * radius * 0.004
	for sector = 1, SECTORS do
		local spoke, after = spokes[sector], spokes[sector % SECTORS + 1]
		local facing = (spoke[1] + after[1]).Unit:Dot(SUN)
		local wobble = random:NextNumber(-0.1, 0.1)
		-- How dark a ring is, from 0 for full light.
		local function shade(depth: number): Color3
			local share = math.clamp(0.55 - facing * 0.75 + wobble, 0, 1)
			return dark:Lerp(lit, share):Lerp(INK, depth)
		end
		local wall = shade(0.03)
		if facing < 0 and random:NextNumber() < 0.35 then
			wall = wall:Lerp(YELLOW, 0.4)
		end
		addTriangle(parts, middle, spoke[1], after[1], shade(0.72))
		addQuad(parts, spoke[1], after[1], after[2], spoke[2], shade(0.4))
		addQuad(parts, spoke[2], after[2], after[3], spoke[3], dark:Lerp(INK, 0.6))
		addQuad(parts, spoke[3], after[3], after[4], spoke[4], shade(0.2))
		addQuad(parts, spoke[4], after[4], after[5], spoke[5], wall)
		addQuad(parts, spoke[5], after[5], after[6], spoke[6], dark:Lerp(INK, 0.35))

		-- Cracks of every length, and only some of them reach the middle or the floor.
		local lift = Vector3.yAxis * radius * 0.008
		local aside = Vector3.new(-spoke[5].Z, 0, spoke[5].X).Unit * radius
		local function bend(point: Vector3, most: number): Vector3
			return point + aside * random:NextNumber(-most, most) + lift
		end
		local crack: { Vector3 } = {}
		if sector % 3 == 0 then
			table.insert(crack, spoke[6] + (spoke[6] - spoke[4]) * random:NextNumber(0.5, 1.1))
			table.insert(crack, bend(spoke[6], 0.03))
		end
		table.insert(crack, spoke[5] + lift)
		table.insert(crack, bend(spoke[5]:Lerp(spoke[4], 0.5), 0.04))
		table.insert(crack, bend(spoke[4], 0.03))
		if sector % 2 == 0 then
			table.insert(crack, bend(spoke[3], 0.02))
			table.insert(crack, bend(spoke[2]:Lerp(spoke[1], 0.6), 0.02))
		end
		addCrack(parts, crack, radius * random:NextNumber(0.018, 0.034))
		if sector % 2 == 1 then
			-- A branch that splits off across the wall.
			local from = spoke[5]:Lerp(spoke[4], 0.5) + lift
			addCrack(
				parts,
				{ from, from:Lerp(after[4], 0.55) + lift, bend(after[4], 0.02) },
				radius * 0.014
			)
		end
	end
	addRubble(parts, random, ground, dark)

	local base = table.remove(parts, 1) :: BasePart
	-- Joining throws when a shape is too thin, or when the service is busy.
	local hasJoined, joined = pcall(function(): { Instance }
		return GeometryService:UnionAsync(base, parts, {
			CollisionFidelity = Enum.CollisionFidelity.Box,
			RenderFidelity = Enum.RenderFidelity.Precise,
			SplitApart = false,
		})
	end)
	base:Destroy()
	for _, part in parts do
		part:Destroy()
	end
	local crater = if hasJoined then joined[1] else nil
	if not crater or not crater:IsA("PartOperation") then
		return nil
	end
	crater.Name = "Crater"
	crater.UsePartColor = false
	crater.Anchored = true
	crater.CanCollide = false
	crater.CanQuery = false
	crater.CanTouch = false
	crater.CastShadow = false
	return { Part = crater :: BasePart, Offset = crater.Position }
end

return Module
