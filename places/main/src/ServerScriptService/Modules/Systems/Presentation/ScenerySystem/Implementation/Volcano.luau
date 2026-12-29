--!strict

const GuiService = game:GetService("GuiService")
const RunService = game:GetService("RunService")

const ActorClientService = require("../SystemPackage/ActorClientService")
const BurstClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/EffectsSystem/SystemPackage/BurstClientService"
)
const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const Landforms = require("./Landforms")
const SceneryClientService = require("../SystemPackage/SceneryClientService")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const playSound = require("@game/ServerScriptService/Modules/Utilities/playSound")

type Group = SceneryClientService.Group

type Ring = { Reach: number, Height: number }

const FOOT = HillLayout.CrestPosition.Y - 14
const CENTER = Vector3.new(0, FOOT, HillLayout.CrestPosition.Z - 468)
const SIDES = 20
-- Gentle at the foot and steep at the lip, the way ash piles up.
const RINGS: { Ring } = {
	{ Reach = 174, Height = 0 },
	{ Reach = 140, Height = 36 },
	{ Reach = 112, Height = 86 },
	{ Reach = 87, Height = 146 },
	{ Reach = 67, Height = 208 },
	{ Reach = 53, Height = 262 },
}
const LIP = RINGS[#RINGS]
const THROAT: Ring = { Reach = 33, Height = 228 }

const ROCK = {
	Color3.fromRGB(74, 66, 68),
	Color3.fromRGB(88, 76, 76),
	Color3.fromRGB(62, 56, 60),
}
const SCORCHED = { Color3.fromRGB(116, 62, 48), Color3.fromRGB(98, 54, 46) }
const MAGMA = Color3.fromRGB(255, 104, 28)
const MAGMA_HOT = Color3.fromRGB(255, 188, 72)
const SMOKE_DARK = Color3.fromRGB(112, 98, 98)
const SMOKE_THIN = Color3.fromRGB(150, 134, 130)
const SMOKE_LIT = Color3.fromRGB(196, 96, 58)
const SMOKE = "rbxasset://textures/particles/smoke_main.dds"
const FIRE = "rbxasset://textures/particles/fire_main.dds"

-- Lava that runs down the cone. A quarter turn faces the road, and a reach of 1
-- goes all the way to the foot. The two that do so beside the road feed the
-- rivers there.
const FLOWS: { { Turn: number, Reach: number, Width: number } } = {
	{ Turn = 0.03, Reach = 1, Width = 7 },
	{ Turn = 0.09, Reach = 0.55, Width = 4 },
	{ Turn = 0.135, Reach = 0.8, Width = 5 },
	{ Turn = 0.19, Reach = 1, Width = 8 },
	{ Turn = 0.232, Reach = 0.5, Width = 5 },
	{ Turn = 0.268, Reach = 0.72, Width = 4 },
	{ Turn = 0.31, Reach = 1, Width = 8 },
	{ Turn = 0.36, Reach = 0.62, Width = 5 },
	{ Turn = 0.415, Reach = 0.9, Width = 5 },
	{ Turn = 0.47, Reach = 1, Width = 7 },
	{ Turn = 0.62, Reach = 0.7, Width = 6 },
	{ Turn = 0.82, Reach = 0.7, Width = 6 },
}
-- From the bottom of the hill the volcano is about 950 studs away, and weaker
-- graphics settings stop drawing at about 500. So from there players also see a
-- small copy, held closer to the camera at just the size and place that make it
-- line up with the real one.
const COPY_SCALE = 0.46
const COPY_FROM = 720
const COPY_FLOOR = RINGS[2].Height - 6 -- lower parts would cover the road
const COPY_STEP = 0.15 -- studs the camera moves before the copy follows
const FLOW_STEPS = 14
const BOMBS = 16
const BOMB_GRAVITY = 46
const BOMB_SECONDS = 9
const REST_SECONDS = NumberRange.new(9, 15)

-- Between eruptions, small rocks drift down on the burnt land around the camera.
const RAIN_GAP = NumberRange.new(0.7, 1.5) -- seconds
const RAIN_SECONDS = NumberRange.new(2.4, 3.2)
const RAIN_SIZE = NumberRange.new(1.4, 2.8)
const RAIN_HEIGHT = 150
const RAIN_DRIFT = 90 -- studs a rock comes from the volcano's side
const RAIN_AHEAD = NumberRange.new(50, 230) -- studs up the hill from the camera
-- Studs off the edge of the road, so nobody takes one for something to dodge.
const RAIN_OFF_ROAD = NumberRange.new(16, 90)

--[[
	The mountain behind the finish line, and its eruptions. They are a show:
	nothing that flies out of it can hurt anybody.
]]
local Module = {}

Module.Center = CENTER
Module.Reach = RINGS[1].Reach

local isCopyShown = false

local function getEye(): Vector3
	local camera = workspace.CurrentCamera
	return if camera then camera.CFrame.Position else Vector3.zero
end

-- Where something out at the volcano goes to look the same beside the copy.
local function pullCloser(position: Vector3, eye: Vector3): Vector3
	return if isCopyShown then eye + (position - eye) * COPY_SCALE else position
end

local function buildCone(cone: Folder, random: Random)
	local rings: { { Vector3 } } = {}
	-- Ridges run from the lip to the foot, so each side keeps its bulge.
	local bulges: { number } = {}
	for side = 1, SIDES do
		bulges[side] = if side % 2 == 0 then 1.06 else 0.94
	end
	local function addRing(ring: Ring, looseness: number)
		local spots: { Vector3 } = {}
		for side = 1, SIDES do
			local angle = side / SIDES * math.pi * 2
			local reach = ring.Reach * bulges[side] * (1 + random:NextNumber(-looseness, looseness))
			local rise = ring.Height + random:NextNumber(-5, 5) * (if ring == LIP then 1.6 else 1)
			spots[side] = CENTER
				+ Vector3.new(math.cos(angle) * reach, rise, math.sin(angle) * reach)
		end
		table.insert(rings, spots)
	end
	for _, ring in RINGS do
		addRing(ring, 0.04)
	end
	addRing(THROAT, 0.02)

	for index = 2, #rings do
		local isThroat = index == #rings
		local isTop = index >= #rings - 1
		for side = 1, SIDES do
			local after = side % SIDES + 1
			local colors = if isTop then SCORCHED else ROCK
			local paint: Landforms.Paint = {
				Color = if isThroat then MAGMA else colors[random:NextInteger(1, #colors)],
				Material = if isThroat then Enum.Material.CrackedLava else Enum.Material.Slate,
			}
			local low, high = rings[index - 1], rings[index]
			Landforms.addTriangle(cone, low[side], low[after], high[side], paint)
			Landforms.addTriangle(cone, low[after], high[after], high[side], paint)
		end
	end
	local pool = Shapes.column(
		"LavaPool",
		THROAT.Reach * 2.1,
		2,
		CFrame.new(CENTER + Vector3.yAxis * (THROAT.Height + 4)),
		MAGMA_HOT,
		{ Material = Enum.Material.Neon }
	)
	pool.CastShadow = false
	pool.Parent = cone
end

local function addStrip(cone: Folder, from: Vector3, to: Vector3, width: number, color: Color3)
	local strip = Shapes.block(
		"Lava",
		Vector3.new(width, 1.6, (to - from).Magnitude + width * 0.4),
		CFrame.lookAt((from + to) / 2, to),
		color,
		{ Material = Enum.Material.Neon }
	)
	strip.CastShadow = false
	strip.Parent = cone
end

-- Lava that spills over the lip and hugs the rock on its way down.
local function addFlows(group: Group, cone: Folder, random: Random)
	for index, flow in FLOWS do
		local angle = flow.Turn * math.pi * 2
		local last: Vector3? = nil
		for step = 0, math.round(FLOW_STEPS * flow.Reach) do
			local share = step / FLOW_STEPS
			local reach = LIP.Reach + (RINGS[1].Reach - LIP.Reach) * share + 1
			local sway = angle + math.sin(share * 9 + index) * 0.09
			local x = CENTER.X + math.cos(sway) * reach
			local z = CENTER.Z + math.sin(sway) * reach
			local ground = Landforms.findGround(group, x, z)
			if not ground then
				last = nil
				continue
			end
			local spot = Vector3.new(x, ground + 0.3, z)
			if last then
				local width = flow.Width * (0.8 + share * 0.7) + random:NextNumber(-1, 1)
				addStrip(cone, last, spot, width + 3, MAGMA)
				addStrip(
					cone,
					last + Vector3.yAxis * 0.5,
					spot + Vector3.yAxis * 0.5,
					width * 0.45,
					MAGMA_HOT
				)
			end
			last = spot
		end
	end
end

local function createEmitter(parent: Instance, texture: string): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = texture
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.RotSpeed = NumberRange.new(-12, 12)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.Parent = parent
	return emitter
end

local function addPlume(group: Group, scale: number): (Part, ParticleEmitter, ParticleEmitter)
	local vent = Shapes.block(
		"Vent",
		Vector3.new(38 * scale, 1, 38 * scale),
		CFrame.new(CENTER + Vector3.yAxis * (THROAT.Height + 14)),
		MAGMA,
		{ Transparency = 1 }
	)
	vent.Parent = group.Folder

	local smoke = createEmitter(vent, SMOKE)
	smoke.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, SMOKE_LIT),
		ColorSequenceKeypoint.new(0.22, SMOKE_DARK),
		ColorSequenceKeypoint.new(1, SMOKE_THIN),
	})
	smoke.Size = NumberSequence.new(44 * scale, 150 * scale)
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(0.12, 0.2),
		NumberSequenceKeypoint.new(0.7, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Lifetime = NumberRange.new(9, 12)
	smoke.Speed = NumberRange.new(24 * scale, 36 * scale)
	smoke.SpreadAngle = Vector2.new(9, 9)
	smoke.Acceleration = Vector3.new(4, 0.6, 1) * scale
	smoke.LightInfluence = 0.25
	smoke.Rate = 9

	local fountain = createEmitter(vent, FIRE)
	fountain.Color = ColorSequence.new(MAGMA_HOT, MAGMA)
	fountain.Size = NumberSequence.new(24 * scale, 5 * scale)
	fountain.Transparency = NumberSequence.new(0.1, 1)
	fountain.Lifetime = NumberRange.new(1.6, 2.8)
	fountain.Speed = NumberRange.new(44 * scale, 88 * scale)
	fountain.SpreadAngle = Vector2.new(20, 20)
	fountain.Acceleration = Vector3.yAxis * -42 * scale
	fountain.LightEmission = 0.9
	fountain.LightInfluence = 0
	fountain.Rate = 26

	local light = Instance.new("PointLight")
	light.Color = MAGMA
	light.Range = 60
	light.Brightness = 3
	light.Parent = vent
	return vent, smoke, fountain
end

-- One glowing chunk that flies out, tumbles, and drops behind the ridge.
local function throwBomb(group: Group, random: Random)
	local size = random:NextNumber(4, 10)
	local heading = random:NextNumber(0, math.pi * 2)
	local speed = random:NextNumber(12, 34)
	local velocity = Vector3.new(
		math.cos(heading) * speed,
		random:NextNumber(70, 112),
		math.sin(heading) * speed
	)
	-- Never toward the road, where it would look like something to dodge.
	if velocity.Z > 0 then
		velocity = Vector3.new(velocity.X * 1.5, velocity.Y, velocity.Z * 0.25)
	end
	local spin = random:NextNumber(1, 3)
	local start = CENTER + Vector3.yAxis * (THROAT.Height + 12)
	ActorClientService:Add(
		group.Folder,
		{
			{
				Size = Vector3.new(size, size * 0.8, size),
				Offset = CFrame.identity,
				Color = MAGMA,
				Shape = "Block",
				Material = Enum.Material.CrackedLava,
			},
			{
				Size = Vector3.one * size * 0.62,
				Offset = CFrame.Angles(0.6, 0.6, 0) * CFrame.new(0, size * 0.2, 0),
				Color = MAGMA_HOT,
				Shape = "Block",
				Material = Enum.Material.Neon,
			},
		},
		0,
		function(seconds)
			if seconds > BOMB_SECONDS then
				return nil
			end
			local fall = Vector3.yAxis * (-0.5 * BOMB_GRAVITY * seconds ^ 2)
			return CFrame.new(pullCloser(start + velocity * seconds + fall, getEye()))
				* CFrame.Angles(seconds * spin, seconds * spin * 0.7, 0)
		end
	)
end

-- One small rock that falls beside the road with a glowing tail.
local function dropEmber(group: Group, random: Random)
	local eye = HillLayout.toHill(getEye())
	local side = if random:NextNumber() < 0.5 then -1 else 1
	local off = HillLayout.getRampWidth() / 2
		+ random:NextNumber(RAIN_OFF_ROAD.Min, RAIN_OFF_ROAD.Max)
	local ahead = eye.Z + random:NextNumber(RAIN_AHEAD.Min, RAIN_AHEAD.Max)
	if ahead < 0 or ahead > HillLayout.RampLength then
		return
	end
	local spot = HillLayout.toWorld(side * off, 0, ahead)
	local hit = workspace:Raycast(spot + Vector3.yAxis * RAIN_HEIGHT, Vector3.yAxis * -300)
	if not hit then
		return
	end
	local landing = hit.Position
	local start = landing + Vector3.new(0, RAIN_HEIGHT, -RAIN_DRIFT)
	local size = random:NextNumber(RAIN_SIZE.Min, RAIN_SIZE.Max)
	local fallSeconds = random:NextNumber(RAIN_SECONDS.Min, RAIN_SECONDS.Max)
	local hasLanded = false
	local function getSpot(share: number): Vector3
		return Vector3.new(
			start.X,
			start.Y + (landing.Y - start.Y) * share * share,
			start.Z + (landing.Z - start.Z) * share
		)
	end
	ActorClientService:Add(
		group.Folder,
		{
			{
				Size = Vector3.new(size, size, size * 1.2),
				Offset = CFrame.identity,
				Color = MAGMA,
				Shape = "Block",
				Material = Enum.Material.Neon,
			},
			{
				Size = Vector3.new(size * 0.4, size * 0.4, size * 4),
				Offset = CFrame.new(0, 0, size * 2.4),
				Color = MAGMA_HOT,
				Shape = "Block",
				Material = Enum.Material.Neon,
			},
		},
		0,
		function(seconds)
			local share = seconds / fallSeconds
			if share >= 1 then
				if not hasLanded then
					hasLanded = true
					BurstClientService:Pop(landing, { MAGMA, SMOKE_DARK, SMOKE_DARK }, 5, size * 2)
				end
				return nil
			end
			return CFrame.lookAt(getSpot(share), getSpot(share + 0.02))
		end
	)
end

local function rainForeverAsync(group: Group)
	local random = Random.new()
	while SceneryClientService:IsOpen(group) do
		local distance = (CENTER - getEye()).Magnitude
		if distance < 2000 and not GuiService.ReducedMotionEnabled then
			dropEmber(group, random)
		end
		task.wait(random:NextNumber(RAIN_GAP.Min, RAIN_GAP.Max))
	end
end

-- Copies the upper cone and the finish arch in front of it, and keeps the copy
-- lined up with them as the camera moves.
local function addCopy(group: Group, cone: Folder, vent: Part, emitters: { ParticleEmitter })
	local originals: { BasePart } = {}
	for _, part in cone:GetChildren() do
		if part:IsA("BasePart") and part.Position.Y > CENTER.Y + COPY_FLOOR then
			table.insert(originals, part)
		end
	end
	local hill = workspace:FindFirstChild("Hill")
	for _, part in if hill then hill:GetDescendants() else {} do
		local isFinish = string.sub(part.Name, 1, 6) == "Finish" or part.Name == "Trim"
		if
			isFinish
			and part:IsA("BasePart")
			and math.abs(part.Position.Z - HillLayout.CrestPosition.Z) < 7
			and part.Position.Y > HillLayout.CrestPosition.Y
		then
			table.insert(originals, part)
		end
	end

	local folder = Instance.new("Folder")
	folder.Name = "FarVolcano"
	local parts: { BasePart } = {}
	local spots: { CFrame } = {}
	for index, original in originals do
		local copy = original:Clone()
		copy.Size = original.Size * COPY_SCALE
		copy.CastShadow = false
		copy.CanCollide = false
		copy.CanQuery = false
		copy.CanTouch = false
		copy.Parent = folder
		parts[index] = copy
		spots[index] = original.CFrame
	end
	table.insert(parts, vent)
	table.insert(spots, vent.CFrame)

	local lastEye = Vector3.one * math.huge
	local connection: RBXScriptConnection? = nil
	connection = RunService.PreRender:Connect(function()
		if connection and not SceneryClientService:IsOpen(group) then
			connection:Disconnect()
			folder:Destroy()
			return
		end
		local eye = getEye()
		-- Off at the hub there is no volcano to see.
		local distance = (CENTER - eye).Magnitude
		isCopyShown = distance > COPY_FROM and distance < 2000
		if (folder.Parent ~= nil) ~= isCopyShown then
			folder.Parent = if isCopyShown then group.Folder else nil
			for _, emitter in emitters do
				emitter.Enabled = isCopyShown
			end
		end
		if not isCopyShown or (eye - lastEye).Magnitude < COPY_STEP then
			return
		end
		lastEye = eye
		local cframes: { CFrame } = table.create(#spots)
		for index, spot in spots do
			cframes[index] = spot.Rotation + pullCloser(spot.Position, eye)
		end
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end)
end

local function eruptForeverAsync(group: Group, vent: Part, plumes: { ParticleEmitter })
	local random = Random.new()
	while SceneryClientService:IsOpen(group) do
		for _, plume in plumes do
			-- Smoke is slow and wide, so a little of it goes a long way.
			if plume.Enabled then
				plume:Emit(if plume.Texture == SMOKE then 5 else 70)
			end
		end
		playSound("Eruption", vent)
		for bomb = 1, BOMBS do
			throwBomb(group, random)
			if bomb % 4 == 0 then
				task.wait(0.18)
			end
		end
		task.wait(random:NextNumber(REST_SECONDS.Min, REST_SECONDS.Max))
	end
end

--[[
	Raises the volcano and sets it off, again and again until the group is gone.
]]
function Module.build(group: Group)
	local random = Random.new(5)
	local cone = Instance.new("Folder")
	cone.Name = "Cone"
	cone.Parent = group.Folder
	buildCone(cone, random)
	addFlows(group, cone, random)
	local vent, smoke, fountain = addPlume(group, 1)
	local farVent, farSmoke, farFountain = addPlume(group, COPY_SCALE)
	addCopy(group, cone, farVent, { farSmoke, farFountain })
	task.spawn(eruptForeverAsync, group, vent, { smoke, fountain, farSmoke, farFountain })
	task.spawn(rainForeverAsync, group)
end

return Module
