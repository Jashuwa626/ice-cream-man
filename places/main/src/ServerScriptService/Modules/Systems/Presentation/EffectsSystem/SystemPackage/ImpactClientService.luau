--!strict

const Debris = game:GetService("Debris")
const RunService = game:GetService("RunService")

const CraterSculptor = require("./CraterSculptor")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

export type ImpactOptions = {
	Radius: number, -- of the crater
	Seconds: number, -- until the ground closes again, unless it is released before
	IsSmall: boolean?, -- leaves out the slabs, spikes, and rings
}

type Kind = "Block" | "Wedge" | "Puff"
-- One moving piece of an impact. It places its part, and returns false once done.
type Piece = {
	Part: BasePart,
	Kind: Kind,
	Move: (part: BasePart, age: number) -> CFrame?,
	StartedAt: number,
}
type Crater = {
	Part: BasePart,
	Spot: Vector3,
	Turn: number,
	Size: Vector3,
	Offset: Vector3,
	StartedAt: number,
	EndsAt: number,
}

const VARIANTS = 2
const WHITE = Color3.new(1, 1, 1)
const FLASH = Color3.fromRGB(255, 240, 214)
const HAZE = "rbxasset://textures/particles/smoke_main.dds"
const HAZE_SECONDS = 1.9
const DUST_LIGHT = Color3.fromRGB(236, 222, 200)
const DUST_DARK = Color3.fromRGB(176, 156, 160)
const NEON = Enum.Material.Neon
const PLAIN = Enum.Material.SmoothPlastic
const STORED = CFrame.new(0, -400, 0)
-- Past this many pieces at once, new impacts get simpler so phones keep up.
const MOST_PIECES = 320
const FAR = 190
const GRAVITY = 95

const OPEN_SECONDS = 0.13
const CLOSE_SECONDS = 0.6
const SPIKE_SECONDS = 0.34
const SLAB_SECONDS = 1.5
const RING_SECONDS = 0.5

local Module = {}

local random = Random.new()
local ground = Color3.fromRGB(120, 108, 116)
local templates: { CraterSculptor.Sculpture } = {}
local pools: { [Kind]: { BasePart } } = { Block = {}, Wedge = {}, Puff = {} }
local pieces: { Piece } = {}
local craters: { Crater } = {}
local isRunning = false

local function build(kind: Kind): BasePart
	local part: BasePart
	if kind == "Block" then
		part = Shapes.block("Rock", Vector3.one, STORED, WHITE)
	elseif kind == "Wedge" then
		part = Shapes.wedge("Rock", Vector3.one, STORED, WHITE)
	else
		part = Shapes.puff("Dust", Vector3.one, STORED, WHITE)
	end
	part.CastShadow = false
	part.Parent = workspace
	return part
end

local function take(kind: Kind, color: Color3, material: Enum.Material): BasePart
	local taken = table.remove(pools[kind]) or build(kind)
	taken.Color = color
	taken.Material = material
	taken.Transparency = 0
	return taken
end

local function getOut(value: number): number
	return 1 - (1 - value) ^ 3
end

-- Overshoots a little, then settles.
local function getSpring(value: number): number
	local back = value - 1
	return 1 + 2.4 * back ^ 3 + 1.4 * back ^ 2
end

