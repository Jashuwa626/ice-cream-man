--!strict

const Players = game:GetService("Players")
const RunService = game:GetService("RunService")

const HillLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/HillSystem/SystemPackage/HillLayout"
)
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")
const playLocalSound = require("@game/ServerScriptService/Modules/Utilities/playLocalSound")

type Loot = {
	Part: BasePart,
	Ray: BasePart?, -- over the rare ones once they lie still
	Position: Vector3,
	Velocity: Vector3,
	Turn: CFrame,
	Spin: Vector3,
	Lift: number, -- of its middle over the floor
	Bounces: number,
	IsResting: boolean,
	IsPulled: boolean, -- on its way into a runner's pocket
	LeavesAt: number,
}

const GRAVITY = 95
const BOUNCE = 0.42
const SLIDE = 0.55 -- of its speed along the floor that each bounce leaves
const MOST_BOUNCES = 3
const MOST_LOOT = 180
const GEM_EVERY = 11
const STAY_SECONDS = 11
const FADE_SECONDS = 0.5
const PULL_REACH = 15
const PULL_SPEED = 75
const TAKE_REACH = 2.5
const RING_GAP = 0.06
const DROWNED = -30 -- under the floor, down in the moat
const EDGE = 3
const GOLD = Color3.fromRGB(255, 200, 50)
const DEEP_GOLD = Color3.fromRGB(240, 164, 34)

local Module = {}

local loot: { Loot } = {}
local random = Random.new()
local connection: RBXScriptConnection? = nil
local rangAt = 0

local function destroy(piece: Loot)
	piece.Part:Destroy()
	if piece.Ray then
		piece.Ray:Destroy()
	end
end

local function isOverFloor(position: Vector3): boolean
	local offset = position - HillLayout.CrestPosition
	return math.abs(offset.X) < HillLayout.SummitWidth / 2 - EDGE
		and offset.Z < 0
		and offset.Z > EDGE - HillLayout.SummitDepth
end

local function getRoot(): BasePart?
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character and character:GetAttribute("IsRunner") and root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function rest(piece: Loot)
	piece.IsResting = true
	piece.LeavesAt = os.clock() + STAY_SECONDS * random:NextNumber(0.75, 1)
	if piece.Part.Name == "Gem" then
		local ray = Shapes.column(
			"LootRay",
			0.7,
			16,
			CFrame.new(piece.Position + Vector3.yAxis * 8),
			piece.Part.Color,
			{ Material = Enum.Material.Neon, Transparency = 0.55 }
		)
		ray.CastShadow = false
		ray.Parent = workspace
		piece.Ray = ray
	end
end

local function fly(piece: Loot, deltaTime: number)
	piece.Velocity -= Vector3.yAxis * GRAVITY * deltaTime
	piece.Position += piece.Velocity * deltaTime
	piece.Turn *= CFrame.Angles(
		piece.Spin.X * deltaTime,
		piece.Spin.Y * deltaTime,
		piece.Spin.Z * deltaTime
	)
	local floor = HillLayout.CrestPosition.Y + piece.Lift
	if piece.Position.Y > floor or piece.Velocity.Y > 0 or not isOverFloor(piece.Position) then
		return
	end
	piece.Position = Vector3.new(piece.Position.X, floor, piece.Position.Z)
	piece.Bounces += 1
	if piece.Bounces > MOST_BOUNCES then
		rest(piece)
		return
	end
	piece.Velocity =
		Vector3.new(piece.Velocity.X * SLIDE, -piece.Velocity.Y * BOUNCE, piece.Velocity.Z * SLIDE)
	piece.Spin *= SLIDE
end

local function pull(piece: Loot, root: BasePart, deltaTime: number): boolean
	local offset = root.Position - piece.Position
	if offset.Magnitude < TAKE_REACH then
		if os.clock() - rangAt > RING_GAP then
			rangAt = os.clock()
			playLocalSound("Pickup")
		end
		return false
	end
	piece.Position += offset.Unit * math.min(PULL_SPEED * deltaTime, offset.Magnitude)
	return true
end

