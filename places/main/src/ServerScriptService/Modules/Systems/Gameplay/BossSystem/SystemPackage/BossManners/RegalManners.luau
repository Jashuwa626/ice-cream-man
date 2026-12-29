--!strict

const BossRules = require("../BossRules")
const BossTypes = require("../BossTypes")
const MannerKit = require("../MannerKit")

type Goal = MannerKit.Goal
type Rig = BossTypes.Rig

const PAGE_SECONDS = 2.8
const HUSH_EVERY = 11.2 -- every fourth page

const ease = MannerKit.ease
const getFace = MannerKit.getFace

-- Never in a hurry, and never impressed. Its rest is the royal book.
local Module: MannerKit.Manners = {
	Idle = function(goal: Goal, rig: Rig, now: number)
		local sway = math.sin(now * 0.9)
		goal.Left = Vector3.new(rig.Shoulder.X + 2, 7, -7)
		goal.Right = Vector3.new(rig.Shoulder.X + 9 + sway * 2, 17 + sway, -14)
		goal.Lean = Vector3.new(0.05, sway * 0.07, sway * 0.03)
		goal.LeftFoot += Vector3.new(-2, 0, -5)
		goal.Hips += Vector3.new(sway * 0.8, 0, 0)
		goal.Nod = 0.08 + math.max(math.sin(now * 0.6), 0) * 0.08
		goal.Turn = math.sin(now * 0.45) * 0.14
		goal.Tilt = -sway * 0.05
	end,
	Rest = function(goal: Goal, rig: Rig, now: number)
		local page = (now % PAGE_SECONDS) / PAGE_SECONDS
		local flick = math.sin(math.clamp(page / 0.3, 0, 1) * math.pi)
		local reading =
			Vector3.new(12 - flick * 13, rig.Shoulder.Y - 12 + flick * 5, -18 - flick * 4)
		-- Now and then a finger goes up for silence.
		local hush = MannerKit.sometimes(now + PAGE_SECONDS, HUSH_EVERY, 2.2)
		goal.Left = Vector3.new(3, rig.Shoulder.Y - 14, -20)
		goal.Right = reading:Lerp(getFace(rig, 3, 6, 8), hush)
		goal.Nod = -0.26 + hush * 0.3
		goal.Turn = (0.12 - page * 0.24) * (1 - hush)
		goal.Tilt = hush * 0.1
	end,
	Show = function(goal: Goal, rig: Rig, age: number)
		goal.LeftFoot += Vector3.new(-2, 0, -6)
		if age < 1.3 then
			-- A glove that was already perfect gets a tug.
			local tug = math.max(math.sin(age * 9), 0) * 2
			goal.Left = Vector3.new(3, rig.Shoulder.Y - 10, -21)
			goal.Right = Vector3.new(0 + tug, rig.Shoulder.Y - 8, -20)
			goal.Nod = -0.16
			goal.Tilt = 0.08
		elseif age < 2.3 then
			goal.Left = Vector3.new(rig.Shoulder.X + 15, 20, -12)
			goal.Right = goal.Left
			goal.Lean = Vector3.new(0.12, 0, 0)
			goal.Nod = 0.22
		else
			-- The back of a hand under the chin, and a smirk.
			goal.Left = Vector3.new(rig.Shoulder.X + 2, 7, -7)
			goal.Right = getFace(rig, 4, -1, 3)
			goal.Lean = Vector3.new(0.05, 0.16, 0.05)
			goal.Nod = 0.12
			goal.Tilt = 0.14
			goal.Roar = 0.22 + math.sin(age * 16) * 0.12
		end
		goal.Haste = 9
	end,
	Thumps = {},
	Sit = function(goal: Goal, rig: Rig, now: number)
		-- One leg over the other, and bored fingers on the armrest.
		MannerKit.setFeet(goal, rig, 0, 2)
		goal.RightFoot = Vector3.new(
			-rig.Hip - 5,
			BossRules.getSeat(rig) - rig.Leg * 0.2 + math.sin(now * 1.8) * 0.8,
			-MannerKit.getThigh(rig) - rig.Leg * 0.34
		)
		local tap = math.max(math.sin(now * 7), 0) * MannerKit.sometimes(now, 5, 2.4)
		goal.Left = MannerKit.getArmrest(rig) + Vector3.yAxis * tap * 2.4
		goal.Right = getFace(rig, 6, 0, 1)
		goal.Lean = Vector3.new(0.05, -0.06, -0.08)
		goal.Tilt = -0.14
		goal.Turn = MannerKit.sometimes(now, 7, 2.6) * 0.34
		goal.Nod = 0.05
	end,
	Rage = function(goal: Goal, rig: Rig, age: number)
		-- One palm, straight down on the armrest.
		local lift = ease(age / 0.4) * (1 - ease((age - 0.5) / 0.12))
		goal.Left = MannerKit.getArmrest(rig)
		goal.Right = MannerKit.getArmrest(rig):Lerp(rig.Shoulder + Vector3.new(8, 22, -8), lift)
		goal.Lean = Vector3.new(0.12 * lift - 0.24 * ease((age - 0.5) / 0.15), 0, 0)
		goal.Nod = 0.1 * lift
		goal.Roar = if age > 0.5 then 0.8 else 0.1
		goal.Haste = 26
	end,
	Weak = function(goal: Goal, rig: Rig, now: number)
		MannerKit.pant(goal, now, 0.16)
		-- The back of a hand to the forehead.
		goal.Left = MannerKit.getArmrest(rig)
		goal.Right = getFace(rig, 5, 17, 2)
		goal.Lean += Vector3.new(0.1, 0, -0.12)
		goal.Tilt = -0.2
	end,
	Taunt = function(goal: Goal, rig: Rig, age: number)
		-- A laugh behind its fingers.
		local laugh = math.sin(age * 20)
		goal.Right = getFace(rig, 3, 4, 5)
		goal.Lean = Vector3.new(0.12, 0.1, 0)
		goal.Hips += Vector3.yAxis * laugh * 0.5
		goal.Nod = 0.14 + laugh * 0.03
		goal.Tilt = 0.12
		goal.Roar = 0.4 + laugh * 0.2
		goal.Haste = 14
	end,
	Win = function(goal: Goal, rig: Rig, age: number)
		goal.Left = Vector3.new(rig.Shoulder.X + 2, 7, -7)
		if age < 2 then
			goal.Right = rig.Shoulder + Vector3.new(4, 30, -8)
			goal.Lean = Vector3.new(0.12, 0.1, 0)
			goal.Nod = 0.2
			goal.Roar = 0.2
		else
			-- A kiss, blown off its palm.
			local blow = ease((age - 2.6) / 0.5)
			goal.Right = getFace(rig, 2, 4, 5):Lerp(rig.Shoulder + Vector3.new(2, 2, -30), blow)
			goal.Lean = Vector3.new(0.02 - blow * 0.1, 0.12, 0)
			goal.Tilt = 0.16
			goal.Roar = 0.15 * blow
		end
		goal.Haste = 10
	end,
	Fly = function(goal: Goal, rig: Rig, now: number)
		-- Legs crossed even now, with a hand on the crown.
		goal.Left = Vector3.new(rig.Shoulder.X + 12, 24 + math.sin(now * 13) * 8, -12)
		goal.Right = getFace(rig, 6, 27, -8)
		goal.RightFoot = goal.LeftFoot * Vector3.new(-0.4, 1, 1) + Vector3.new(0, 8, -14)
		goal.Nod = 0.1
		goal.Roar = 0.9
	end,
	Gait = {
		Lift = 5,
		Bounce = 1,
		Lean = 0.04,
		Sway = 0.06,
		Nod = 0.12,
		Arms = function(goal: Goal, rig: Rig, swing: number)
			goal.Left = Vector3.new(rig.Shoulder.X + 2, 7, -7)
			goal.Right = Vector3.new(rig.Shoulder.X + 11, 17, -10 + swing * 7)
		end,
	},
}

return Module