local function update()
	local now = os.clock()
	local parts: { BasePart } = {}
	local cframes: { CFrame } = {}
	for index = #pieces, 1, -1 do
		local piece = pieces[index]
		local place = piece.Move(piece.Part, now - piece.StartedAt)
		table.insert(parts, piece.Part)
		table.insert(cframes, place or STORED)
		if not place then
			table.insert(pools[piece.Kind], piece.Part)
			pieces[index] = pieces[#pieces]
			table.remove(pieces)
		end
	end
	for index = #craters, 1, -1 do
		local crater = craters[index]
		local opened = math.clamp((now - crater.StartedAt) / OPEN_SECONDS, 0, 1)
		local closed = math.clamp((now - crater.EndsAt) / CLOSE_SECONDS, 0, 1)
		if closed >= 1 then
			crater.Part:Destroy()
			table.remove(craters, index)
			continue
		end
		if opened < 1 or crater.Part.Size ~= crater.Size then
			local grown = 0.25 + 0.75 * getSpring(opened)
			crater.Part.Size = if opened < 1 then crater.Size * grown else crater.Size
		end
		table.insert(parts, crater.Part)
		table.insert(
			cframes,
			CFrame.new(crater.Spot - Vector3.yAxis * closed * crater.Size.Y * 1.2)
				* CFrame.Angles(0, crater.Turn, 0)
				* CFrame.new(crater.Offset)
		)
	end
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

local function start()
	if not isRunning then
		isRunning = true
		RunService.PreRender:Connect(update)
	end
end

local function addPiece(
	kind: Kind,
	color: Color3,
	material: Enum.Material,
	move: (part: BasePart, age: number) -> CFrame?
)
	table.insert(pieces, {
		Part = take(kind, color, material),
		Kind = kind,
		Move = move,
		StartedAt = os.clock(),
	})
end

-- Tall white shards that stab up and out, and are gone in a blink.
local function addSpikes(spot: Vector3, radius: number, count: number)
	for index = 1, count do
		local angle = (index + random:NextNumber(-0.35, 0.35)) * math.pi * 2 / count
		local lean = random:NextNumber(0.12, 0.62)
		local height = radius * random:NextNumber(0.9, 2.1) * (1 - lean * 0.45)
		local width = radius * random:NextNumber(0.1, 0.2)
		local foot = CFrame.new(spot) * CFrame.Angles(0, angle, 0)
		local distance = radius * random:NextNumber(0.3, 0.75)
		addPiece("Wedge", WHITE, NEON, function(part, age)
			local share = age / SPIKE_SECONDS
			if share >= 1 then
				return nil
			end
			-- Up within a few frames, then it only thins out.
			local tall = height * getOut(math.min(share / 0.28, 1))
			local thin = width * (1 - math.max(share - 0.3, 0) / 0.7)
			part.Size = Vector3.new(thin * 0.5, tall, thin)
			return foot
				* CFrame.new(0, 0, -distance - share * radius * 0.25)
				* CFrame.Angles(-lean, 0, 0)
				* CFrame.new(0, tall / 2, 0)
		end)
	end
end

-- Slabs of the floor heave up around the hole, hang, and sink back.
local function addSlabs(spot: Vector3, radius: number, count: number)
	for index = 1, count do
		local angle = (index + random:NextNumber(-0.3, 0.3)) * math.pi * 2 / count
		local size = Vector3.new(
			radius * random:NextNumber(0.26, 0.5),
			radius * random:NextNumber(0.12, 0.22),
			radius * random:NextNumber(0.24, 0.42)
		)
		local color = ground:Lerp(
			if index % 2 == 0 then DUST_LIGHT else DUST_DARK,
			random:NextNumber(0.1, 0.35)
		)
		local tilt = random:NextNumber(0.35, 0.8)
		local roll = random:NextNumber(-0.3, 0.3)
		local wait = random:NextNumber(0, 0.06)
		local place = CFrame.new(spot)
			* CFrame.Angles(0, angle, 0)
			* CFrame.new(0, 0, -radius * random:NextNumber(0.92, 1.12))
		addPiece(if index % 3 == 0 then "Wedge" else "Block", color, PLAIN, function(part, age)
			if age > SLAB_SECONDS then
				return nil
			end
			part.Size = size
			local up = getSpring(math.clamp((age - wait) / 0.16, 0, 1))
			local down = math.clamp((age - SLAB_SECONDS + 0.4) / 0.4, 0, 1) ^ 2
			local height = radius * 0.1 * up - (radius * 0.5) * down - size.Y * (1 - up)
			return place * CFrame.new(0, height, 0) * CFrame.Angles(tilt * up, 0, roll * up)
		end)
	end
end

-- Chunks fly off, tumble, and bounce once.
local function addRocks(spot: Vector3, radius: number, count: number)
	for index = 1, count do
		local angle = random:NextNumber(0, math.pi * 2)
		local size = Vector3.new(
			random:NextNumber(0.6, 1.2),
			random:NextNumber(0.5, 1),
			random:NextNumber(0.6, 1.3)
		) * math.clamp(radius * random:NextNumber(0.07, 0.17), 0.4, 2.4)
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
			* radius
			* random:NextNumber(0.7, 2.2)
		local rise = random:NextNumber(20, 30 + radius * 1.6)
		local spin = random:NextUnitVector() * random:NextNumber(5, 13)
		local lands = 2 * rise / GRAVITY
		local bounce = rise * 0.36
		local seconds = lands + 2 * bounce / GRAVITY
		local origin = spot + out * 0.25
		local color = ground:Lerp(if index % 3 == 0 then DUST_LIGHT else DUST_DARK, 0.3)
		addPiece(if index % 2 == 0 then "Wedge" else "Block", color, PLAIN, function(part, age)
			if age > seconds + 0.5 then
				return nil
			end
			local time = math.min(age, seconds)
			local height = if time < lands
				then rise * time - GRAVITY / 2 * time ^ 2
				else bounce * (time - lands) - GRAVITY / 2 * (time - lands) ^ 2
			-- Drawn on twos while it flies, like a cel, so it snaps instead of gliding.
			local turned = if time < seconds then (time * 24) // 2 / 12 else seconds
			part.Size = size * (1 - math.clamp((age - seconds) / 0.5, 0, 1) * 0.95)
			return CFrame.new(origin + out * time + Vector3.yAxis * math.max(height, size.Y * 0.3))
				* CFrame.Angles(spin.X * turned, spin.Y * turned, spin.Z * turned)
		end)
	end
end

-- A skirt of dust that rolls outward in clumps, then shrinks away.
local function addDust(spot: Vector3, radius: number, count: number)
	for index = 1, count do
		local angle = (index + random:NextNumber(-0.4, 0.4)) * math.pi * 2 / count
		local along = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local size = radius * random:NextNumber(0.2, 0.42)
		local seconds = random:NextNumber(0.75, 1.25)
		local reach = radius * random:NextNumber(1.15, 1.7)
		local rise = radius * random:NextNumber(0.1, 0.4)
		local color = DUST_LIGHT:Lerp(DUST_DARK, (index % 3) / 2):Lerp(ground, 0.4)
		addPiece("Puff", color, PLAIN, function(part, age)
			local share = age / seconds
			if share >= 1 then
				return nil
			end
			local swell = getOut(math.min(share / 0.3, 1)) * (1 - math.max(share - 0.4, 0) / 0.6)
			part.Size = Vector3.new(size, size * 0.62, size) * math.max(swell, 0.02)
			part.Transparency = math.max(share - 0.5, 0)
			local place = spot + along * reach * (0.35 + 0.65 * getOut(share))
			return CFrame.new(place + Vector3.yAxis * (size * 0.2 + rise * share))
		end)
	end
end

-- Soft dust that hangs in the air after everything else has landed.
local function addHaze(spot: Vector3, radius: number, count: number)
	local attachment = Instance.new("Attachment")
	attachment.Position = spot + Vector3.yAxis * radius * 0.12
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = HAZE
	emitter.Enabled = false
	emitter.Color = ColorSequence.new(DUST_LIGHT:Lerp(ground, 0.5), DUST_DARK:Lerp(ground, 0.6))
	emitter.LightEmission = 0
	emitter.LightInfluence = 1
	emitter.Lifetime = NumberRange.new(HAZE_SECONDS * 0.5, HAZE_SECONDS)
	emitter.Speed = NumberRange.new(radius * 1.2, radius * 3.4)
	emitter.Drag = 3.4
	emitter.Acceleration = Vector3.yAxis * 2.5
	emitter.SpreadAngle = Vector2.new(84, 84)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-24, 24)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, radius * 0.3),
		NumberSequenceKeypoint.new(0.25, radius * 0.7),
		NumberSequenceKeypoint.new(1, radius * 1.05),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(0.4, 0.66),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Parent = attachment
	attachment.Parent = workspace.Terrain
	emitter:Emit(count)
	Debris:AddItem(attachment, HAZE_SECONDS + 0.2)
