--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")
const UserInputService = game:GetService("UserInputService")

const RunnerClientService = require("./RunnerClientService")
const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

const PULL_SPEED = 64
const LONGEST_PULL_SECONDS = 1.3
const ARRIVE_DISTANCE = 2
const CATCH_SECONDS = 0.12 -- from the shot until the rope goes tight
-- Held up by something on the way, so the pull ends there.
const STUCK_SECONDS = 0.25
const STUCK_SPEED = 12
const ROPE_WIDTH = 0.35

const RANGE = 58
-- Thin things like lamp posts count as hit this far to the side.
const AIM_FORGIVENESS = 0.6
const FAINTEST = 0.5 -- light beams, smoke, and invisible walls are no target
-- Looks this often between where a ray enters a thing's box and where it leaves.
const SHAPE_STEPS = 24

-- A miss flies out, finds nothing, and snaps back into the gun.
const MISS_SECONDS = 0.2
const RETRACT_SECONDS = 0.32
const SLACK = 1.6 -- studs the rope sags on its way back
const FLATTEST = 0.3 -- paint on the ground, which the ground itself stands in for

const ROPE_COLOR = Color3.fromRGB(196, 168, 116)
const PLUNGER_COLOR = Color3.fromRGB(226, 72, 62)
const RIM_COLOR = Color3.fromRGB(150, 38, 44)
const STICK_COLOR = Color3.fromRGB(196, 142, 90)
-- From the stick to the rim, each wider than the last.
const CUP_RINGS: { { Width: number, Length: number, At: number, IsRim: boolean? } } = {
	{ Width = 0.8, Length = 0.3, At = 0.55 },
	{ Width = 1.35, Length = 0.3, At = 0.3 },
	{ Width = 1.75, Length = 0.3, At = 0.05 },
	{ Width = 2, Length = 0.22, At = -0.15, IsRim = true },
}

type Rope = {
	Character: Model,
	Point: Vector3,
	Landing: Vector3?, -- nil for a miss
	Line: Part,
	Cup: Model,
	StartedAt: number,
	ReturnsAt: number?, -- since when the plunger is on its way back
	MovedAt: number,
	IsMine: boolean,
}

local Module = {}

local ropes: { Rope } = {}
local latchedHandlers: { (position: Vector3) -> () } = {}
local retractedHandlers: { (position: Vector3) -> () } = {}

type Form = "Box" | "Ball" | "Column" | "Cone" | "Wedge"

local function getForm(part: BasePart): Form
	local mesh = part:FindFirstChildOfClass("SpecialMesh")
	if mesh then
		if mesh.MeshType == Enum.MeshType.Sphere then
			return "Ball"
		end
		return if mesh.MeshType == Enum.MeshType.FileMesh then "Cone" else "Box"
	elseif part:IsA("WedgePart") then
		return "Wedge"
	elseif part:IsA("Part") and part.Shape == Enum.PartType.Ball then
		return "Ball"
	elseif part:IsA("Part") and part.Shape == Enum.PartType.Cylinder then
		return "Column"
	end
	return "Box"
end

-- Whether a spot in a box is inside the shape that fills it. The box goes from -1 to 1.
local function isInForm(form: Form, spot: Vector3): boolean
	if form == "Ball" then
		return spot.Magnitude <= 1
	elseif form == "Column" then
		return Vector2.new(spot.Y, spot.Z).Magnitude <= 1
	elseif form == "Cone" then
		return Vector2.new(spot.X, spot.Z).Magnitude <= (1 - spot.Y) / 2
	elseif form == "Wedge" then
		return spot.Y <= spot.Z
	end
	return true
end

-- Returns how far along a ray a part is hit, or nil for a miss.
local function getPartDistance(origin: Vector3, direction: Vector3, box: BasePart): number?
	local half = box.Size / 2 + Vector3.one * AIM_FORGIVENESS
	local from = box.CFrame:PointToObjectSpace(origin)
	local along = box.CFrame:VectorToObjectSpace(direction)
	local enter = 0
	local leave = math.huge
	for _, axis in { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis } do
		local place = from:Dot(axis)
		local slope = along:Dot(axis)
		local reach = half:Dot(axis)
		if math.abs(slope) < 0.0001 then
			if math.abs(place) > reach then
				return nil
			end
			continue
		end
		local first = (-reach - place) / slope
		local second = (reach - place) / slope
		enter = math.max(enter, math.min(first, second))
		leave = math.min(leave, math.max(first, second))
	end
	-- Starting inside something big is no hit.
	if enter <= 0 or enter > leave then
		return nil
	end
	local form = getForm(box)
	if form == "Box" then
		return enter
	end
	for step = 0, SHAPE_STEPS do
		local distance = enter + (leave - enter) * step / SHAPE_STEPS
		if isInForm(form :: Form, (from + along * distance) / half) then
			return distance
		end
	end
	return nil
