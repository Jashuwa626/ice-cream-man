--!strict

const WeaponRig = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/WeaponSystem/SystemPackage/WeaponRig"
)

type Pose = WeaponRig.Pose

const STEP_REACH = 0.85 -- the farthest a foot goes ahead of the hips
const WALK_LIFT = 0.16 -- sumo wrestlers slide their feet
const RUN_LIFT = 0.5
const FULL_SPEED = 24

-- When each part of the stomp is over, in seconds.
const SQUAT_UNTIL = 0.5
const LIFT_UNTIL = 1.35
const HOLD_UNTIL = 1.6
const STOMP_UNTIL = 1.75
const SETTLE_UNTIL = 2.4

local Module = {
	StompSeconds = STOMP_UNTIL,
	ShikoSeconds = SETTLE_UNTIL,
}

local function create(changes: { [string]: any }): Pose
	local pose: any = {
		Hips = Vector3.new(0, -0.32, 0),
		Turn = Vector3.zero,
		Chest = Vector3.zero,
		Spin = Vector3.zero,
		RightHand = Vector3.new(2.35, -0.75, -0.45),
		RightBlade = -Vector3.zAxis,
		LeftHand = Vector3.new(-2.35, -0.75, -0.45),
		LeftBlade = -Vector3.zAxis,
		RightFoot = Vector3.new(1.05, 0, 0),
		LeftFoot = Vector3.new(-1.05, 0, 0),
		RightTwirl = 0,
		LeftTwirl = 0,
		RightReach = 0,
		LeftReach = 0,
	}
	for key, value in changes do
		pose[key] = value
	end
	return pose
end

const SQUAT = create({
	Hips = Vector3.new(0, -0.85, 0.15),
	Chest = Vector3.new(-14, 0, 0),
	RightHand = Vector3.new(1.75, -1.35, -1.15),
	LeftHand = Vector3.new(-1.75, -1.35, -1.15),
	RightFoot = Vector3.new(1.35, 0, 0),
	LeftFoot = Vector3.new(-1.35, 0, 0),
})
-- Leaning over the left leg with the right one high.
const RAISED = create({
	Hips = Vector3.new(-0.6, -0.15, 0),
	Turn = Vector3.new(0, 0, 24),
	Chest = Vector3.new(-6, 0, 20),
	RightHand = Vector3.new(2.1, -0.6, -0.9),
	LeftHand = Vector3.new(-1.9, -1.2, -0.9),
	RightFoot = Vector3.new(2.15, 1.35, -0.1),
	LeftFoot = Vector3.new(-1, 0, 0),
})
const RISING = create({
	Hips = Vector3.new(0, -0.05, 0),
	Chest = Vector3.new(6, 0, 0),
	RightHand = Vector3.new(2.5, 1.15, -0.5),
	RightBlade = Vector3.new(0.4, 0.9, -0.3),
	LeftHand = Vector3.new(-2.5, 1.15, -0.5),
	LeftBlade = Vector3.new(-0.4, 0.9, -0.3),
	RightFoot = Vector3.new(1.1, 0.35, 0.1),
	LeftFoot = Vector3.new(-1.1, 0.35, 0.1),
})
const FALLING = create({
	Hips = Vector3.new(0, -0.1, 0),
	Chest = Vector3.new(-10, 0, 0),
	RightHand = Vector3.new(2.75, 0.75, -0.2),
	RightBlade = Vector3.new(0.7, 0.4, -0.5),
	LeftHand = Vector3.new(-2.75, 0.75, -0.2),
	LeftBlade = Vector3.new(-0.7, 0.4, -0.5),
	RightFoot = Vector3.new(1.3, 0.2, -0.25),
	LeftFoot = Vector3.new(-1.3, 0.2, -0.25),
})

local function ease(share: number): number
	local held = math.clamp(share, 0, 1)
	return held * held * (3 - 2 * held)
end

-- One foot of a step: on the ground going back, then up and ahead again.
local function getStep(phase: number, reach: number, lift: number): (number, number)
	local along = phase % 1
	if along < 0.5 then
		return reach * (1 - along * 4), 0
	end
	local swing = (along - 0.5) * 2
	return reach * (ease(swing) * 2 - 1), lift * math.sin(swing * math.pi)
end

--[[
	Returns how many pairs of steps a body takes each second at a speed.
]]
function Module.getCadence(speed: number): number
	return 0.9 + speed * 0.06
end

