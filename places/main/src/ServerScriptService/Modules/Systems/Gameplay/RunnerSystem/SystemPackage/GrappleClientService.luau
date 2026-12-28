--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const Shapes = require("@game/ServerScriptService/Modules/Utilities/Shapes")

const PULL_SPEED = 64
const LONGEST_PULL_SECONDS = 1.3
const ARRIVE_DISTANCE = 5
const HOP_SPEED = 32
const RIDE_SECONDS = 1.5
const RIDE_HEIGHT = 3.2
const RIDE_RESPONSE = 12
const ROPE_WIDTH = 0.35

const ROPE_COLOR = Color3.fromRGB(196, 168, 116)
const PLUNGER_COLOR = Color3.fromRGB(226, 72, 62)

type Rope = {
	Character: Model,
	Target: BasePart,
	Point: Vector3, -- in the target's space
	Line: Part,
	Cup: Part,
	StartedAt: number,
	RideStartedAt: number?,
	IsMine: boolean,
}

local Module = {}

local ropes: { Rope } = {}
local latchedHandlers: { (position: Vector3) -> () } = {}

local function getGoal(rope: Rope): Vector3
	return rope.Target.CFrame * rope.Point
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

local function setUpright(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	end
end

-- Holds the runner on the truck's roof, moving with it.
local function ride(rope: Rope, root: BasePart, startedAt: number)
	local roof = getGoal(rope) + Vector3.yAxis * RIDE_HEIGHT
	local velocity = rope.Target.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = velocity + (roof - root.Position) * RIDE_RESPONSE
	if os.clock() - startedAt > RIDE_SECONDS then
		root.AssemblyLinearVelocity = velocity * 0.4 + Vector3.yAxis * HOP_SPEED * 1.4
		setUpright(rope.Character)
		finish(rope)
	end
end

local function pull(rope: Rope, root: BasePart)
	if rope.RideStartedAt then
		ride(rope, root, rope.RideStartedAt)
		return
	end
	local isTruck = rope.Target.Name == "Chassis"
	local goal = getGoal(rope) + Vector3.yAxis * (if isTruck then RIDE_HEIGHT else 1.5)
	local offset = goal - root.Position
	local hasArrived = offset.Magnitude < ARRIVE_DISTANCE
	if hasArrived and isTruck then
		rope.RideStartedAt = os.clock()
	elseif hasArrived or os.clock() - rope.StartedAt > LONGEST_PULL_SECONDS then
		root.AssemblyLinearVelocity = offset.Unit * 12 + Vector3.yAxis * HOP_SPEED
		setUpright(rope.Character)
		finish(rope)
	else
		root.AssemblyLinearVelocity = offset.Unit * PULL_SPEED
	end
end

local function onPreSimulation()
	for _, rope in table.clone(ropes) do
		local root = getRoot(rope)
		local isOver = os.clock() - rope.StartedAt > LONGEST_PULL_SECONDS + RIDE_SECONDS + 0.2
		local hasEnded = not root or not rope.Target.Parent or root.Anchored or isOver
		if root and not rope.IsMine then
			hasEnded = hasEnded or (getGoal(rope) - root.Position).Magnitude < ARRIVE_DISTANCE
		end
		if hasEnded then
			finish(rope)
		elseif root and rope.IsMine then
			pull(rope, root)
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
		local goal = getGoal(rope)
		-- The plunger takes a moment to fly out before the rope goes tight.
		local reach = math.clamp((os.clock() - rope.StartedAt) / 0.12, 0, 1)
		local tip = from:Lerp(goal, reach)
		local offset = tip - from
		if offset.Magnitude > 0.1 then
			local aim = CFrame.lookAlong(from + offset / 2, offset)
			rope.Line.Size = Vector3.new(ROPE_WIDTH, ROPE_WIDTH, offset.Magnitude)
			rope.Line.CFrame = aim
			rope.Cup.CFrame = aim.Rotation + tip
		end
	end
end

local function onGrapple(character: Model?, target: BasePart?, point: Vector3)
	if not character or not target then
		return
	end
	local line = Shapes.block("Rope", Vector3.one, CFrame.identity, ROPE_COLOR)
	local cup = Shapes.block("Cup", Vector3.new(1.8, 1.8, 0.9), CFrame.identity, PLUNGER_COLOR)
	local rope: Rope = {
		Character = character,
		Target = target,
		Point = point,
		Line = line,
		Cup = cup,
		StartedAt = os.clock(),
		RideStartedAt = nil,
		IsMine = character == Players.LocalPlayer.Character,
	}
	table.insert(ropes, rope)
	drawRopes()
	line.Parent = workspace
	cup.Parent = workspace
	for _, handler in latchedHandlers do
		handler(getGoal(rope))
	end
end

--[[
	Calls a handler with the spot each plunger sticks to, for sounds.
]]
function Module:OnLatched(handler: (position: Vector3) -> ())
	table.insert(latchedHandlers, handler)
end

function Module:Init()
	ReplicatedStorage.Remotes.RunnerGrapple.OnClientEvent:Connect(onGrapple)
	RunService.PreSimulation:Connect(onPreSimulation)
	RunService.PreRender:Connect(drawRopes)
end

return Module
