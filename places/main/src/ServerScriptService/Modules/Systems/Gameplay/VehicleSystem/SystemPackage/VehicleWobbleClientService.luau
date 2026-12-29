--!strict

const RunService = game:GetService("RunService")

const TreadPath = require("./TreadPath")

const WHEEL_RADIUS = 2.2
const STEER_ANGLE = math.rad(28)

-- A real suspension: the body leans into a turn, then settles after one bounce.
const BODY_STIFFNESS = 140
const BODY_DAMPING = 11
const TOPPER_STIFFNESS = 220
const TOPPER_DAMPING = 14
const MOST_LEAN = 0.16

const FULL_SPEED = 90
const SHIELD_TRANSPARENCY = 0.72

type Spring = { Value: Vector3, Speed: Vector3 }

local Module = {}

local wheelSpin = 0
local treadTravel = 0
local lastVelocity = Vector3.zero
local body: Spring = { Value = Vector3.zero, Speed = Vector3.zero }
local topper: Spring = { Value = Vector3.zero, Speed = Vector3.zero }

local function stepSpring(
	spring: Spring,
	target: Vector3,
	stiffness: number,
	damping: number,
	deltaTime: number
)
	spring.Speed += ((target - spring.Value) * stiffness - spring.Speed * damping) * deltaTime
	local value = spring.Value + spring.Speed * deltaTime
	spring.Value = Vector3.new(
		math.clamp(value.X, -MOST_LEAN, MOST_LEAN),
		math.clamp(value.Y, -1.5, 1.5),
		math.clamp(value.Z, -MOST_LEAN, MOST_LEAN)
	)
end

local function setTransform(model: Model, pivotName: string, transform: CFrame)
	local pivot = model:FindFirstChild(pivotName)
	local joint = pivot and pivot:FindFirstChild("Wobble")
	if joint and joint:IsA("Motor6D") then
		joint.Transform = transform
	end
end

local function poseWheels(model: Model, chassis: BasePart, speed: number, deltaTime: number)
	wheelSpin = (wheelSpin - speed / WHEEL_RADIUS * deltaTime) % (math.pi * 2)
	local yawRate = chassis.AssemblyAngularVelocity:Dot(chassis.CFrame.UpVector)
	local steer = if model:GetAttribute("HasTreads")
		then 0
		else math.clamp(yawRate / 2, -1, 1) * STEER_ANGLE * (if speed < -1 then -1 else 1)
	for _, wheel in model:GetChildren() do
		local axle = wheel:FindFirstChild("Axle")
		if axle and axle:IsA("Motor6D") then
			local isFront = axle.C0.Position.Z < 0
			axle.Transform = CFrame.Angles(0, if isFront then steer else 0, 0)
				* CFrame.Angles(wheelSpin, 0, 0)
		end
	end
end

local function poseTreads(model: Model, chassis: BasePart, speed: number, deltaTime: number)
	if not model:GetAttribute("HasTreads") then
		return
	end
	treadTravel = (treadTravel + speed * deltaTime) % TreadPath.getLength(chassis.Size)
	for _, link in model:GetChildren() do
		local belt = link:FindFirstChild("Belt")
		local side = link:GetAttribute("Side")
		local distance = link:GetAttribute("Distance")
		if
			belt
			and belt:IsA("Motor6D")
			and typeof(side) == "number"
			and typeof(distance) == "number"
		then
			local point = TreadPath.getPoint(chassis.Size, side, distance + treadTravel)
			belt.Transform = belt.C0:Inverse() * point
		end
	end
end