end

-- A shock ring, torn into dashes that get thinner as it spreads.
local function addRing(spot: Vector3, radius: number, height: number, wait: number, count: number)
	local turn = random:NextNumber(0, 6)
	for index = 1, count do
		local angle = turn + index * math.pi * 2 / count
		local arc = random:NextNumber(0.45, 0.95) * math.pi * 2 / count
		local seconds = RING_SECONDS * random:NextNumber(0.85, 1.15)
		addPiece("Block", WHITE, NEON, function(part, age)
			local share = (age - wait) / seconds
			if share >= 1 then
				return nil
			elseif share < 0 then
				return STORED
			end
			local reach = radius * (0.6 + 1.5 * getOut(share))
			local thin = radius * 0.05 * (1 - share)
			part.Size = Vector3.new(reach * arc, thin, thin * 2.4)
			part.Transparency = 0.15 + share * 0.6
			return CFrame.new(spot + Vector3.yAxis * height * (1 + share * 0.3))
				* CFrame.Angles(0, angle, 0)
				* CFrame.new(0, 0, -reach)
		end)
	end
end

-- White for two frames, which is what makes a hit read as a hit.
local function addFlash(spot: Vector3, radius: number)
	addPiece("Puff", FLASH, NEON, function(part, age)
		if age > 0.09 then
			return nil
		end
		part.Size = Vector3.new(1.3, 0.6, 1.3) * radius * (0.6 + age * 5)
		return CFrame.new(spot)
	end)