--[[
	Returns the wide stance while standing still.
]]
function Module.stand(now: number): Pose
	local sway = math.sin(now * 1.5)
	local breath = math.sin(now * 2.3) * 0.04
	return create({
		Hips = Vector3.new(sway * 0.13, -0.34 + breath, 0),
		Turn = Vector3.new(0, 0, sway * 2.5),
		Chest = Vector3.new(-4 + breath * 30, 0, sway * -2),
		RightHand = Vector3.new(2.3, -0.75 + breath, -0.55),
		LeftHand = Vector3.new(-2.3, -0.75 + breath, -0.55),
	})
end

--[[
	Returns a moment of walking or running. The heading is which way the body moves,
	relative to where it faces, and a phase of 1 is a step with each foot.
]]
function Module.walk(phase: number, speed: number, heading: Vector3): Pose
	local run = math.clamp(speed / FULL_SPEED, 0, 1)
	local reach = math.min(STEP_REACH, speed / Module.getCadence(speed) / 4)
	local lift = WALK_LIFT + (RUN_LIFT - WALK_LIFT) * run
	local right, rightUp = getStep(phase, reach, lift)
	local left, leftUp = getStep(phase + 0.5, reach, lift)
	-- The weight is over the foot on the ground.
	local shift = math.sin(phase * math.pi * 2)
	local bounce = math.abs(math.cos(phase * math.pi * 2))
	local push = math.cos(phase * math.pi * 2)
	-- Open palms push ahead in turn, and the wrist comes up with each push.
	local thrust = 0.35 + run * 0.65
	return create({
		Hips = Vector3.new(shift * 0.24, -0.42 - run * 0.1 - bounce * 0.12, 0),
		Turn = Vector3.new(-3 - run * 7, push * 9, shift * -8),
		Chest = Vector3.new(-5 - run * 9, push * -10, shift * 7),
		RightHand = Vector3.new(2.15, -0.45 + run * 0.45, -0.75 - push * -0.75 * thrust),
		RightBlade = Vector3.new(0.1, run * 1.2, -1),
		LeftHand = Vector3.new(-2.15, -0.45 + run * 0.45, -0.75 - push * 0.75 * thrust),
		LeftBlade = Vector3.new(-0.1, run * 1.2, -1),
		RightFoot = Vector3.new(1.02 + heading.X * right, rightUp, heading.Z * right),
		LeftFoot = Vector3.new(-1.02 + heading.X * left, leftUp, heading.Z * left),
	})
end

--[[
	Returns the pose in the air, by how fast the body goes up.
]]
function Module.float(climb: number, now: number): Pose
	local pose = WeaponRig.mix(FALLING, RISING, ease(climb / 40 + 0.5))
	local flap = Vector3.yAxis * math.sin(now * 13) * 0.16 * math.clamp(-climb / 30, 0, 1)
	pose = table.clone(pose)
	pose.RightHand += flap
	pose.LeftHand += flap
	return pose
end

--[[
	Returns a pose sunk into the knees, from 0 for none to 1 for a full squat.
]]
function Module.sink(pose: Pose, share: number): Pose
	return WeaponRig.mix(pose, SQUAT, share)
end

--[[
	Returns a pose with the right hand out in front, for what it holds.
]]
function Module.hold(pose: Pose): Pose
	local held = table.clone(pose)
	held.RightHand = Vector3.new(1.7, 0.35, -1.55)
	-- Toys point up out of a hand that hangs down.
	held.RightBlade = Vector3.yAxis
	return held
end

--[[
	Returns a moment of the stomp: a squat with the hands on the knees, one leg slowly up,
	and down hard.
]]
function Module.shiko(seconds: number, now: number): Pose
	local stand = Module.stand(now)
	if seconds < SQUAT_UNTIL then
		return WeaponRig.mix(stand, SQUAT, ease(seconds / SQUAT_UNTIL))
	elseif seconds < LIFT_UNTIL then
		local share = (seconds - SQUAT_UNTIL) / (LIFT_UNTIL - SQUAT_UNTIL)
		return WeaponRig.mix(SQUAT, RAISED, ease(share))
	elseif seconds < HOLD_UNTIL then
		return RAISED
	elseif seconds < STOMP_UNTIL then
		local share = (seconds - HOLD_UNTIL) / (STOMP_UNTIL - HOLD_UNTIL)
		return WeaponRig.mix(RAISED, SQUAT, share * share)
	end
	local share = (seconds - STOMP_UNTIL - 0.2) / (SETTLE_UNTIL - STOMP_UNTIL - 0.2)
	return WeaponRig.mix(SQUAT, stand, ease(share))
end

return Module