local function poseBody(
	model: Model,
	chassis: BasePart,
	speed: number,
	isDizzy: boolean,
	deltaTime: number
)
	local velocity = chassis.AssemblyLinearVelocity
	local push = chassis.CFrame:VectorToObjectSpace((velocity - lastVelocity) / deltaTime)
	lastVelocity = velocity
	-- Pitch, bounce, roll. The clamp keeps a teleport from flinging the body.
	local target = Vector3.new(
		math.clamp(push.Z * 0.0028, -0.2, 0.2),
		math.clamp(-push.Y * 0.004, -0.8, 0.8),
		math.clamp(push.X * 0.0026, -0.24, 0.24)
	)
	stepSpring(body, target, BODY_STIFFNESS, BODY_DAMPING, deltaTime)
	stepSpring(topper, target * 0.7, TOPPER_STIFFNESS, TOPPER_DAMPING, deltaTime)

	local now = os.clock()
	local pace = math.clamp(math.abs(speed) / FULL_SPEED, 0, 1)
	local idle = math.sin(now * (7 + pace * 16)) * (0.025 + pace * 0.03)
	local dizzy = if isDizzy
		then CFrame.Angles(math.sin(now * 9) * 0.07, 0, math.cos(now * 9) * 0.09)
		else CFrame.identity
	setTransform(
		model,
		"BodyPivot",
		CFrame.new(0, body.Value.Y + idle, 0) * CFrame.Angles(body.Value.X, 0, body.Value.Z) * dizzy
	)
	setTransform(
		model,
		"TopperPivot",
		CFrame.new(0, math.abs(idle) * 0.6, 0) * CFrame.Angles(topper.Value.X, 0, topper.Value.Z)
	)
end

local function updateExtras(model: Model, chassis: BasePart, speed: number, isDizzy: boolean)
	local pace = math.clamp(math.abs(speed) / FULL_SPEED, 0, 1)
	for _, child in chassis:GetChildren() do
		local dust = child:FindFirstChild("Dust")
		if dust and dust:IsA("ParticleEmitter") then
			dust.Rate = if pace > 0.12 then 8 + pace * 34 else 0
		end
	end

	local shield = model:FindFirstChild("Shield")
	if shield and shield:IsA("BasePart") then
		local shieldedUntil = model:GetAttribute("ShieldedUntil")
		local secondsLeft = if typeof(shieldedUntil) == "number"
			then shieldedUntil - workspace:GetServerTimeNow()
			else 0
		local isShown = secondsLeft > 0 and not isDizzy
		-- Blinking in the last two seconds tells runners when to charge.
		local isBlink = secondsLeft < 2 and math.floor(secondsLeft * 5) % 2 == 0
		shield.Transparency = if isShown and not isBlink then SHIELD_TRANSPARENCY else 1
		-- An outline around the truck would go around a bubble nobody can see.
		local mesh = shield:FindFirstChildOfClass("SpecialMesh")
		if mesh then
			mesh.Scale = if isShown then Vector3.one else Vector3.zero
		end
	end
end

local function update(deltaTime: number)
	local model = workspace:FindFirstChild("Truck")
	local chassis = model and model:FindFirstChild("Chassis")
	if not model or not model:IsA("Model") or not chassis or not chassis:IsA("BasePart") then
		return
	end
	local step = math.clamp(deltaTime, 1 / 240, 1 / 30)
	local speed = chassis.AssemblyLinearVelocity:Dot(chassis.CFrame.LookVector)
	local disabledUntil = model:GetAttribute("DisabledUntil")
	local isDizzy = typeof(disabledUntil) == "number"
		and disabledUntil > workspace:GetServerTimeNow()
	poseWheels(model, chassis, speed, step)
	poseTreads(model, chassis, speed, step)
	-- A sleeping truck breathes instead, which its face looks after.
	if model:GetAttribute("IsLive") then
		poseBody(model, chassis, speed, isDizzy, step)
	end
	updateExtras(model, chassis, speed, isDizzy)
end

--[[
	Kicks the body and topper, for hits the physics alone don't show.
]]
function Module:Kick(strength: number)
	body.Speed += Vector3.new(strength * 0.4, strength * 2, strength * 0.3)
	topper.Speed += Vector3.new(strength, 0, strength * 0.8)
end

function Module:Init()
	RunService.PreAnimation:Connect(update)
end

return Module