end

local function addCrater(spot: Vector3, options: ImpactOptions): Crater?
	if #templates == 0 then
		return nil
	end
	local template = templates[random:NextInteger(1, #templates)]
	local part = template.Part:Clone()
	local scale = options.Radius / CraterSculptor.Radius
	local size = part.Size * scale
	local crater: Crater = {
		Part = part,
		Spot = spot,
		Turn = random:NextNumber(0, math.pi * 2),
		Size = size,
		-- Just off the floor, and never level with a crater next to it.
		Offset = template.Offset * scale + Vector3.yAxis * random:NextNumber(0.02, 0.08),
		StartedAt = os.clock(),
		EndsAt = os.clock() + options.Seconds,
	}
	part.Size = size * 0.25
	part.Parent = workspace
	table.insert(craters, crater)
	return crater
end

--[[
	Sculpts craters in the colors of a floor ahead of time.
]]
function Module:PrepareAsync(newGround: Color3)
	if newGround == ground and #templates > 0 then
		return
	end
	ground = newGround
	local sculpted: { CraterSculptor.Sculpture } = {}
	for seed = 1, VARIANTS do
		local crater = CraterSculptor.sculptAsync(newGround, seed)
		if crater then
			table.insert(sculpted, crater)
		end
	end
	if ground ~= newGround then
		return
	end
	for _, template in templates do
		template.Part:Destroy()
	end
	templates = sculpted
end

--[[
	Blows a crater open: a white flash, spikes, and shock rings, then heaving slabs,
	rocks, and dust. Returns what closes the crater early.
]]
function Module:Blast(spot: Vector3, options: ImpactOptions): () -> ()
	start()
	local radius = options.Radius
	local crater = addCrater(spot, options)
	local camera = workspace.CurrentCamera
	local isFar = (camera.CFrame.Position - spot).Magnitude > FAR
	if #pieces > MOST_PIECES or isFar then
		addDust(spot, radius, 4)
		addRocks(spot, radius, 2)
	elseif options.IsSmall then
		addDust(spot, radius, 4)
		addHaze(spot, radius, 4)
		addRocks(spot, radius, 4)
		addSpikes(spot, radius, 4)
	else
		local detail = math.clamp(radius / 10, 0.8, 1.7)
		addFlash(spot, radius)
		addSpikes(spot, radius, math.round(11 * detail))
		addSlabs(spot, radius, math.round(8 * detail))
		addRocks(spot, radius, math.round(9 * detail))
		addDust(spot, radius, math.round(11 * detail))
		addHaze(spot, radius, math.round(14 * detail))
		addRing(spot, radius, 1.2, 0, 9)
		if radius > 10 then
			addRing(spot, radius * 0.8, radius * 0.5, 0.07, 8)
		end
	end
	return function()
		if crater then
			crater.EndsAt = math.min(crater.EndsAt, os.clock())
		end
	end
end

--[[
	Kicks a few rocks and some dust off the floor, without a crater.
]]
function Module:Chip(spot: Vector3, radius: number)
	start()
	if #pieces < MOST_PIECES then
		addRocks(spot, radius, 2)
		addDust(spot, radius, 2)
	end
end

--[[
	Puffs some dust off the floor.
]]
function Module:Puff(spot: Vector3, radius: number)
	start()
	if #pieces < MOST_PIECES then
		addDust(spot, radius, 7)
	end
end

--[[
	Heaves a slab of the floor up at a spot, with some rocks.
]]
function Module:Heave(spot: Vector3, radius: number)
	start()
	if #pieces < MOST_PIECES then
		addSlabs(spot, radius, 3)
		addRocks(spot, radius, 1)
		addDust(spot, radius, 2)
	end
end

function Module:Clear()
	for _, crater in craters do
		crater.Part:Destroy()
	end
	table.clear(craters)
end

return Module
