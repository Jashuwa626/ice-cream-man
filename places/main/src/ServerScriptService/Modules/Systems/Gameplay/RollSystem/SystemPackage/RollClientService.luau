--!strict

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const RollMotion = require("./RollMotion")

const COOLDOWN_SECONDS = 3
-- Enough to clear a truck and land beside it. Any faster, and rolling nonstop would
-- beat running.
const ROLL_SPEED = 25
const DASH_SECONDS = 0.7
const ROLL_SECONDS = 0.85
const BLEND_SECONDS = 0.07
-- The hip height of the figure the motion was made on.
const MOTION_HIP_HEIGHT = 2

type Joint = { Motor: Motor6D, Rest: CFrame }
type Roll = {
	StartedAt: number,
	Humanoid: Humanoid,
	Joints: { [string]: Joint },
}
type Dash = { Root: BasePart, Direction: Vector3, EndsAt: number, Humanoid: Humanoid }

local Module = {}

local rolls: { [Model]: Roll } = {}
local canRoll: (() -> boolean)? = nil
local readyAt = 0
local dash: Dash? = nil
local rolledHandlers: { (character: Model) -> () } = {}

local function getTurn(frames: { { number } }, index: number): CFrame
	local turn = frames[math.min(index, #frames)]
	return CFrame.new(0, 0, 0, turn[1], turn[2], turn[3], turn[4])
end

-- Newer avatars have AnimationConstraints, which are posed the same way as a
-- Motor6D.
local function findJoint(instance: Instance): Joint?
	if instance:IsA("Motor6D") then
		return { Motor = instance, Rest = instance.C0.Rotation }
	elseif instance:IsA("AnimationConstraint") then
		local attachment = instance.Attachment0
		return {
			Motor = instance :: any,
			Rest = if attachment then attachment.CFrame.Rotation else CFrame.identity,
		}
	end
	return nil
end

local function pose(roll: Roll, seconds: number)
	local frame = seconds / ROLL_SECONDS * (#RollMotion.HipOffsets - 1)
	local index = math.floor(frame) + 1
	local share = frame - math.floor(frame)
	-- Eases in and out of whatever the legs were doing.
	local weight = math.clamp(math.min(seconds, ROLL_SECONDS - seconds) / BLEND_SECONDS, 0, 1)
	for name, joint in roll.Joints do
		local frames = RollMotion.Turns[name]
		local target = getTurn(frames, index):Lerp(getTurn(frames, index + 1), share)
		if name == "Root" then
			local offsets = RollMotion.HipOffsets
			local offset = offsets[index]:Lerp(offsets[math.min(index + 1, #offsets)], share)
			target += offset * (roll.Humanoid.HipHeight / MOTION_HIP_HEIGHT)
		end
		-- The motion turns about the body's axes, and a joint about its own.
		local rest = joint.Rest
		joint.Motor.Transform = joint.Motor.Transform:Lerp(rest:Inverse() * target * rest, weight)
	end
end

local function poseAll()
	local now = os.clock()
	for character, roll in rolls do
		local seconds = now - roll.StartedAt
		if seconds < ROLL_SECONDS and character:IsDescendantOf(workspace) then
			pose(roll, seconds)
			continue
		end
		rolls[character] = nil
		for _, joint in roll.Joints do
			joint.Motor.Transform = CFrame.identity
		end
	end
end

local function moveDash()
	local current = dash
	if not current then
		return
	end
	if os.clock() > current.EndsAt or current.Humanoid.PlatformStand then
		current.Humanoid.AutoRotate = true
		dash = nil
		return
	end
	local velocity = current.Root.AssemblyLinearVelocity
	current.Root.AssemblyLinearVelocity = current.Direction * ROLL_SPEED
		+ Vector3.yAxis * math.min(velocity.Y, 6)
end

--[[
	Shows one roll on a character, without moving it.
]]
function Module:Play(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local joints: { [string]: Joint } = {}
	for _, descendant in character:GetDescendants() do
		local joint = if RollMotion.Turns[descendant.Name] then findJoint(descendant) else nil
		if joint then
			joints[descendant.Name] = joint
		end
	end
	rolls[character] = { StartedAt = os.clock(), Humanoid = humanoid, Joints = joints }
	for _, handler in rolledHandlers do
		handler(character)
	end
end

--[[
	Rolls the local player the way they are heading, or facing when they stand
	still. Does nothing while the roll recharges.
]]
function Module:TryRoll()
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if
		not character
		or not humanoid
		or not root
		or os.clock() < readyAt
		or not canRoll
		or not canRoll()
	then
		return
	end
	if
		humanoid.Health <= 0
		or humanoid.Sit
		or humanoid.PlatformStand
		or humanoid.FloorMaterial == Enum.Material.Air
		or root.Anchored
	then
		return
	end
	local heading = humanoid.MoveDirection
	if heading.Magnitude < 0.1 then
		heading = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	end
	local direction = heading.Unit
	readyAt = os.clock() + COOLDOWN_SECONDS
	humanoid.AutoRotate = false
	root.CFrame = CFrame.lookAlong(root.Position, direction)
	dash = {
		Root = root,
		Direction = direction,
		EndsAt = os.clock() + DASH_SECONDS,
		Humanoid = humanoid,
	}
	Module:Play(character)
	ReplicatedStorage.Remotes.Roll:FireServer()
end

--[[
	Returns how long until the local player can roll again, in seconds.
]]
function Module:GetWait(): number
	return math.max(readyAt - os.clock(), 0)
end

--[[
	Sets the rule for when the local player may roll.
]]
function Module:SetRule(rule: () -> boolean)
	canRoll = rule
end

function Module:CanRoll(): boolean
	return canRoll ~= nil and canRoll()
end

function Module:IsRolling(character: Model): boolean
	return rolls[character] ~= nil
end

function Module:OnRolled(handler: (character: Model) -> ())
	table.insert(rolledHandlers, handler)
end

function Module:Init()
	-- Animations write their poses before this event, so the roll goes on top.
	RunService.PreSimulation:Connect(function()
		poseAll()
		moveDash()
	end)
	ReplicatedStorage.Remotes.Roll.OnClientEvent:Connect(function(character: Model?)
		-- The roller already saw its own.
		if character and character ~= Players.LocalPlayer.Character then
			Module:Play(character)
		end
	end)
end

return Module
