--!strict

const BossTypes = require("../BossTypes")
const MannerKit = require("../MannerKit")

type Goal = MannerKit.Goal
type Rig = BossTypes.Rig

const ease = MannerKit.ease
const getFace = MannerKit.getFace

-- It looks down on everything but its own mirror, which is its rest.
local Module: MannerKit.Manners = {
	Idle = function(goal: Goal, rig: Rig, now: number)
		local drift = math.sin(now * 0.9)
		goal.Left = Vector3.new(rig.Shoulder.X + 12, rig.Shoulder.Y - 9 + drift * 2, -18)
		goal.Right = Vector3.new(rig.Shoulder.X + 6, 14, -10)
		goal.Lean = Vector3.new(0.08, math.sin(now * 0.4) * 0.1, 0)
		goal.LeftFoot += Vector3.new(1, 0, -6)
		goal.Nod = 0.02 + drift * 0.03
		goal.Turn = math.sin(now * 0.5) * 0.16
		goal.Tilt = math.sin(now * 0.6) * 0.06
		goal.Haste = 5
	end,
	Rest = function(goal: Goal, rig: Rig, now: number)
		local tilt = math.sin(now * 1.3)
		goal.Left = Vector3.new(6, rig.Shoulder.Y - 2, -27)
		-- A stray lock goes back where it belongs.
		goal.Right = Vector3.new(rig.Shoulder.X + 6, 14, -12)
			:Lerp(getFace(rig, 9, 12, -4), MannerKit.sometimes(now, 4.8, 2))
		goal.Turn = tilt * 0.3
		goal.Tilt = tilt * 0.12
		goal.Nod = 0.04
		goal.Roar = 0.1
	end,
	Show = function(goal: Goal, rig: Rig, age: number)
		goal.LeftFoot += Vector3.new(2, 0, -7)
		-- From a bowed head to the whole sky in its palm.
		local rise = ease((age - 0.7) / 1.3)
		goal.Right = Vector3.new(2, 24, -18):Lerp(rig.Shoulder + Vector3.new(6, 30, -8), rise)
		goal.Left = Vector3.new(2, 27, -18)
			:Lerp(Vector3.new(rig.Shoulder.X + 14, rig.Shoulder.Y - 12, -16), rise)
		goal.Hips += Vector3.yAxis * rise * 1.4
		goal.Lean = Vector3.new(-0.12 + rise * 0.26, 0, 0)
		goal.Nod = -0.34 + rise * 0.54
		goal.Roar = if age > 2 then 0.3 else 0.05
		goal.Haste = 9
	end,
	Thumps = {},
	Sit = function(goal: Goal, rig: Rig, now: number)
		-- A cheek on its fist, a yawn, and a flick at a passing star.
		MannerKit.setFeet(goal, rig, 2, 0)
		goal.RightFoot += Vector3.new(1, 0, -8)
		local yawn = MannerKit.sometimes(now, 9, 2.4)
		local flick = MannerKit.sometimes(now + 4, 9, 1.4)
		goal.Lean = Vector3.new(0.05 + yawn * 0.08, 0, 0.08)
		goal.Left = getFace(rig, 9, 2, -4)
		goal.Right = MannerKit.getArmrest(rig)
			:Lerp(getFace(rig, 3, 3, 5), yawn)
			:Lerp(rig.Shoulder + Vector3.new(6, 6 + math.sin(now * 14) * 3, -24), flick)
		goal.Tilt = 0.2 * (1 - yawn)
		goal.Nod = 0.04 + yawn * 0.14
		goal.Roar = yawn * 0.6
		goal.Haste = 6
	end,
	Rage = function(goal: Goal, rig: Rig, age: number)
		local lift = ease(age / 0.5)
		goal.Left = rig.Shoulder + Vector3.new(16, 14 * lift, -10)
		goal.Right = goal.Left
		goal.Hips += Vector3.yAxis * lift * 4
		goal.Lean = Vector3.new(0.14 * lift, 0, math.sin(age * 46) * 0.015)
		goal.Nod = 0.12
		goal.Roar = lift
		goal.Flow = Vector3.new(-0.35, 0, math.sin(age * 9) * 0.3)
		goal.Haste = 18
	end,
	Weak = function(goal: Goal, rig: Rig, now: number)
		MannerKit.pant(goal, now, 0.16)
		goal.Left = MannerKit.getArmrest(rig)
		-- The crown will not stay on.
		goal.Right = getFace(rig, 6, 24, -7)
		goal.Tilt = -0.18
	end,
	Taunt = function(goal: Goal, rig: Rig, age: number)
		-- One flick of the hair.
		local flick = ease((age - 0.4) / 0.3)
		goal.Right = getFace(rig, 9, 9, -3):Lerp(rig.Shoulder + Vector3.new(18, 10, 6), flick)
		goal.Turn = 0.3 - flick * 0.5
		goal.Nod = 0.06 + flick * 0.14
		goal.Flow = Vector3.new(0, 0, -0.5 * flick)
		goal.Roar = 0.14
		goal.Haste = 14
	end,
	Win = function(goal: Goal, rig: Rig, age: number)
		local lift = ease(age / 1)
		goal.Right = rig.Shoulder + Vector3.new(4, 30 * lift, -10)
		goal.Left = Vector3.new(1, rig.Shoulder.Y - 9, -15)
		goal.LeftFoot += Vector3.new(2, 0, -7)
		goal.Lean = Vector3.new(0.12, 0.1, 0)
		goal.Nod = 0.24
		goal.Tilt = math.sin(age * 1.6) * 0.06
		goal.Haste = 7
	end,
	Fly = function(goal: Goal, rig: Rig, now: number)
		-- Not the crown!
		goal.Left = getFace(rig, 6, 30 + math.sin(now * 11) * 4, -6)
		goal.Right = getFace(rig, 6, 30 - math.sin(now * 11) * 4, -6)
		goal.Nod = 0.34
		goal.Roar = 1
	end,
	Gait = {
		Lift = 7,
		Bounce = 1.2,
		Lean = 0.08,
		Sway = 0.03,
		Nod = 0.14,
		Arms = function(goal: Goal, rig: Rig, swing: number)
			goal.Left = Vector3.new(rig.Shoulder.X + 5, 12, -8 - swing * 8)
			goal.Right = Vector3.new(2, rig.Shoulder.Y - 10, -15)
		end,
	},
}

return Module
