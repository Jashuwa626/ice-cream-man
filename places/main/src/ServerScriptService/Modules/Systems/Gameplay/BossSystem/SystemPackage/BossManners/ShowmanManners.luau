--!strict

const BossRules = require("../BossRules")
const BossTypes = require("../BossTypes")
const MannerKit = require("../MannerKit")

type Goal = MannerKit.Goal
type Rig = BossTypes.Rig

const ease = MannerKit.ease
const getFace = MannerKit.getFace

-- The deck still rolls under it. Its rest is a juggling act.
local Module: MannerKit.Manners = {
	Idle = function(goal: Goal, rig: Rig, now: number)
		local laugh = MannerKit.rock(now, 5)
		local roll = math.sin(now * 1.3)
		goal.Hips += Vector3.new(roll * 1.6, laugh * math.sin(now * 14) * 0.8, 0)
		goal.Left = Vector3.new(rig.Shoulder.X + 6, 10, -8)
		goal.Right = goal.Left
		goal.LeftFoot += Vector3.new(3, 0, 0)
		goal.RightFoot += Vector3.new(3, 0, 0)
		goal.Lean = Vector3.new(0.05 + laugh * 0.1, math.sin(now * 0.8) * 0.12, roll * 0.07)
		goal.Roar = laugh * (0.5 + 0.3 * math.sin(now * 14))
		goal.Nod = laugh * 0.16
		goal.Tilt = -roll * 0.06
	end,
	Rest = function(goal: Goal, rig: Rig, now: number)
		local throw = math.sin(now * 7)
		goal.Left = Vector3.new(10, rig.Shoulder.Y - 14 + throw * 3, -24)
		goal.Right = Vector3.new(10, rig.Shoulder.Y - 14 - throw * 3, -24)
		goal.Nod = 0.26
		goal.Tilt = math.sin(now * 3.5) * 0.08
		goal.Roar = 0.35
		goal.Haste = 20
	end,
	Show = function(goal: Goal, rig: Rig, age: number)
		if age < 1.7 then
			-- A hand to the hat, and a bow that sweeps the floor.
			local bow = math.sin(math.clamp((age - 0.4) / 1.3, 0, 1) * math.pi)
			goal.Lean = Vector3.new(-0.6 * bow, 0, 0)
			goal.LeftFoot += Vector3.new(0, 0, 12 * bow)
			goal.Left = Vector3.new(rig.Shoulder.X + 16, rig.Shoulder.Y - 4, 8)
			goal.Right = getFace(rig, 9, 20, 2):Lerp(Vector3.new(-4, 14, -24), ease(bow * 1.4))
		elseif age < 2.6 then
			-- You there.
			goal.Lean = Vector3.new(-0.04, 0.4, 0)
			goal.Left = Vector3.new(rig.Shoulder.X + 6, 10, -8)
			goal.Right = rig.Shoulder + Vector3.new(-6, 2, -38)
			goal.RightFoot += Vector3.new(2, 0, -9)
			goal.Roar = 0.5
		else
			local wave = math.sin(age * 9) * 4
			goal.Lean = Vector3.new(0.16, 0, 0)
			goal.Left = rig.Shoulder + Vector3.new(20, 20 + wave, -10)
			goal.Right = rig.Shoulder + Vector3.new(20, 20 - wave, -10)
			goal.Roar = 1
			goal.Nod = 0.14
		end
		goal.Haste = 14
	end,
	Thumps = { 1.9 },
	Sit = function(goal: Goal, rig: Rig, now: number)
		-- Sprawled out, with a boot swinging over the armrest.
		MannerKit.setFeet(goal, rig, 4, 6)
		goal.RightFoot =
			Vector3.new(rig.Hip + 27, BossRules.getSeat(rig) + 2, -MannerKit.getThigh(rig) * 0.8)
		goal.RightFoot += Vector3.yAxis * math.sin(now * 3) * 3
		goal.Lean = Vector3.new(0.08, 0, 0.18)
		goal.Left = MannerKit.getArmrest(rig) + Vector3.new(4, 2, 2)
		-- It breathes on a ring and shines it on its coat.
		local shine = MannerKit.sometimes(now, 6, 3.4)
		local sweep = Vector3.new(rig.Shoulder.X - 2 + MannerKit.rock(now, 6) * 14, 28, -22)
		goal.Right =
			sweep:Lerp(Vector3.new(4 + math.sin(now * 15) * 2.4, rig.Shoulder.Y - 9, -16), shine)
		goal.Nod = -0.16 * shine
		goal.Tilt = -0.12
		goal.Roar = 0.2
	end,
	Rage = function(goal: Goal, rig: Rig, age: number)
		-- Head back, sword to the sky.
		local lift = ease(age / 0.5)
		goal.Left = rig.Shoulder + Vector3.new(16, 6, -8)
		goal.Right = goal.Right:Lerp(rig.Shoulder + Vector3.new(6, 32, -6), lift)
		goal.Lean = Vector3.new(0.24 * lift, 0, math.sin(age * 44) * 0.02)
		goal.Nod = 0.34 * lift
		goal.Roar = lift
		goal.Haste = 20
	end,
	Weak = function(goal: Goal, rig: Rig, now: number)
		MannerKit.pant(goal, now, 0.2)
		goal.Left = MannerKit.getArmrest(rig)
		goal.Right = getFace(rig, 7, 15, 2)
		goal.Lean += Vector3.new(0, 0, 0.14)
		goal.Tilt = 0.18
	end,
	Taunt = function(goal: Goal, rig: Rig, age: number)
		-- It holds its belly and takes in the applause.
		local laugh = math.sin(age * 19)
		goal.Left = Vector3.new(4, 16, -16)
		goal.Right = rig.Shoulder + Vector3.new(20, 14 + laugh * 2, -8)
		goal.Hips += Vector3.yAxis * laugh * 0.8
		goal.Lean = Vector3.new(0.2, 0, 0)
		goal.Nod = 0.24
		goal.Roar = 0.75 + laugh * 0.25
		goal.Haste = 16
	end,
	Win = function(goal: Goal, rig: Rig, age: number)
		if age < 1.4 then
			-- A salute, sharp as a sail.
			goal.Left = Vector3.new(rig.Shoulder.X + 5, 4, -4)
			goal.Right = if age < 1
				then getFace(rig, 9, 17, 3)
				else rig.Shoulder + Vector3.new(12, 18, -26)
			goal.Nod = 0.08
		else
			local wave = math.sin(age * 8) * 5
			goal.Left = rig.Shoulder + Vector3.new(18, 20 + wave, -8)
			goal.Right = rig.Shoulder + Vector3.new(12, 28 - wave, -8)
			goal.Lean = Vector3.new(0.2, 0, math.sin(age * 4) * 0.08)
			goal.Nod = 0.24
			goal.Roar = 0.8 + math.sin(age * 16) * 0.2
		end
		goal.Haste = 16
	end,
	Fly = function(goal: Goal, rig: Rig, now: number)
		-- A captain goes down saluting.
		goal.Left = Vector3.new(rig.Shoulder.X + 5, 4, -4)
		goal.Right = getFace(rig, 9, 17, 3)
		goal.LeftFoot += Vector3.new(0, 0, math.sin(now * 9) * 8)
		goal.RightFoot -= Vector3.new(0, 0, math.sin(now * 9) * 8)
		goal.Nod = 0.12
		goal.Roar = 1
	end,
	Gait = {
		Lift = 14,
		Bounce = 4,
		Lean = 0.08,
		Sway = 0.12,
		Nod = 0.08,
		Arms = function(goal: Goal, rig: Rig, swing: number, now: number)
			-- It waves to one side of the crowd, then the other.
			local wave = rig.Shoulder + Vector3.new(12 + math.sin(now * 9) * 6, 22, -12)
			local low = Vector3.new(rig.Shoulder.X + 8, 16, -10)
			local isRight = now % 3 < 1.5
			goal.Turn = if isRight then -0.35 else 0.35
			goal.Left = if isRight then low - Vector3.zAxis * swing * 12 else wave
			goal.Right = if isRight then wave else low + Vector3.zAxis * swing * 12
		end,
	},
}

return Module
