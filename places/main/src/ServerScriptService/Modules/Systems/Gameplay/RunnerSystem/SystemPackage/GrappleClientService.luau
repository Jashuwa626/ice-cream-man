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
const FAINTEST = 0.9 -- anything more see-through is no target
const FLATTEST = 0.3 -- paint on the ground, which the ground itself stands in for

const ROPE_COLOR = Color3.fromRGB(196, 168, 116)
const PLUNGER_COLOR = Color3.fromRGB(226, 72, 62)

type Rope = {
	Character: Model,
	Point: Vector3,
	Landing: Vector3,
	Line: Part,
	Cup: Part,
	StartedAt: number,
	MovedAt: number,
	IsMine: boolean,
}

local Module = {}

local ropes: { Rope } = {}
local latchedHandlers: { (position: Vector3) -> () } = {}

-- Returns how far along a ray a box is hit, or nil for a miss.
local function getBoxDistance(origin: Vector3, direction: Vector3, box: BasePart): number?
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
	return if enter > 0 and enter <= leave then enter else nil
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
		local distance = getBoxDistance(origin, direction, target)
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
	Returns the spot a plunger sticks to when a runner aims along a ray: the first
	wall, floor, or thing in the way, or as far out as the rope goes.
]]
function Module:FindPoint(position: Vector3, aim: Ray): Vector3
	local origin = position + Vector3.yAxis * 2
	local targets = getTargets(position)
	-- The camera is behind the runner, and what is between them doesn't count.
	local start = math.max((position - aim.Origin):Dot(aim.Direction), 0) + 1
	local seen = getNearestHit(aim.Origin, aim.Direction, targets, start)
	local aimedAt = aim.Origin + aim.Direction * (seen or start + RANGE)
	local offset = aimedAt - origin
	if offset.Magnitude < 1 then
		return aimedAt
	end
	local distance = getNearestHit(origin, offset.Unit, targets, 0)
	return origin + offset.Unit * math.min(distance or RANGE, RANGE)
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

local function finish(rope: Rope)
	local index = table.find(ropes, rope)
	if index then
		table.remove(ropes, index)
	end
	rope.Line:Destroy()
	rope.Cup:Destroy()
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
	finish(rope)
end

local function pull(rope: Rope, root: BasePart, deltaTime: number)
	local now = os.clock()
	local seconds = now - rope.StartedAt
	if seconds < CATCH_SECONDS then
		rope.MovedAt = now
		return
	end
	if root.AssemblyLinearVelocity.Magnitude > STUCK_SPEED then
		rope.MovedAt = now
	end
	local offset = rope.Landing - root.Position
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
		local isOver = not root
			or root.Anchored
			or os.clock() - rope.StartedAt > LONGEST_PULL_SECONDS + 0.2
			or not rope.IsMine
				and (rope.Landing - root.Position).Magnitude < ARRIVE_DISTANCE + 1
		if isOver then
			finish(rope)
		elseif rope.IsMine and root then
			pull(rope, root, deltaTime)
		end
	end
end

local function drawRopes()
	for _, rope in ropes do
		local root = getRoot(rope)
		if not root then
			continue
		end
		local from = (root.CFrame * CFrame.new(1.35, 2.2, -2)).Position
		-- The plunger takes a moment to fly out before the rope goes tight.
		local reach = math.clamp((os.clock() - rope.StartedAt) / CATCH_SECONDS, 0, 1)
		local tip = from:Lerp(rope.Point, reach)
		local offset = tip - from
		if offset.Magnitude > 0.1 then
			local aim = CFrame.lookAlong(from + offset / 2, offset)
			rope.Line.Size = Vector3.new(ROPE_WIDTH, ROPE_WIDTH, offset.Magnitude)
			rope.Line.CFrame = aim
			rope.Cup.CFrame = aim.Rotation + tip
		end
	end
end

local function onGrapple(character: Model?, point: Vector3, landing: Vector3)
	if not character then
		return
	end
	local line = Shapes.block("Rope", Vector3.one, CFrame.identity, ROPE_COLOR)
	local cup = Shapes.block("Cup", Vector3.new(1.8, 1.8, 0.9), CFrame.identity, PLUNGER_COLOR)
	local rope: Rope = {
		Character = character,
		Point = point,
		Landing = landing,
		Line = line,
		Cup = cup,
		StartedAt = os.clock(),
		MovedAt = os.clock(),
		IsMine = character == Players.LocalPlayer.Character,
	}
	table.insert(ropes, rope)
	drawRopes()
	line.Parent = workspace
	cup.Parent = workspace
	for _, handler in latchedHandlers do
		handler(point)
	end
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
