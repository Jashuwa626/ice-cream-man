--!strict

const RunService = game:GetService("RunService")

type Joint = {
	Motor: Motor6D,
	Base: CFrame, -- what the animations asked for
	Written: CFrame,
}

type Body = {
	Humanoid: Humanoid,
	Root: BasePart,
	Joints: { [string]: Joint },
	Weight: number,
	LastVelocity: Vector3,
	LastLook: Vector3,
	Lean: Vector3, -- radians: forward, unused, to its left
	LeanSpeed: Vector3,
	Crouch: number, -- studs
	CrouchSpeed: number,
	FallSpeed: number,
	Gaze: Vector2, -- radians: up, and to its left
	Phase: number,
}

const JOINT_NAMES = {
	"Root",
	"Waist",
	"Neck",
	"RightHip",
	"RightKnee",
	"RightAnkle",
	"LeftHip",
	"LeftKnee",
	"LeftAnkle",
}
const FARTHEST = 220 -- studs from the camera
const WEIGHT_RESPONSE = 10
const FULL_SPEED = 24
const LEAN_STIFFNESS = 130
const LEAN_DAMPING = 15
const MOST_LEAN = 0.24
const RUN_LEAN = 0.1
const PUSH_LEAN = 0.0016 -- for each stud per second squared
const TURN_LEAN = 0.05 -- for each radian per second, at full speed
const CROUCH_STIFFNESS = 210
const CROUCH_DAMPING = 17
const MOST_CROUCH = 0.75
const SOFTEST_LANDING = 12 -- studs per second
const LANDING_SHARE = 0.16 -- of the fall that goes into the knees
const GAZE_RESPONSE = 6
const GAZE_REACH = 18
const TRUCK_REACH = 90
const MOST_GAZE = Vector2.new(0.35, 1.1)
const EYE_HEIGHT = 1.5

local Module = {}

local bodies: { [Model]: Body } = {}
local rule: ((character: Model) -> boolean)? = nil
local random = Random.new()

local function findBody(character: Model): Body?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		return nil
	end
	local joints: { [string]: Joint } = {}
	for _, descendant in character:GetDescendants() do
		if
			(descendant:IsA("Motor6D") or descendant:IsA("AnimationConstraint"))
			and table.find(JOINT_NAMES, descendant.Name)
		then
			-- Newer avatars have AnimationConstraints, which are posed the same way.
			const motor = descendant :: any
			joints[descendant.Name] = {
				Motor = motor,
				Base = motor.Transform,
				Written = motor.Transform,
			}
		end
	end
	for _, name in JOINT_NAMES do
		if not joints[name] then
			return nil
		end
	end
	return {
		Humanoid = humanoid,
		Root = root,
		Joints = joints,
		Weight = 0,
		LastVelocity = root.AssemblyLinearVelocity,
		LastLook = root.CFrame.LookVector,
		Lean = Vector3.zero,
		LeanSpeed = Vector3.zero,
		Crouch = 0,
		CrouchSpeed = 0,
		FallSpeed = 0,
		Gaze = Vector2.zero,
		Phase = random:NextNumber(0, 6),
	}
end

local function refresh()
	for character, body in bodies do
		-- Changing outfits swaps the joints for new ones.
		if
			character.Parent ~= workspace
			or not body.Joints.Waist.Motor:IsDescendantOf(character)
			or not body.Joints.LeftKnee.Motor:IsDescendantOf(character)
		then
			bodies[character] = nil
		end
	end
	for _, child in workspace:GetChildren() do
		if child:IsA("Model") and not bodies[child] and child:FindFirstChildOfClass("Humanoid") then
			local body = findBody(child)
			if body then
				bodies[child] = body
			end
		end
	end
end

-- Turns or moves a joint on top of its animation.
local function add(body: Body, name: string, before: CFrame)
	local joint = body.Joints[name]
	local motor = joint.Motor
	-- A paused animation leaves the last pose in place, and adding to that
	-- every frame would wind the body up.
	if motor.Transform ~= joint.Written then
		joint.Base = motor.Transform
	end
	motor.Transform = before * joint.Base
	joint.Written = motor.Transform
end

-- The live truck first, then whoever is closest.
local function findSight(body: Body): Vector3?
	local eye = body.Root.Position
	local truck = workspace:FindFirstChild("Truck")
	local chassis = truck and truck:GetAttribute("IsLive") and truck:FindFirstChild("Chassis")
	if chassis and chassis:IsA("BasePart") and (chassis.Position - eye).Magnitude < TRUCK_REACH then
		return chassis.Position
	end
	local nearest: Vector3? = nil
	local reach = GAZE_REACH
	for _, other in bodies do
		local distance = (other.Root.Position - eye).Magnitude
		if other ~= body and distance < reach then
			nearest = other.Root.Position + Vector3.yAxis * EYE_HEIGHT
			reach = distance
		end
	end
	return nearest
end

local function getGaze(body: Body): Vector2
	local sight = findSight(body)
	if not sight then
		return Vector2.zero
	end
	local eye = body.Root.CFrame * CFrame.new(0, EYE_HEIGHT, 0)
	local offset = eye:PointToObjectSpace(sight)
	-- Nobody turns their head around for what is behind them.
	if offset.Z > 0 or offset.Magnitude < 1 then
		return Vector2.zero
	end
	local up = math.atan2(offset.Y, -offset.Z)
	local side = math.atan2(-offset.X, -offset.Z)
	return Vector2.new(
		math.clamp(up, -MOST_GAZE.X, MOST_GAZE.X),
		math.clamp(side, -MOST_GAZE.Y, MOST_GAZE.Y)
	)
