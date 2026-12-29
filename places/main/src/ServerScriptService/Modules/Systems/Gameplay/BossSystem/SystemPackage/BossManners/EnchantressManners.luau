--!strict

const BossTypes = require("../BossTypes")
const MannerKit = require("../MannerKit")

type Goal = MannerKit.Goal
type Rig = BossTypes.Rig

const ease = MannerKit.ease
const getFace = MannerKit.getFace

-- Everything it does is a slow dance. Its rest is the scent of one flower.
local Module: MannerKit.Manners = {
	Idle = function(goal: Goal, rig: Rig, now: number)
		local sway = math.sin(now * 0.9)
		goal.Left = Vector3.new(rig.Shoulder.X + 8, 20 + sway * 3, -16)
		goal.Right = Vector3.new(rig.Shoulder.X + 8, 20 - sway * 3, -16)
		goal.Hips += Vector3.new(sway * 1.2, 0, 0)
		goal.Lean = Vector3.new(0.03, sway * 0.1, sway * 0.05)
		goal.LeftFoot += Vector3.new(-2, 0, 3)
		goal.Turn = -sway * 0.08
		goal.Tilt = math.sin(now * 0.9 - 0.7) * 0.09
		goal.Haste = 5
	end,
	Rest = function(goal: Goal, rig: Rig, now: number)
		-- It turns the flower between its fingers, and breathes it in.
		local breath = MannerKit.sometimes(now, 5, 2.4)
		goal.Left = Vector3.new(4, 22, -18)
		goal.Right = Vector3.new(6, rig.Shoulder.Y - 9, -21):Lerp(getFace(rig, 3, -3, 6), breath)
		goal.Lean = Vector3.new(breath * 0.06, math.sin(now * 0.7) * 0.06, 0)
		goal.Nod = -0.14 + breath * 0.2
		goal.Tilt = 0.14
		goal.Haste = 6
	end,
	Show = function(goal: Goal, rig: Rig, age: number)
		if age < 2 then
			-- Both arms wind a spiral of petals up around it.
			local rise = ease(age / 2)
			local wind = age * 6
			local reach = 16 - rise * 6
			goal.Left = Vector3.new(
				10 + math.cos(wind) * reach * 0.6,
				8 + rise * 48,
				-14 + math.sin(wind) * reach * 0.5
			)
			goal.Right = Vector3.new(
				10 - math.cos(wind) * reach * 0.6,
				8 + rise * 48,
				-14 - math.sin(wind) * reach * 0.5
			)
			goal.Lean = Vector3.new(0.08 * rise, math.sin(wind * 0.5) * 0.18, 0)
			goal.Nod = -0.24 + rise * 0.34
		else
			goal.Left = Vector3.new(rig.Shoulder.X + 17, 30, -14)
			goal.Right = goal.Left
			goal.Lean = Vector3.new(0.05, 0, 0)
			goal.Nod = 0.06
			goal.Tilt = 0.1
			goal.Roar = 0.16
		end
		goal.Haste = 10
	end,
	Thumps = {},
	Sit = function(goal: Goal, rig: Rig, now: number)
		-- Knees to one side, with a hand that never quite rests.
		MannerKit.setFeet(goal, rig, 0, -2)
		goal.LeftFoot += Vector3.new(4, 0, 0)
		goal.RightFoot += Vector3.new(-6, 0, -2)
		local sway = math.sin(now * 0.9)
		goal.Left = MannerKit.getArmrest(rig)
		goal.Right = Vector3.new(8 + math.cos(now * 1.4) * 4, 27 + math.sin(now * 1.4) * 4, -20)
		goal.Lean = Vector3.new(0.04, sway * 0.06, -0.05)
		goal.Tilt = 0.12 + sway * 0.05
		goal.Nod = 0.02
		goal.Haste = 6
	end,
	Rage = function(goal: Goal, rig: Rig, age: number)
		local lift = ease(age / 0.6)
		local wind = age * 13
		goal.Left = rig.Shoulder + Vector3.new(10 + math.cos(wind) * 7, 16 * lift, -10)
		goal.Right = rig.Shoulder + Vector3.new(10 - math.cos(wind) * 7, 16 * lift, -10)
		goal.Hips += Vector3.yAxis * lift * 3
		goal.Lean = Vector3.new(-0.08, math.sin(wind * 0.5) * 0.12, 0)
		goal.Nod = -0.1
		goal.Roar = 0.6 * lift
		goal.Flow = Vector3.new(-0.4, 0, math.sin(wind) * 0.4)
		goal.Haste = 18
	end,
	Weak = function(goal: Goal, rig: Rig, now: number)
		MannerKit.pant(goal, now, 0.18)
		goal.Left = MannerKit.getArmrest(rig)
		-- A hand on its heart.
		goal.Right = Vector3.new(1, rig.Shoulder.Y - 7, -13)
		goal.Tilt = 0.22
	end,
	Taunt = function(goal: Goal, rig: Rig, age: number)
		-- Oh, you poor thing.
		goal.Right = getFace(rig, 6, 2, 0)
		goal.Tilt = 0.26 + math.sin(age * 5) * 0.04
		goal.Nod = -0.06
		goal.Roar = 0.14
		goal.Haste = 9
	end,
	Win = function(goal: Goal, rig: Rig, age: number)
		-- It conducts the flowers around itself.
		local wind = age * 3.4
		goal.Left = rig.Shoulder + Vector3.new(9 + math.cos(wind) * 8, 8 + math.sin(wind) * 12, -14)
		goal.Right = rig.Shoulder
			+ Vector3.new(9 - math.cos(wind) * 8, 8 - math.sin(wind) * 12, -14)
		goal.Lean = Vector3.new(0.08, math.sin(wind) * 0.2, 0)
		goal.Nod = 0.12
		goal.Haste = 9
	end,
	Fly = function(goal: Goal, rig: Rig, now: number)
		local drift = math.sin(now * 3)
		goal.Left = rig.Shoulder + Vector3.new(16, 14 + drift * 6, 0)
		goal.Right = rig.Shoulder + Vector3.new(16, 14 - drift * 6, 0)
		goal.Nod = 0.3
		goal.Roar = 0.5
		goal.Haste = 6
	end,
	Gait = {
		Lift = 3,
		Bounce = 0.6,
		Lean = 0.04,
		Sway = 0.05,
		Nod = 0.08,
		Arms = function(goal: Goal, rig: Rig, swing: number)
			-- Arms trail behind, as if through water.
			goal.Left = Vector3.new(rig.Shoulder.X + 12, 14, 4 - swing * 4)
			goal.Right = Vector3.new(rig.Shoulder.X + 12, 14, 4 + swing * 4)
		end,
	},
}

return Module