-- Whether a piece is still there after a frame.
local function step(piece: Loot, root: BasePart?, deltaTime: number): boolean
	if root and piece.Bounces > 0 and (root.Position - piece.Position).Magnitude < PULL_REACH then
		piece.IsPulled = true
		if piece.Ray then
			piece.Ray:Destroy()
			piece.Ray = nil
		end
	end
	if piece.IsPulled and root then
		return pull(piece, root, deltaTime)
	elseif not piece.IsResting then
		fly(piece, deltaTime)
		return piece.Position.Y > HillLayout.CrestPosition.Y + DROWNED
	end
	local left = piece.LeavesAt - os.clock()
	if left < FADE_SECONDS then
		piece.Part.Transparency = 1 - math.max(left, 0) / FADE_SECONDS
	end
	return left > 0
end

local function getTurn(piece: Loot): CFrame
	if not piece.IsResting or piece.IsPulled then
		return piece.Turn
	elseif piece.Part.Name == "Gem" then
		return CFrame.Angles(math.rad(45), os.clock() * 2, math.rad(35))
	end
	-- A coin lies flat, and a cylinder lies along its X axis.
	return CFrame.Angles(0, 0, math.rad(90))
end

local function update(deltaTime: number)
	local root = getRoot()
	local parts: { BasePart } = {}
	local cframes: { CFrame } = {}
	for index = #loot, 1, -1 do
		local piece = loot[index]
		if step(piece, root, math.min(deltaTime, 0.05)) then
			table.insert(parts, piece.Part)
			table.insert(cframes, CFrame.new(piece.Position) * getTurn(piece))
		else
			destroy(piece)
			table.remove(loot, index)
		end
	end
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	if #loot == 0 and connection then
		connection:Disconnect()
		connection = nil
	end
end

local function add(position: Vector3, velocity: Vector3, index: number, colors: { Color3 })
	local isGem = index % GEM_EVERY == 0
	local size = random:NextNumber(1.7, 2.5)
	local part = if isGem
		then Shapes.block(
			"Gem",
			Vector3.one * 1.3,
			CFrame.new(position),
			colors[index // GEM_EVERY % #colors + 1],
			{ Material = Enum.Material.Neon }
		)
		else Shapes.block(
			"LootCoin",
			Vector3.new(0.4, size, size),
			CFrame.new(position),
			if index % 3 == 0 then DEEP_GOLD else GOLD
		)
	if not isGem then
		part.Shape = Enum.PartType.Cylinder
		part.Reflectance = 0.15
	end
	part.CastShadow = false
	part.Parent = workspace
	table.insert(loot, {
		Part = part :: BasePart,
		Position = position,
		Velocity = velocity,
		Turn = CFrame.Angles(random:NextNumber(0, 6), random:NextNumber(0, 6), 0),
		Spin = random:NextUnitVector() * random:NextNumber(8, 20),
		Lift = if isGem then 1.4 else 0.25,
		Bounces = 0,
		IsResting = false,
		IsPulled = false,
		LeavesAt = math.huge,
	})
	if not connection then
		connection = RunService.PreRender:Connect(update)
	end
end

--[[
	Bursts coins and a few gems out of a spot, toward the middle of the arena. They
	bounce over the floor, and fly to the local runner when it comes near. They are for
	show: what they are worth is paid by the server.
]]
function Module:Burst(position: Vector3, count: number, colors: { Color3 })
	for index = 1, math.min(count, MOST_LOOT - #loot) do
		local velocity = Vector3.new(
			random:NextNumber(-58, 58),
			random:NextNumber(38, 92),
			random:NextNumber(12, 74)
		)
		add(position + random:NextUnitVector() * 4, velocity, index, colors)
	end
end

--[[
	Rains coins and a few gems on the arena from a height over its floor.
]]
function Module:Rain(height: number, count: number, colors: { Color3 })
	for index = 1, math.min(count, MOST_LOOT - #loot) do
		local spot = HillLayout.GoalPosition
			+ Vector3.new(
				random:NextNumber(-62, 62),
				height * random:NextNumber(0.75, 1.3),
				random:NextNumber(-58, 58)
			)
		add(spot, Vector3.yAxis * -random:NextNumber(10, 40), index, colors)
	end
end

function Module:Clear()
	for _, piece in loot do
		destroy(piece)
	end
	table.clear(loot)
end

return Module
