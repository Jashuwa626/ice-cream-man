--!strict

const BossTypes = require("../BossTypes")
const MannerKit = require("../MannerKit")

type Goal = MannerKit.Goal
type Rig = BossTypes.Rig

const ease = MannerKit.ease
const rock = MannerKit.rock

-- Both arms up, the oldest pose there is.
local function setBiceps(goal: Goal, shoulder: Vector3)
	goal.Left = shoulder + Vector3.new(11, 19, -5)
	goal.Right = goal.Left
end

-- One pose after another, and every one of them is a delight. Its rest is a set of
-- curls.
local Module: MannerKit.Manners = {
	Idle = function(goal: Goal, rig: Rig, now: number)
		local pose = rock(now, 7)
		local laugh = math.sin(now * 13) * pose
		local proud = rig.Shoulder + Vector3.new(11, 19 + math.sin(now * 7) * 0.7, -5)
		local low = Vector3.new(rig.Shoulder.X + 4, 14, -20)
		goal.Left = low:Lerp(proud, pose)
		goal.Right = goal.Left
		goal.Hips += Vector3.yAxis * laugh * 0.7
		goal.Lean = Vector3.new(0.04 + pose * 0.1, math.sin(now * 0.45) * 0.2, 0)
		goal.LeftFoot += Vector3.new(4, 0, -4)
		goal.RightFoot += Vector3.new(4, 0, 4)
		goal.Turn = math.sin(now * 0.45) * 0.4
		goal.Nod = pose * 0.12
		goal.Roar = 0.2 + pose * (0.4 + math.sin(now * 13) * 0.25)
	end,
	Rest = function(goal: Goal, rig: Rig, now: number)
		local curl = rock(now, 1.7)
		-- The last one of each set nearly beats it.
		local strain = MannerKit.sometimes(now, 8.5, 1.7)
		local down = Vector3.new(rig.Shoulder.X + 7, 14, -16)
		local up = Vector3.new(rig.Shoulder.X + 5, rig.Shoulder.Y + 1, -20)
		local tremble = Vector3.yAxis * math.sin(now * 46) * strain
		goal.Left = down:Lerp(up, curl) + tremble
		goal.Right = down:Lerp(up, 1 - curl)
		-- It watches whichever arm is up.
		goal.Turn = (curl - 0.5) * 0.7
		goal.Lean = Vector3.new(strain * 0.1, 0, 0)
		goal.Roar = 0.3 + strain * 0.5
		goal.Haste = 14
	end,
	Show = function(goal: Goal, rig: Rig, age: number)
		goal.LeftFoot += Vector3.new(6, 0, -4)
		goal.RightFoot += Vector3.new(6, 0, 4)
		if age < 1.1 then
			setBiceps(goal, rig.Shoulder)
			goal.Lean = Vector3.new(0.06, 0.2, 0)
			goal.Roar = 0.4
		elseif age < 2.2 then
			-- From the side, a wrist in the other hand.
			goal.Left = Vector3.new(6, 24, -26)
			goal.Right = Vector3.new(2, 20, -27)
			goal.Lean = Vector3.new(0.08, -0.6, 0)
			goal.Turn = 0.5
			goal.Roar = 0.4
		else
			-- Everything at once.
			goal.Left = Vector3.new(8, 14, -28)
			goal.Right = goal.Left
			goal.Hips -= Vector3.yAxis * 3
			goal.Lean = Vector3.new(-0.16, 0, math.sin(age * 40) * 0.012)
			goal.Nod = 0.2
			goal.Roar = 1
		end
		goal.Haste = 18
	end,
	Thumps = { 0.2, 1.3, 2.4 },
	Sit = function(goal: Goal, rig: Rig, now: number)
		-- As much of the bench as one pair of legs can take up.
		MannerKit.setFeet(goal, rig, 12, 0)
		local flex = MannerKit.sometimes(now, 5, 2.4)
		goal.Lean = Vector3.new(-0.08, 0, -0.06)
		goal.Left = MannerKit.getKnee(rig, 10) + Vector3.new(0, 7, 0)
		goal.Right = (MannerKit.getKnee(rig, 10) + Vector3.new(0, 7, 0)):Lerp(
			rig.Shoulder + Vector3.new(12, 15, -8),
			flex
		)
		-- It never gets tired of looking at that arm.
		goal.Turn = -0.4 * flex
		goal.Tilt = 0.08 * flex
		goal.Roar = 0.14 + flex * 0.3
	end,
	Rage = function(goal: Goal, rig: Rig, age: number)
		local lift = ease(age / 0.4)
		if age < 0.7 then
			setBiceps(goal, rig.Shoulder)
		else
			goal.Left = Vector3.new(12, 16, -30)
			goal.Right = goal.Left
		end
		goal.Lean = Vector3.new(if age < 0.7 then 0.18 else -0.2, 0, math.sin(age * 50) * 0.025)
		goal.Nod = 0.16
		goal.Roar = lift
		goal.Haste = 22
	end,
	Weak = function(goal: Goal, rig: Rig, now: number)
		MannerKit.pant(goal, now, 0.28)
		goal.Left = MannerKit.getKnee(rig, 8) + Vector3.new(0, 8, 2)
		goal.Right = goal.Left
	end,
	Taunt = function(goal: Goal, rig: Rig, age: number)
		-- A belly laugh, with a slap on the belly.
		local slap = math.max(math.sin(age * 12), 0)
		goal.Left = MannerKit.getKnee(rig, 10) + Vector3.new(0, 7, 0)
		goal.Right = Vector3.new(8 + slap * 9, 18, -28 - slap * 4)
		goal.Hips += Vector3.yAxis * math.sin(age * 24) * 0.7
		goal.Lean = Vector3.new(0.16, 0, 0)
		goal.Nod = 0.2
		goal.Roar = 0.9
		goal.Haste = 20
	end,
	Win = function(goal: Goal, rig: Rig, age: number)
		goal.LeftFoot += Vector3.new(6, 0, 0)
		goal.RightFoot += Vector3.new(6, 0, 0)
		if age < 1.8 then
			local pump = math.abs(math.sin(age * 5)) * 7
			goal.Left = rig.Shoulder + Vector3.new(8, 22 + pump, -6)
			goal.Right = goal.Left
			goal.Hips += Vector3.yAxis * (pump * 0.3 - 1)
			goal.Roar = 1
		else
			setBiceps(goal, rig.Shoulder)
			goal.Turn = math.sin(age * 2.4) * 0.5
			goal.Roar = 0.5
		end
		goal.Lean = Vector3.new(0.12, 0, 0)
		goal.Nod = 0.12
		goal.Haste = 18
	end,
	Fly = function(goal: Goal, rig: Rig, now: number)
		-- There is always time for one more pose.
		if now % 1.2 < 0.6 then
			setBiceps(goal, rig.Shoulder)
		else
			goal.Left = Vector3.new(8, 14, -28)
			goal.Right = goal.Left
		end
		goal.LeftFoot += Vector3.new(8, 0, 0)
		goal.RightFoot += Vector3.new(8, 0, 0)
		goal.Roar = 1
	end,
	Gait = {
		Lift = 8,
		Bounce = 2,
		Lean = 0.06,
		Sway = 0.15,
		Nod = 0.1,
		Arms = function(goal: Goal, rig: Rig, swing: number)
			-- Arms too thick to hang down.
			goal.Left = Vector3.new(rig.Shoulder.X + 13, 16, -6 - swing * 10)
			goal.Right = Vector3.new(rig.Shoulder.X + 13, 16, -6 + swing * 10)
		end,
	},
}

return Module