end

-- Whatever stands near the runner. Most of it can't be found with a raycast.
local function getTargets(center: Vector3): { BasePart }
	local targets: { BasePart } = {}
	for _, name in { "Hill", "MapScenery" } do
		local folder = workspace:FindFirstChild(name)
		if not folder then
			continue
		end
		for _, part in folder:GetDescendants() do
			if
				part:IsA("BasePart")
				and part.Transparency < FAINTEST
				and (part.Position - center).Magnitude - part.Size.Magnitude / 2 < RANGE
				and math.min(part.Size.X, part.Size.Y, part.Size.Z) > FLATTEST
			then
				table.insert(targets, part)
			end
		end
	end
	return targets
end

local function getNearestHit(
	origin: Vector3,
	direction: Vector3,
	targets: { BasePart },
	from: number
): number?
	local nearest: number? = nil
	for _, target in targets do
		local distance = getPartDistance(origin, direction, target)
		if distance and distance > from and (not nearest or distance < nearest) then
			nearest = distance
		end
	end
	return nearest
end

local function getAimRay(camera: Camera): Ray
	local point = camera.ViewportSize / 2
	if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		point = UserInputService:GetMouseLocation()
	end
	return camera:ViewportPointToRay(point.X, point.Y)
end

--[[
	Returns the spot a plunger flies to when a runner aims along a ray, and whether
	there is a wall, floor, or thing there for it to stick to.
]]
function Module:FindPoint(position: Vector3, aim: Ray): (Vector3, boolean)
	local origin = position + Vector3.yAxis * 2
	local targets = getTargets(position)
	-- The camera is behind the runner, and what is between them doesn't count.
	local start = math.max((position - aim.Origin):Dot(aim.Direction), 0) + 1
	local seen = getNearestHit(aim.Origin, aim.Direction, targets, start)
	local aimedAt = aim.Origin + aim.Direction * (seen or start + RANGE)
	local offset = aimedAt - origin
	if offset.Magnitude < 1 then
		return aimedAt, false
	end
	local distance = getNearestHit(origin, offset.Unit, targets, 0)
	return origin + offset.Unit * math.min(distance or RANGE, RANGE),
		distance ~= nil and distance <= RANGE
end

local function shoot()
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local camera = workspace.CurrentCamera
	if root and root:IsA("BasePart") and camera then
		ReplicatedStorage.Remotes.GrappleShot:FireServer(
			Module:FindPoint(root.Position, getAimRay(camera))
		)
	end
end

-- The plunger in the gun is the one that flies.
local function setLoaded(character: Model, isLoaded: boolean)
	local gun = character:FindFirstChild("PlungerBlaster")
	if not gun then
		return
	end
	for _, part in gun:GetChildren() do
		if part.Name == "Plunger" and part:IsA("BasePart") then
			part.LocalTransparencyModifier = if isLoaded then 0 else 1
		end
	end
end

local function finish(rope: Rope)
	local index = table.find(ropes, rope)
	if index then
		table.remove(ropes, index)
	end
	rope.Line:Destroy()
	rope.Cup:Destroy()
	setLoaded(rope.Character, true)
end

local function retract(rope: Rope)
	rope.ReturnsAt = rope.ReturnsAt or os.clock()
end

local function getRoot(rope: Rope): BasePart?
	return rope.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Lets go with no speed left, so nobody sails on over a wall or onto a roof.
local function letGo(rope: Rope, root: BasePart)
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	local humanoid = rope.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:ChangeState(Enum.HumanoidStateType.Running)
	end
	retract(rope)
end

local function pull(rope: Rope, root: BasePart, landing: Vector3, deltaTime: number)
	local now = os.clock()
	local seconds = now - rope.StartedAt
	if seconds < CATCH_SECONDS then
		rope.MovedAt = now
		return
	end
	if root.AssemblyLinearVelocity.Magnitude > STUCK_SPEED then
		rope.MovedAt = now
	end
	local offset = landing - root.Position
	if
		offset.Magnitude < ARRIVE_DISTANCE
		or seconds > LONGEST_PULL_SECONDS
		or now - rope.MovedAt > STUCK_SECONDS
	then
		letGo(rope, root)
		return
	end
	-- Never farther in one frame than there is left to go.
	local speed = math.min(PULL_SPEED, offset.Magnitude / deltaTime)
	root.AssemblyLinearVelocity = offset.Unit * speed
end

