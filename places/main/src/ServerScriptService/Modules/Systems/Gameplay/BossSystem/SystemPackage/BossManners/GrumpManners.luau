--!strict

const BossRules = require("../BossRules")
const BossTypes = require("../BossTypes")
const MannerKit = require("../MannerKit")

type Goal = MannerKit.Goal
type Rig = BossTypes.Rig

const LINE_SECONDS = 1.3
const LINES = 5
const PEER_EVERY = 6.5
const NAP_SECONDS = 6
const WAKES_AT = 4.4

const ease = MannerKit.ease

-- Awake against its will. Its rest is the morning paper.
local Module: MannerKit.Manners = {
	Idle = function(goal: Goal, _rig: Rig, now: number)
		-- Its head sinks, lower and lower, until it jolts awake.
		local nap = now % NAP_SECONDS
		local doze = ease(nap / WAKES_AT) * (1 - ease((nap - WAKES_AT) / 0.12))
		local jolt = ease((nap - WAKES_AT) / 0.1) * (1 - ease((nap - WAKES_AT - 0.5) / 0.7))
		goal.Left = Vector3.new(5, 15, -26)
		goal.Right = Vector3.new(5, 18 + jolt * 8, -27)
		goal.Hips += Vector3.yAxis * (jolt * 2 - doze * 1.6)
		goal.Lean = Vector3.new(-doze * 0.14 + jolt * 0.12, 0, math.sin(now * 1.1) * 0.05 * doze)
		goal.Nod = -doze * 0.42 + math.sin(now * 3) * 0.03 * doze + jolt * 0.16
		goal.Turn = jolt * math.sin(now * 13) * 0.3
		goal.Roar = doze * (0.16 + math.sin(now * 2.6) * 0.12) + jolt * 0.4
		goal.Haste = if jolt > 0 then 24 else 7
	end,
	Rest = function(goal: Goal, rig: Rig, now: number)
		-- Every few seconds the paper gets an angry shake, or a look over the top.
		local shake = math.max(math.sin(now * 1.7) - 0.8, 0) * math.sin(now * 34) * 9
		local peer = MannerKit.sometimes(now, PEER_EVERY, 1.6)
		local hand = Vector3.new(BossRules.PaperReach, rig.Shoulder.Y - 6 + shake - peer * 9, -23)
		goal.Left = hand
		goal.Right = hand
		goal.Grasp = 1
		-- It reads line by line, down the page and back to the top.
		local line = now / LINE_SECONDS
		local along = math.min(line % 1 / 0.85, 1)
		goal.Turn = (0.5 - along) * 0.3 * (1 - peer)
		goal.Nod = (-0.2 - math.floor(line) % LINES / LINES * 0.16) * (1 - peer) + peer * 0.02
		goal.Haste = 14
	end,
	Show = function(goal: Goal, rig: Rig, age: number)
		if age < 1.4 then
			-- Oh, its back.
			local ache = math.sin(age * 7) * 0.02
			goal.Left = Vector3.new(6, 20, -26)
			goal.Right = Vector3.new(rig.Shoulder.X + 4, 14, 14)
			goal.Lean = Vector3.new(-0.2 + ache, -0.1, 0)
			goal.Nod = -0.12
			goal.Tilt = 0.12
			goal.Roar = 0.2
			goal.Haste = 9
		else
			-- And then the fist.
			local lift = math.max(math.sin((age - 1.4) / 0.9 * math.pi * 2 - math.pi / 2), 0)
			goal.LeftFoot += Vector3.new(3, if age < 2.4 then lift * 10 else 0, -5)
			goal.Left = Vector3.new(rig.Shoulder.X + 8, 12, -8)
			goal.Right = rig.Shoulder + Vector3.new(4, 17 + math.sin(age * 22) * 5, -18)
			goal.Lean = Vector3.new(-0.1, 0, 0)
			goal.Roar = 1
			goal.Haste = 18
		end
	end,
	Thumps = { 2.3 },
	Sit = function(goal: Goal, rig: Rig, now: number)
		MannerKit.setFeet(goal, rig, 7, 0)
		goal.Lean = Vector3.new(-0.14, 0, 0)
		-- Fingers drum on both armrests.
		local rest = MannerKit.getArmrest(rig)
		goal.Left = rest + Vector3.yAxis * math.max(math.sin(now * 9), 0) * 1.6
		goal.Right = rest + Vector3.yAxis * math.max(math.sin(now * 9 + 2), 0) * 1.6
		goal.LeftFoot += Vector3.yAxis * math.max(math.sin(now * 5) - 0.4, 0) * 4
		goal.Nod = 0.02
		goal.Tilt = math.sin(now * 2.6) * 0.06
	end,
	Rage = function(goal: Goal, rig: Rig, age: number)
		-- It tears today's news in half.
		local tear = ease((age - 0.6) / 0.16)
		local hand = Vector3.new(BossRules.PaperReach, rig.Shoulder.Y - 6, -23)
		local wide = Vector3.new(rig.Shoulder.X + 22, rig.Shoulder.Y + 10, -12)
		local fist = Vector3.yAxis * math.sin(age * 24) * 5 * tear
		goal.Left = hand:Lerp(wide, tear) - fist
		goal.Right = hand:Lerp(wide, tear) + fist
		goal.Grasp = 1
		goal.Lean = Vector3.new(0.12 * tear - 0.1, 0, 0)
		goal.Nod = 0.1 * tear
		goal.Roar = tear
		goal.Haste = 24
	end,
	Weak = function(goal: Goal, rig: Rig, now: number)
		MannerKit.pant(goal, now, 0.26)
		goal.Left = MannerKit.getArmrest(rig)
		goal.Right = Vector3.new(4, 17, -26)
		goal.Tilt = 0.12
	end,
	Taunt = function(goal: Goal, rig: Rig, age: number)
		-- Good riddance, waved off with the back of a hand.
		local wave = math.sin(age * 12)
		goal.Left = MannerKit.getArmrest(rig)
		goal.Right = rig.Shoulder + Vector3.new(6 + wave * 7, 6, -22)
		goal.Nod = 0.1
		goal.Turn = -0.3
		goal.Roar = 0.35
		goal.Haste = 18
	end,
	Win = function(goal: Goal, rig: Rig, age: number)
		if age < 1.6 then
			goal.Left = Vector3.new(rig.Shoulder.X + 8, 12, -8)
			goal.Right = rig.Shoulder + Vector3.new(4, 17 + math.sin(age * 20) * 4, -18)
			goal.Roar = 0.7
		else
			-- Hands on the belly, and back to sleep.
			goal.Left = Vector3.new(5, 15, -26)
			goal.Right = Vector3.new(5, 18, -27)
			goal.Lean = Vector3.new(0.1, 0, 0)
			goal.Nod = 0.12 - ease((age - 2.6) / 1.2) * 0.4
		end
		goal.Haste = 12
	end,
	Fly = function(goal: Goal, rig: Rig, now: number)
		goal.Left = Vector3.new(rig.Shoulder.X + 12, 26, -12)
		goal.Right = rig.Shoulder + Vector3.new(4, 17 + math.sin(now * 24) * 6, -18)
		goal.LeftFoot += Vector3.new(6, 0, math.sin(now * 12) * 6)
		goal.RightFoot += Vector3.new(6, 0, -math.sin(now * 12) * 6)
		goal.Roar = 1
	end,
	Gait = {
		Lift = 4,
		Bounce = 1.4,
		Lean = -0.2,
		Sway = 0.1,
		Nod = 0.06,
		Arms = function(goal: Goal, rig: Rig, swing: number)
			goal.Left = Vector3.new(rig.Shoulder.X + 7, 14, -14 - swing * 6)
			goal.Right = Vector3.new(rig.Shoulder.X + 4, 14, 14)
		end,
	},
}

return Module