end

local function stepLean(body: Body, velocity: Vector3, deltaTime: number)
	local cframe = body.Root.CFrame
	local flat = Vector3.new(1, 0, 1)
	local push = cframe:VectorToObjectSpace((velocity - body.LastVelocity) * flat / deltaTime)
	local ahead = -cframe:VectorToObjectSpace(velocity * flat).Z / FULL_SPEED
	local look = cframe.LookVector
	-- Positive when it turns to its left.
	local turn = body.LastLook:Cross(look).Y / deltaTime
	body.LastLook = look
	local target = Vector3.new(
		-math.clamp(ahead, -1, 1.4) * RUN_LEAN + math.clamp(push.Z * PUSH_LEAN, -0.16, 0.16),
		0,
		math.clamp(turn * TURN_LEAN * math.clamp(ahead, 0, 1), -MOST_LEAN, MOST_LEAN)
	)
	body.LeanSpeed += ((target - body.Lean) * LEAN_STIFFNESS - body.LeanSpeed * LEAN_DAMPING) * deltaTime
	local lean = body.Lean + body.LeanSpeed * deltaTime
	body.Lean = Vector3.new(
		math.clamp(lean.X, -MOST_LEAN, MOST_LEAN),
		0,
		math.clamp(lean.Z, -MOST_LEAN, MOST_LEAN)
	)
end

local function stepCrouch(body: Body, velocity: Vector3, deltaTime: number)
	if body.Humanoid.FloorMaterial == Enum.Material.Air then
		body.FallSpeed = math.max(-velocity.Y, 0)
	elseif body.FallSpeed > 0 then
		if body.FallSpeed > SOFTEST_LANDING then
			body.CrouchSpeed += body.FallSpeed * LANDING_SHARE
		end
		body.FallSpeed = 0
	end
	body.CrouchSpeed -= (body.Crouch * CROUCH_STIFFNESS + body.CrouchSpeed * CROUCH_DAMPING) * deltaTime
	body.Crouch = math.clamp(body.Crouch + body.CrouchSpeed * deltaTime, 0, MOST_CROUCH)
end

local function poseBody(body: Body, stillness: number)
	local weight = body.Weight
	local now = os.clock() + body.Phase
	local lean = body.Lean * weight
	local breath = math.sin(now * 2.1) * 0.022 * stillness * weight
	local sway = math.sin(now * 0.75) * 0.03 * stillness * weight
	local gaze = body.Gaze * weight
	local scale = body.Humanoid.HipHeight / 2
	local crouch = body.Crouch * weight

	-- The hips take a little of the lean and the chest the rest, so the feet stay down.
	add(
		body,
		"Root",
		CFrame.new(0, -crouch * scale, 0) * CFrame.Angles(lean.X * 0.35, 0, lean.Z * 0.6)
	)
	add(
		body,
		"Waist",
		CFrame.Angles(lean.X * 0.65 + breath - crouch * 0.35, gaze.Y * 0.25, lean.Z * 0.4 + sway)
	)
	-- The head stays level and looks where the action is.
	add(
		body,
		"Neck",
		CFrame.Angles(
			gaze.X - lean.X * 0.7 - breath + crouch * 0.3,
			gaze.Y * 0.6,
			-lean.Z * 0.6 - sway
		)
	)
	-- Knees bend by as much as the hips come down.
	local bend = math.acos(1 - crouch / 2)
	for _, side in { "Right", "Left" } do
		add(body, side .. "Hip", CFrame.Angles(bend, 0, 0))
		add(body, side .. "Knee", CFrame.Angles(-bend * 2, 0, 0))
		add(body, side .. "Ankle", CFrame.Angles(bend, 0, 0))
	end
end

local function update(deltaTime: number)
	local step = math.clamp(deltaTime, 1 / 240, 1 / 30)
	local eye = workspace.CurrentCamera.CFrame.Position
	for character, body in bodies do
		local humanoid = body.Humanoid
		local velocity = body.Root.AssemblyLinearVelocity
		local isFree = humanoid.Health > 0
			and not humanoid.Sit
			and not humanoid.PlatformStand
			and (body.Root.Position - eye).Magnitude < FARTHEST
			and (rule == nil or rule(character))
		local goal = if isFree then 1 else 0
		body.Weight += (goal - body.Weight) * (1 - math.exp(-WEIGHT_RESPONSE * step))
		stepLean(body, velocity, step)
		stepCrouch(body, velocity, step)
		body.LastVelocity = velocity
		if body.Weight < 0.01 then
			continue
		end
		local pace = (velocity * Vector3.new(1, 0, 1)).Magnitude / FULL_SPEED
		local stillness = 1 - math.clamp(pace * 3, 0, 1)
		body.Gaze = body.Gaze:Lerp(getGaze(body), 1 - math.exp(-GAZE_RESPONSE * step))
		poseBody(body, stillness)
	end
end

--[[
	Sets which characters may lean and look around. The others have something else
	that poses them.
]]
function Module:SetRule(newRule: (character: Model) -> boolean)
	rule = newRule
end

function Module:Init()
	-- Animations write their poses before this event, so this goes on top.
	RunService.PreSimulation:Connect(update)
	task.spawn(function()
		while true do
			refresh()
			task.wait(0.5)
		end
	end)
end

return Module
