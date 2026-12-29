--!strict

const BossRules = require("./BossRules")
const BossTypes = require("./BossTypes")

type Rig = BossTypes.Rig

-- Where a boss wants every part of itself, in the units it was sculpted in. The front
-- is along -Z. Hands are in the chest's space and ankles in the ground's, each as if
-- it were the right one: X goes out from the body.
export type Goal = {
	Hips: Vector3, -- over the ground
	Lean: Vector3, -- radians: back, around, and to its left
	Left: Vector3,
	Right: Vector3,
	LeftFoot: Vector3,
	RightFoot: Vector3,
	Nod: number, -- radians, up when positive
	Turn: number,
	Tilt: number,
	Roar: number, -- how far its mouth is open, up to 1
	-- Up to 1, how far the wrists are turned to hold a sheet of paper by its sides.
	Grasp: number,
	Flow: Vector3, -- radians that loose hair and capes swing: ahead, and to its left
	FlowSpeed: Vector3,
	Haste: number, -- how fast it gets there: a share of the gap for each second
}

export type Gait = {
	Lift: number, -- of each foot
	Bounce: number,
	Lean: number,
	Sway: number,
	Nod: number,
	Arms: (goal: Goal, rig: Rig, swing: number, now: number) -> (),
}

type Pose = (goal: Goal, rig: Rig, time: number) -> ()

-- Poses get either the time everybody shares, for what goes on and on, or seconds
-- into the moment.
export type Manners = {
	Idle: Pose, -- shared time
	-- With its prop in hand, on its feet or on its throne.
	Rest: Pose, -- shared time
	-- What it does to show off.
	Show: Pose, -- seconds, up to 3.6
	Thumps: { number }, -- when that shakes the ground
	Sit: Pose, -- shared time
	Rage: Pose, -- seconds, up to 2, on its throne at half health
	Weak: Pose, -- shared time, on its throne when nearly beaten
	Taunt: Pose, -- seconds, up to 1.5, on its throne as a runner goes down
	Win: Pose, -- seconds, up to 4, on its feet
	Fly: Pose, -- shared time, tumbling through the sky
	Gait: Gait,
}

local Module = {}

function Module.ease(share: number): number
	local clamped = math.clamp(share, 0, 1)
	return clamped * clamped * (3 - 2 * clamped)
end

--[[
	Goes from 0 to 1 and back, resting at both ends.
]]
function Module.rock(now: number, seconds: number): number
	return (math.clamp(math.sin(now * math.pi * 2 / seconds) * 1.6, -1, 1) + 1) / 2
end

--[[
	Is 1 for a while in the middle of every turn, with soft edges, and 0 otherwise.
]]
function Module.sometimes(now: number, every: number, seconds: number): number
	local age = now % every
	return Module.ease(age / 0.35) * (1 - Module.ease((age - seconds + 0.35) / 0.35))
end

function Module.getThigh(rig: Rig): number
	return rig.Leg * rig.Upper / (rig.Upper + rig.Fore)
end

--[[
	Returns a knee of a seated boss, in its chest's space while it sits up straight.
]]
function Module.getKnee(rig: Rig, out: number): Vector3
	return Vector3.new(rig.Hip + out, rig.LegWidth / 2, -Module.getThigh(rig) + 3)
end

--[[
	Returns where a wrist goes to lay a hand on an armrest.
]]
function Module.getArmrest(rig: Rig): Vector3
	return Vector3.new(rig.Shoulder.X + 8, BossRules.ArmrestHeight - rig.LegWidth / 2 + 5, -13)
end

--[[
	Returns a place in front of a boss's face, in its chest's space: out to the side, up
	from its chin, and ahead of its nose.
]]
function Module.getFace(rig: Rig, out: number, up: number, ahead: number): Vector3
	return Vector3.new(out, rig.Neck.Y + up, rig.Neck.Z - 10 - ahead)
end

function Module.setFeet(goal: Goal, rig: Rig, out: number, ahead: number)
	local foot = Vector3.new(rig.Hip + out, BossRules.AnkleHeight, -Module.getThigh(rig) - ahead)
	goal.LeftFoot = foot
	goal.RightFoot = foot
end

--[[
	Heaves with every breath, for a boss that has almost had enough.
]]
function Module.pant(goal: Goal, now: number, slump: number)
	local breath = math.sin(now * 4.4)
	goal.Hips += Vector3.yAxis * breath * 0.8
	goal.Lean = Vector3.new(-slump + breath * 0.05, 0, math.sin(now * 1.1) * 0.05)
	goal.Nod = -0.14 + breath * 0.07
	goal.Roar = 0.28 + breath * 0.16
	goal.Haste = 7
end

return Module