local function onPreSimulation(deltaTime: number)
	for _, rope in table.clone(ropes) do
		local root = getRoot(rope)
		if not root then
			finish(rope)
			continue
		elseif rope.ReturnsAt then
			continue
		end
		local seconds = os.clock() - rope.StartedAt
		local landing = rope.Landing
		if not landing then
			if seconds > MISS_SECONDS then
				retract(rope)
			end
		elseif rope.IsMine and not root.Anchored then
			pull(rope, root, landing, deltaTime)
		elseif
			root.Anchored
			or seconds > LONGEST_PULL_SECONDS
			or (landing - root.Position).Magnitude < ARRIVE_DISTANCE + 1
		then
			retract(rope)
		end
	end
end

-- Returns how much of the way out the plunger is, from 0 in the gun to 1.
local function getReach(rope: Rope): number
	local now = os.clock()
	if rope.ReturnsAt then
		-- Slow to let go and then faster and faster, like a tape measure.
		local share = math.clamp((now - rope.ReturnsAt) / RETRACT_SECONDS, 0, 1)
		return 1 - share * share
	end
	local seconds = if rope.Landing then CATCH_SECONDS else MISS_SECONDS
	return math.clamp((now - rope.StartedAt) / seconds, 0, 1)
end

local function drawRopes()
	for _, rope in table.clone(ropes) do
		local root = getRoot(rope)
		if not root then
			continue
		end
		local from = (root.CFrame * CFrame.new(1.35, 2.2, -2)).Position
		local reach = getReach(rope)
		if rope.ReturnsAt and reach <= 0 then
			finish(rope)
			for _, handler in retractedHandlers do
				handler(from)
			end
			continue
		end
		local tip = from:Lerp(rope.Point, reach)
		if rope.ReturnsAt then
			local wobble = math.sin(os.clock() * 34) * SLACK * reach * (1 - reach) * 4
			tip += root.CFrame.RightVector * wobble * 0.5 + Vector3.yAxis * wobble
		end
		local offset = tip - from
		if offset.Magnitude > 0.1 then
			local aim = CFrame.lookAlong(from + offset / 2, offset)
			rope.Line.Size = Vector3.new(ROPE_WIDTH, ROPE_WIDTH, offset.Magnitude)
			rope.Line.CFrame = aim
			rope.Cup:PivotTo(aim.Rotation + tip)
		end
	end
end

local function buildCup(): Model
	local model = Instance.new("Model")
	local root = Shapes.block("Root", Vector3.one * 0.1, CFrame.identity, PLUNGER_COLOR, {
		Transparency = 1,
	})
	root.Parent = model
	model.PrimaryPart = root
	const forward = CFrame.Angles(math.rad(90), 0, 0)
	local stick = Shapes.column("Stick", 0.42, 2.4, CFrame.new(0, 0, 1.7) * forward, STICK_COLOR)
	stick.Material = Enum.Material.Wood
	stick.Parent = model
	for _, ring in CUP_RINGS do
		local part = Shapes.column(
			"Cup",
			ring.Width,
			ring.Length,
			CFrame.new(0, 0, ring.At) * forward,
			if ring.IsRim then RIM_COLOR else PLUNGER_COLOR
		)
		part.Parent = model
	end
	return model
end

local function onGrapple(character: Model?, point: Vector3, landing: Vector3?)
	if not character then
		return
	end
	for _, rope in table.clone(ropes) do
		if rope.Character == character then
			finish(rope)
		end
	end
	local line = Shapes.block("Rope", Vector3.one, CFrame.identity, ROPE_COLOR)
	line.Material = Enum.Material.Fabric
	local cup = buildCup()
	local rope: Rope = {
		Character = character,
		Point = point,
		Landing = landing,
		Line = line,
		Cup = cup,
		StartedAt = os.clock(),
		ReturnsAt = nil,
		MovedAt = os.clock(),
		IsMine = character == Players.LocalPlayer.Character,
	}
	table.insert(ropes, rope)
	setLoaded(character, false)
	drawRopes()
	line.Parent = workspace
	cup.Parent = workspace
	if landing then
		for _, handler in latchedHandlers do
			handler(point)
		end
	end
end

--[[
	Calls a handler each time a plunger snaps back into its gun, for sounds.
]]
function Module:OnRetracted(handler: (position: Vector3) -> ())
	table.insert(retractedHandlers, handler)
end

--[[
	Calls a handler with the spot each plunger sticks to, for sounds.
]]
function Module:OnLatched(handler: (position: Vector3) -> ())
	table.insert(latchedHandlers, handler)
end

function Module:Init()
	RunnerClientService:OnHold("Grapple", function(isHeld)
		if isHeld then
			shoot()
		end
	end)
	ReplicatedStorage.Remotes.RunnerGrapple.OnClientEvent:Connect(onGrapple)
	RunService.PreSimulation:Connect(onPreSimulation)
	RunService.PreRender:Connect(drawRopes)
end

return Module
